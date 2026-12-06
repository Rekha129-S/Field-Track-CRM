import 'dart:convert';

import 'package:ft_core/ft_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_face/ft_face.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'refreshes the session and retries a face request once after 401',
    () async {
      var requestCount = 0;
      var refreshCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        if (requestCount == 1) {
          expect(request.headers['authorization'], 'Bearer expired-token');
          return http.Response(
            jsonEncode({'detail': 'Supabase rejected the access token'}),
            401,
          );
        }

        expect(request.headers['authorization'], 'Bearer refreshed-token');
        return http.Response(jsonEncode({'enrolled': false}), 200);
      });
      final api = FaceApiClient(
        baseUrl: 'https://face.example',
        getAccessToken: () async => 'expired-token',
        refreshAccessToken: () async {
          refreshCount++;
          return 'refreshed-token';
        },
        httpClient: client,
      );

      final result = await api.status();

      expect(result, isA<FtOk<FaceStatus>>());
      expect(requestCount, 2);
      expect(refreshCount, 1);
    },
  );

  FaceApiClient apiWith(http.Client c) => FaceApiClient(
        baseUrl: 'https://face.example',
        getAccessToken: () async => 'token',
        httpClient: c,
      );

  test('employee invitation sends identity metadata with the manager token',
      () async {
    Map<String, dynamic>? requestBody;
    final api = apiWith(MockClient((request) async {
      expect(request.url.path, '/employees/invite');
      expect(request.headers['authorization'], 'Bearer token');
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'ok': true,
          'message': 'Invitation sent.',
          'user_id': 'employee-1',
          'email': 'new.employee@example.com',
          'employee_code': 'FT-100',
        }),
        200,
      );
    }));

    final result = await api.inviteEmployee(
      fullName: 'New Employee',
      employeeCode: 'FT-100',
      email: 'new.employee@example.com',
    );

    expect(result, isA<FtOk<Map<String, dynamic>>>());
    expect(requestBody, {
      'full_name': 'New Employee',
      'employee_code': 'FT-100',
      'email': 'new.employee@example.com',
    });
  });

  test('employee invitation returns server conflicts as errors', () async {
    final api = apiWith(MockClient(
      (_) async => http.Response(
        jsonEncode({'detail': 'That employee ID is already in use.'}),
        409,
      ),
    ));

    final result = await api.inviteEmployee(
      fullName: 'New Employee',
      employeeCode: 'FT-100',
      email: 'new.employee@example.com',
    );

    expect(result, isA<FtErr<Map<String, dynamic>>>());
    expect(
      (result as FtErr<Map<String, dynamic>>).message,
      'Employee invitation failed: That employee ID is already in use.',
    );
  });

  Map<String, dynamic> verifyBody(Map<String, dynamic> extra) => {
        'status': 'no_match',
        'matched': false,
        'threshold': 0.6,
        'message': 'Face not recognized',
        ...extra,
      };

  test('a no-match answer is a normal result and never counts as matched',
      () async {
    final api = apiWith(MockClient(
      (_) async =>
          http.Response(jsonEncode(verifyBody({'distance': 0.9})), 200),
    ));
    final r = await api.verify(
      descriptor: List.filled(128, 0.0),
      purpose: 'check_in',
      captureImageBase64: 'AAAAAAAA',
      liveness: const {},
    );
    expect(r, isA<FtOk<FaceVerifyResult>>());
    expect((r as FtOk<FaceVerifyResult>).data.matched, isFalse);
  });

  test('a matched answer carries the registered employee name', () async {
    final api = apiWith(MockClient(
      (_) async => http.Response(
        jsonEncode(verifyBody({
          'status': 'ok',
          'matched': true,
          'distance': 0.2,
          'event_id': 'e1',
          'employee_id': 'employee-1',
          'employee_name': 'Ravi Kumar',
          'employee_code': 'FT-100',
        })),
        200,
      ),
    ));
    final r = await api.verify(
      descriptor: List.filled(128, 0.0),
      purpose: 'check_in',
      captureImageBase64: 'AAAAAAAA',
      liveness: const {},
    );
    final employee = (r as FtOk<FaceVerifyResult>).data;
    expect(employee.employeeId, 'employee-1');
    expect(employee.employeeName, 'Ravi Kumar');
    expect(employee.employeeCode, 'FT-100');
  });

  test('enrollment sends four ordered descriptors and only the front photo',
      () async {
    Map<String, dynamic>? requestBody;
    final api = apiWith(MockClient((request) async {
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'ok': true,
          'sample_count': 4,
          'photo_stored': true,
          'message': 'Enrolled',
        }),
        200,
      );
    }));

    final result = await api.enroll(
      descriptors: List.generate(4, (_) => List.filled(128, 0.0)),
      consent: true,
      captureImagesBase64: const [
        'front-image',
        'left-image',
        'right-image',
        'up-image',
      ],
      capturePoses: const ['front', 'left', 'right', 'up'],
    );

    expect(result, isA<FtOk<Map<String, dynamic>>>());
    expect(requestBody?['capture_image_base64'], 'front-image');
    expect(requestBody?.containsKey('capture_images_base64'), isFalse);
    expect(
      requestBody?['capture_poses'],
      ['front', 'left', 'right', 'up'],
    );
    expect(requestBody?.containsKey('liveness'), isFalse);
    expect(requestBody?.containsKey('liveness_frames_base64'), isFalse);
  });

  test('enrollment displays the actual non-JSON service error', () async {
    final api = apiWith(MockClient(
      (_) async =>
          http.Response('Supabase RPC failed: Invalid embeddings', 502),
    ));

    final result = await api.enroll(
      descriptors: List.generate(4, (_) => List.filled(128, 0.0)),
      consent: true,
      captureImagesBase64: const [
        'front-image',
        'left-image',
        'right-image',
        'up-image',
      ],
      capturePoses: const ['front', 'left', 'right', 'up'],
    );

    expect(result, isA<FtErr<Map<String, dynamic>>>());
    expect(
      (result as FtErr<Map<String, dynamic>>).message,
      contains('Supabase RPC failed: Invalid embeddings'),
    );
  });

  test('enrollment does not treat an unconfirmed response as success',
      () async {
    final api = apiWith(MockClient(
      (_) async => http.Response(
        jsonEncode({'ok': false, 'message': 'Enrollment failed'}),
        200,
      ),
    ));

    final result = await api.enroll(
      descriptors: List.generate(4, (_) => List.filled(128, 0.0)),
      consent: true,
      captureImagesBase64: const [
        'front-image',
        'left-image',
        'right-image',
        'up-image',
      ],
      capturePoses: const ['front', 'left', 'right', 'up'],
    );

    expect(result, isA<FtErr<Map<String, dynamic>>>());
    expect(
      (result as FtErr<Map<String, dynamic>>).message,
      contains('did not confirm registration'),
    );
  });

  test('enrollment rejects partial backend persistence', () async {
    final api = apiWith(MockClient(
      (_) async => http.Response(
        jsonEncode({
          'ok': true,
          'sample_count': 3,
          'photo_stored': true,
          'message': 'Enrolled',
        }),
        200,
      ),
    ));

    final result = await api.enroll(
      descriptors: List.generate(4, (_) => List.filled(128, 0.0)),
      consent: true,
      captureImagesBase64: const [
        'front-image',
        'left-image',
        'right-image',
        'up-image',
      ],
      capturePoses: const ['front', 'left', 'right', 'up'],
    );

    expect(result, isA<FtErr<Map<String, dynamic>>>());
    expect(
      (result as FtErr<Map<String, dynamic>>).message,
      contains('all four samples'),
    );
  });

  test('rate limit and server errors are errors, not match results', () async {
    final limited = apiWith(MockClient(
      (_) async => http.Response(
          jsonEncode({'detail': 'Too many failed attempts.'}), 429),
    ));
    final r1 = await limited.verify(
      descriptor: List.filled(128, 0.0),
      purpose: 'check_in',
      captureImageBase64: 'AAAAAAAA',
      liveness: const {},
    );
    expect(r1, isA<FtErr<FaceVerifyResult>>());
    expect((r1 as FtErr<FaceVerifyResult>).message,
        contains('Too many failed attempts'));

    final serverError =
        apiWith(MockClient((_) async => http.Response('bad gateway', 502)));
    final r2 = await serverError.verify(
      descriptor: List.filled(128, 0.0),
      purpose: 'check_in',
      captureImageBase64: 'AAAAAAAA',
      liveness: const {},
    );
    expect(r2, isA<FtErr<FaceVerifyResult>>());
  });

  test('face service server errors preserve the backend diagnostic', () async {
    final api = apiWith(MockClient(
      (_) async => http.Response(
        jsonEncode({'detail': 'Supabase readiness check timed out'}),
        503,
      ),
    ));

    final result = await api.verify(
      descriptor: List.filled(128, 0.0),
      purpose: 'check_in',
      captureImageBase64: 'AAAAAAAA',
      liveness: const {},
    );

    expect(result, isA<FtErr<FaceVerifyResult>>());
    expect(
      (result as FtErr<FaceVerifyResult>).message,
      contains('Supabase readiness check timed out'),
    );
  });

  test('network failure gives a clear message', () async {
    final api =
        apiWith(MockClient((_) async => throw http.ClientException('boom')));
    final r = await api.verify(
      descriptor: List.filled(128, 0.0),
      purpose: 'check_in',
      captureImageBase64: 'AAAAAAAA',
      liveness: const {},
    );
    expect((r as FtErr<FaceVerifyResult>).message,
        contains('Cannot reach the face service'));
  });
}
