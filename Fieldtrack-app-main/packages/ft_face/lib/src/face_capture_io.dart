import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'face_capture_platform.dart';

/// One shared asset server for every face WebView.
///
/// A fixed port used to be bound/closed per widget. On a retry the new widget tried to
/// bind 8089 before the previous server had released it, so the bridge failed to start.
/// Here the server is reference-counted and reused, and it falls back to the next free
/// port if 8089 is taken by something else.
class _BridgeServer {
  static InAppLocalhostServer? _server;
  static int _port = 0;
  static int _refs = 0;
  static Future<int>? _starting;

  static const _ports = [8089, 8090, 8091, 8092, 8093];

  static Future<int> acquire() async {
    _refs++;
    try {
      if (_server != null && _server!.isRunning()) return _port;
      return await (_starting ??= _start());
    } catch (_) {
      _refs--;
      _starting = null; // allow a clean retry after a failed start
      rethrow;
    }
  }

  static Future<int> _start() async {
    Object? lastError;
    for (final port in _ports) {
      final server = InAppLocalhostServer(documentRoot: 'assets', port: port);
      try {
        await server.start();
        _server = server;
        _port = port;
        return port;
      } catch (e) {
        lastError = e;
      }
    }
    throw StateError('Could not start the local face server: $lastError');
  }

  static Future<void> release() async {
    if (_refs > 0) _refs--;
    if (_refs == 0) {
      final server = _server;
      _server = null;
      _starting = null;
      try {
        await server?.close();
      } catch (_) {}
    }
  }
}

/// Android / iOS / desktop: InAppWebView + local asset server.
class FaceCapturePlatformImpl implements FaceCapturePlatform {
  @override
  Widget build({
    required FaceCaptureConfig config,
    required void Function(FaceCaptureResult capture) onCapture,
    required void Function(String message) onStatus,
    required void Function(String message) onError,
  }) {
    return _IoFaceWebView(
      config: config,
      onCapture: onCapture,
      onStatus: onStatus,
      onError: onError,
    );
  }
}

class _IoFaceWebView extends StatefulWidget {
  const _IoFaceWebView({
    required this.config,
    required this.onCapture,
    required this.onStatus,
    required this.onError,
  });

  final FaceCaptureConfig config;
  final void Function(FaceCaptureResult capture) onCapture;
  final void Function(String message) onStatus;
  final void Function(String message) onError;

  @override
  State<_IoFaceWebView> createState() => _IoFaceWebViewState();
}

class _IoFaceWebViewState extends State<_IoFaceWebView> {
  String? _startUrl;
  String? _bootError;
  bool _serverAcquired = false;
  bool _heardFromBridge = false;
  bool _finished = false;
  Timer? _watchdog;

  /// If the page never reports anything the engine failed to start (blocked WebView,
  /// missing assets, JS crash). Surface that instead of spinning forever.
  static const _bridgeStartTimeout = Duration(seconds: 25);

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      // Fail fast and clearly if the bridge or models were not packaged into the app.
      for (final asset in const [
        'assets/face_bridge/index.html',
        'assets/face_bridge/common.js',
        'assets/face_bridge/face_logic.js',
        'assets/face_bridge/face-api.js',
        'assets/face_bridge/models/tiny_face_detector_model-weights_manifest.json',
        'assets/face_bridge/models/face_landmark_68_model-weights_manifest.json',
        'assets/face_bridge/models/face_recognition_model-weights_manifest.json',
      ]) {
        try {
          await rootBundle.load(asset);
        } catch (_) {
          throw StateError(
            'Face engine file missing from the app build: $asset',
          );
        }
      }
      final port = await _BridgeServer.acquire();
      _serverAcquired = true;
      if (!mounted) return;
      final mode = widget.config.mode == FaceCaptureModeName.enroll
          ? 'enroll'
          : 'verify';
      final token = DateTime.now().microsecondsSinceEpoch.toString();
      setState(() {
        _startUrl = 'http://localhost:$port/face_bridge/index.html?mode=$mode'
            '&requireBlink=${widget.config.requireBlink}'
            '&sampleCount=${widget.config.sampleCount}&autostart=1'
            '&messageToken=$token';
      });
      _watchdog = Timer(_bridgeStartTimeout, () {
        if (!_heardFromBridge && !_finished && mounted) {
          _fail(
            'The face engine did not start. Close and reopen Check-in. '
            'If this keeps happening, update the app.',
          );
        }
      });
    } catch (e) {
      _fail('Face engine failed to start: ${e is StateError ? e.message : e}');
    }
  }

  void _fail(String message) {
    if (_finished) return;
    _finished = true;
    _watchdog?.cancel();
    if (!mounted) return;
    setState(() => _bootError = message);
    widget.onError(message);
  }

  void _handleMessage(String raw) {
    if (_finished) return;
    _heardFromBridge = true;
    try {
      final msg = jsonDecode(raw) as Map<String, dynamic>;
      final type = msg['type'] as String? ?? '';
      if (type == 'status') {
        widget.onStatus(msg['message'] as String? ?? '');
      } else if (type == 'error') {
        _finished = true;
        _watchdog?.cancel();
        widget.onError(msg['message'] as String? ?? 'Face capture error');
      } else if (type == 'descriptors' || type == 'descriptor') {
        final rawDescriptors =
            type == 'descriptors' ? msg['descriptors'] : [msg['descriptor']];
        final photoBase64 = msg['photoBase64'];
        if (rawDescriptors is! List ||
            photoBase64 is! String ||
            photoBase64.isEmpty) {
          _finished = true;
          widget.onError('Camera did not provide a valid capture.');
          return;
        }
        final descriptors = rawDescriptors
            .map((d) => (d as List).map((x) => (x as num).toDouble()).toList())
            .toList();
        final rawSampleImages = msg['sampleImagesBase64'];
        final sampleImagesBase64 = rawSampleImages is List
            ? rawSampleImages.whereType<String>().toList()
            : const <String>[];
        final rawSamplePoses = msg['samplePoses'];
        final samplePoses = rawSamplePoses is List
            ? rawSamplePoses.whereType<String>().toList()
            : const <String>[];
        if (widget.config.mode == FaceCaptureModeName.enroll &&
            !hasCompleteEnrollmentSamples(
              expectedCount: widget.config.sampleCount,
              descriptors: descriptors,
              images: sampleImagesBase64,
              poses: samplePoses,
            )) {
          _finished = true;
          widget.onError(
            'Face samples were incomplete. Refresh the app and capture again.',
          );
          return;
        }
        final requireBlink = widget.config.mode == FaceCaptureModeName.verify &&
            widget.config.requireBlink;
        final liveness = normalizeLivenessEvidence(
          msg['liveness'],
          requireBlink: requireBlink,
        );
        if (liveness == null) {
          _finished = true;
          widget.onError('The liveness check did not complete. Please retry.');
          return;
        }
        final rawLivenessFrames = msg['livenessFramesBase64'];
        final livenessFramesBase64 = rawLivenessFrames is List
            ? rawLivenessFrames.whereType<String>().toList()
            : const <String>[];
        if (requireBlink && livenessFramesBase64.length < 3) {
          _finished = true;
          widget.onError(
            'Blink evidence was incomplete. Face the camera and retry.',
          );
          return;
        }
        _finished = true;
        _watchdog?.cancel();
        widget.onCapture(
          FaceCaptureResult(
            descriptors: descriptors,
            photoBase64: photoBase64,
            sampleImagesBase64: sampleImagesBase64,
            samplePoses: samplePoses,
            livenessFramesBase64: livenessFramesBase64,
            liveness: liveness,
          ),
        );
      }
    } catch (e) {
      _finished = true;
      _watchdog?.cancel();
      widget.onError('Bad bridge message: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_bootError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_bootError!, textAlign: TextAlign.center),
        ),
      );
    }
    if (_startUrl == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(_startUrl!)),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        mediaPlaybackRequiresUserGesture: false,
        allowsInlineMediaPlayback: true,
        iframeAllow: 'camera',
        // Hybrid composition renders the camera <video> reliably on Samsung (One UI)
        // devices; the virtual-display path can show a black preview.
        useHybridComposition: true,
        supportZoom: false,
        domStorageEnabled: true,
        isInspectable: kDebugMode,
      ),
      onWebViewCreated: (controller) {
        controller.addJavaScriptHandler(
          handlerName: 'ftFace',
          callback: (args) {
            if (args.isNotEmpty) {
              _handleMessage(args.first.toString());
            }
            return null;
          },
        );
      },
      // Grant ONLY the camera to the bridge page (never microphone / other resources).
      onPermissionRequest: (controller, request) async {
        final wantsCamera = request.resources.contains(
          PermissionResourceType.CAMERA,
        );
        return PermissionResponse(
          resources: wantsCamera ? [PermissionResourceType.CAMERA] : [],
          action: wantsCamera
              ? PermissionResponseAction.GRANT
              : PermissionResponseAction.DENY,
        );
      },
      onReceivedError: (controller, request, error) {
        final url = request.url.toString();
        if (url.contains('face_bridge')) {
          _fail(
            'Face engine could not load (${error.description}). '
            'Close and reopen Check-in.',
          );
        }
      },
      onReceivedHttpError: (controller, request, response) {
        final url = request.url.toString();
        if (url.contains('face_bridge') && (response.statusCode ?? 0) >= 400) {
          _fail(
            'Face engine file missing from the app build: '
            '${request.url.path}',
          );
        }
      },
      onConsoleMessage: (controller, consoleMessage) {
        if (kDebugMode) {
          debugPrint('face_bridge: ${consoleMessage.message}');
        }
      },
    );
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    if (_serverAcquired) {
      _serverAcquired = false;
      unawaited(_BridgeServer.release());
    }
    super.dispose();
  }
}
