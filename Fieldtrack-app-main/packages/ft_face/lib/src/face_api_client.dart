import 'dart:async';
import 'dart:convert';

import 'package:ft_core/ft_core.dart';
import 'package:http/http.dart' as http;

class FaceApiClient {
  FaceApiClient({
    required this.baseUrl,
    required this.getAccessToken,
    this.refreshAccessToken,
    http.Client? httpClient,
    this.requestTimeout = const Duration(seconds: 25),
    this.enrollmentTimeout = const Duration(seconds: 40),
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final Future<String?> Function() getAccessToken;
  final Future<String?> Function()? refreshAccessToken;
  final http.Client _http;

  /// Upper bound for any single face-service call so a dead network never leaves the
  /// employee staring at a spinner.
  final Duration requestTimeout;
  final Duration enrollmentTimeout;

  Uri _u(String path) =>
      Uri.parse('${baseUrl.replaceAll(RegExp(r'/$'), '')}$path');

  Future<Map<String, String>> _headers({bool refresh = false}) async {
    final token =
        refresh ? await refreshAccessToken?.call() : await getAccessToken();
    if (token == null || token.isEmpty) {
      throw StateError('Missing Supabase JWT for face API');
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<http.Response> _send(
    Future<http.Response> Function(Map<String, String> headers) request, {
    Duration? timeout,
  }) async {
    final requestLimit = timeout ?? requestTimeout;
    var response = await request(await _headers()).timeout(requestLimit);
    if (response.statusCode == 401 && refreshAccessToken != null) {
      response =
          await request(await _headers(refresh: true)).timeout(requestLimit);
    }
    return response;
  }

  Future<http.Response> _get(String path) {
    return _send((headers) => _http.get(_u(path), headers: headers));
  }

  Future<http.Response> _post(
    String path, {
    Object? body,
    Duration? timeout,
  }) {
    return _send(
      (headers) => _http.post(_u(path), headers: headers, body: body),
      timeout: timeout,
    );
  }

  /// Turns transport / parsing exceptions into messages an employee can act on.
  static String describeError(Object e, {String? serviceUrl}) {
    final serviceUri = Uri.tryParse(serviceUrl ?? '');
    final service = serviceUri == null || serviceUri.host.isEmpty
        ? 'the configured face service'
        : '${serviceUri.host}:${serviceUri.hasPort ? serviceUri.port : 443}';
    if (e is TimeoutException) {
      return 'The face service at $service did not respond in time. Verify '
          'that the service is running and reachable, then try again.';
    }
    if (e is StateError &&
        e.message.toString().contains('Missing Supabase JWT')) {
      return 'Your session has expired. Please sign in again.';
    }
    if (e is FormatException) {
      return 'The face service sent an unexpected response. Please try again.';
    }
    final text = e.toString();
    if (e is http.ClientException ||
        text.contains('SocketException') ||
        text.contains('Failed host lookup') ||
        text.contains('Connection refused') ||
        text.contains('Connection closed') ||
        text.contains('XMLHttpRequest') ||
        text.contains('HandshakeException')) {
      return 'Cannot reach the face service at $service. Verify its URL, '
          'HTTPS listener, and backend status.';
    }
    return text;
  }

  /// Best-effort extraction of FastAPI's `{"detail": ...}` message.
  static String _detail(http.Response r) {
    try {
      final body = jsonDecode(r.body);
      if (body is Map && body['detail'] != null) {
        final d = body['detail'];
        if (d is String) return d;
        return jsonEncode(d);
      }
    } on FormatException {
      // fall through
    }
    return r.body;
  }

  static String _httpFailure(http.Response r, String what) {
    if (r.statusCode == 401) {
      return 'Your session has expired. Please sign in again.';
    }
    if (r.statusCode == 429) return _detail(r);
    if (r.statusCode >= 500) {
      final detail = _detail(r).trim();
      if (detail.isNotEmpty) {
        return '$what failed (HTTP ${r.statusCode}): $detail';
      }
      return '$what failed (HTTP ${r.statusCode}). The face service is '
          'temporarily unavailable.';
    }
    return '$what failed: ${_detail(r)}';
  }

  Future<FtResult<FaceStatus>> status() async {
    try {
      final r = await _get('/face/status');
      if (r.statusCode == 401) {
        try {
          final body = jsonDecode(r.body);
          if (body is Map && body['detail'] is String) {
            return FtErr('Unauthorized: ${body['detail']}');
          }
        } on FormatException {
          return const FtErr('Unauthorized: sign in again and retry.');
        }
        return const FtErr('Unauthorized: sign in again and retry.');
      }
      if (r.statusCode >= 400) return FtErr('Status failed: ${r.body}');
      return FtOk(
        FaceStatus.fromJson(jsonDecode(r.body) as Map<String, dynamic>),
      );
    } catch (e) {
      return FtErr(describeError(e, serviceUrl: baseUrl));
    }
  }

  Future<FtResult<Map<String, dynamic>>> enroll({
    required List<List<double>> descriptors,
    required bool consent,
    required List<String> captureImagesBase64,
    required List<String> capturePoses,
    String consentVersion = FtConstants.consentVersion,
    bool addSamples = false,
  }) async {
    const requiredPoses = ['front', 'left', 'right', 'up'];
    if (descriptors.length != requiredPoses.length ||
        captureImagesBase64.length != requiredPoses.length ||
        capturePoses.length != requiredPoses.length ||
        capturePoses.asMap().entries.any(
              (entry) => entry.value != requiredPoses[entry.key],
            )) {
      return const FtErr(
        'All four face angles (front, left, right, up) are required.',
      );
    }

    try {
      final r = await _post(
        '/face/enroll',
        body: jsonEncode({
          'descriptors': descriptors,
          // Keep the four descriptors and pose order, but upload only the front
          // image used as the stored enrollment photo.
          'capture_image_base64': captureImagesBase64.first,
          'capture_poses': capturePoses,
          'consent': consent,
          'consent_version': consentVersion,
          'add_samples': addSamples,
        }),
        timeout: enrollmentTimeout,
      );
      if (r.statusCode >= 400) {
        return FtErr('Enroll failed: ${_detail(r)}');
      }
      final body = jsonDecode(r.body);
      if (body is! Map<String, dynamic> || body['ok'] != true) {
        return const FtErr(
          'The face service did not confirm registration. Please try again.',
        );
      }
      final sampleCount = body['sample_count'];
      final minimumSamples = requiredPoses.length;
      if (sampleCount is! int ||
          sampleCount < minimumSamples ||
          (!addSamples && sampleCount != minimumSamples) ||
          body['photo_stored'] != true) {
        return const FtErr(
          'The face service did not confirm that all four samples and the '
          'enrollment photo were saved.',
        );
      }
      return FtOk(Map<String, dynamic>.from(body));
    } catch (e) {
      return FtErr(describeError(e, serviceUrl: baseUrl));
    }
  }

  Future<FtResult<Map<String, dynamic>>> inviteEmployee({
    required String fullName,
    required String employeeCode,
    required String email,
  }) async {
    try {
      final r = await _post(
        '/employees/invite',
        body: jsonEncode({
          'full_name': fullName,
          'employee_code': employeeCode,
          'email': email,
        }),
      );
      if (r.statusCode >= 400) {
        return FtErr('Employee invitation failed: ${_detail(r)}');
      }
      final decoded = jsonDecode(r.body);
      if (decoded is! Map<String, dynamic> ||
          decoded['ok'] != true ||
          decoded['message'] is! String) {
        return const FtErr(
          'Employee invitation returned an unexpected response.',
        );
      }
      return FtOk(Map<String, dynamic>.from(decoded));
    } catch (e) {
      return FtErr(describeError(e, serviceUrl: baseUrl));
    }
  }

  Future<FtResult<FaceVerifyResult>> verify({
    required List<double> descriptor,
    required String purpose,
    required String captureImageBase64,
    required Map<String, dynamic> liveness,
  }) async {
    try {
      final r = await _post(
        '/face/verify',
        body: jsonEncode({
          'descriptor': descriptor,
          'purpose': purpose,
          'capture_image_base64': captureImageBase64,
          'liveness': liveness,
        }),
      );
      Map<String, dynamic>? map;
      try {
        final decoded = jsonDecode(r.body);
        if (decoded is Map<String, dynamic>) map = decoded;
      } on FormatException {
        map = null;
      }
      // A "no match" is a normal answer (HTTP 200 + status). Anything else >= 400 is a
      // service/auth/validation failure and must never be mistaken for a match result.
      if (r.statusCode >= 400 || map == null || map['status'] == null) {
        return FtErr(_httpFailure(r, 'Verification'));
      }
      return FtOk(FaceVerifyResult.fromJson(map));
    } catch (e) {
      return FtErr(describeError(e, serviceUrl: baseUrl));
    }
  }

  Future<FtResult<bool>> revoke() async {
    try {
      final r = await _post('/face/revoke');
      if (r.statusCode >= 400) return FtErr('Revoke failed: ${r.body}');
      return const FtOk(true);
    } catch (e) {
      return FtErr(describeError(e, serviceUrl: baseUrl));
    }
  }
}
