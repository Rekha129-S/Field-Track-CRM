import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'face_capture_platform.dart';

/// Flutter web: same-origin iframe loading face_bridge + getUserMedia.
/// Requires HTTPS + CanvasKit (HtmlElementView). Browser prompts for camera.
class FaceCapturePlatformImpl implements FaceCapturePlatform {
  static int _viewSeq = 0;

  @override
  Widget build({
    required FaceCaptureConfig config,
    required void Function(FaceCaptureResult capture) onCapture,
    required void Function(String message) onStatus,
    required void Function(String message) onError,
  }) {
    return _WebFaceIFrame(
      config: config,
      onCapture: onCapture,
      onStatus: onStatus,
      onError: onError,
    );
  }
}

class _WebFaceIFrame extends StatefulWidget {
  const _WebFaceIFrame({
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
  State<_WebFaceIFrame> createState() => _WebFaceIFrameState();
}

class _WebFaceIFrameState extends State<_WebFaceIFrame> {
  late final String _viewType;
  late final String _iframeSrc;
  late final String _messageToken;
  StreamSubscription<html.MessageEvent>? _sub;
  html.IFrameElement? _iframe;
  bool _factoryRegistered = false;
  bool _finished = false;

  void _emitError(String message) {
    if (_finished) return;
    _finished = true;
    _emit(() => widget.onError(message));
  }

  void _emit(void Function() fn) {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      if (!mounted) return;
      fn();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      fn();
    });
  }

  @override
  void initState() {
    super.initState();
    final viewId = FaceCapturePlatformImpl._viewSeq++;
    _viewType = 'ft-face-bridge-$viewId';
    _messageToken = '${DateTime.now().microsecondsSinceEpoch}-$viewId';

    final mode =
        widget.config.mode == FaceCaptureModeName.enroll ? 'enroll' : 'verify';
    // Absolute path from site root — more reliable than relative in platform views.
    _iframeSrc = Uri(
      path: '/assets/assets/face_bridge/index.html',
      queryParameters: {
        'mode': mode,
        'requireBlink': '${widget.config.requireBlink}',
        'sampleCount': '${widget.config.sampleCount}',
        'autostart': '1',
        'messageToken': _messageToken,
        't': '${DateTime.now().millisecondsSinceEpoch}', // bust stale SW
      },
    ).toString();

    final secure = html.window.isSecureContext ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!secure) {
        _emitError(
          'Camera needs HTTPS. Open the https:// preview URL (not http://).',
        );
      } else {
        widget.onStatus('Opening camera… Allow when the browser prompts.');
      }
    });

    try {
      ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
        final iframe = html.IFrameElement()
          ..id = 'ft-face-$viewId'
          ..src = _iframeSrc
          ..style.border = 'none'
          ..style.width = '100%'
          ..style.height = '100%'
          ..style.backgroundColor = '#020617';
        // Required for getUserMedia inside iframe (Permissions-Policy delegation).
        iframe.setAttribute(
          'allow',
          'camera *; autoplay *',
        );
        iframe.allow = 'camera; autoplay';
        iframe.setAttribute('allowfullscreen', 'true');
        iframe.setAttribute('referrerpolicy', 'no-referrer-when-downgrade');
        iframe.onError.listen((_) {
          _emitError(
            'Camera bridge failed to load. Reload on HTTPS and try again.',
          );
        });
        iframe.onLoad.listen((_) {
          _emit(() => widget.onStatus('Camera bridge loaded…'));
        });
        _iframe = iframe;
        return iframe;
      });
      _factoryRegistered = true;
    } catch (e) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _emitError('Camera view failed to start: $e');
      });
    }

    _sub = html.window.onMessage.listen(_onMessage);
  }

  void _onMessage(html.MessageEvent event) {
    if (_finished) return;
    if (event.origin != html.window.location.origin) return;
    Map<String, dynamic>? map;
    final data = event.data;
    if (data is Map) {
      map = Map<String, dynamic>.from(data);
    } else if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) map = Map<String, dynamic>.from(decoded);
      } catch (_) {
        return;
      }
    } else {
      return;
    }
    if (map == null ||
        map['source'] != 'ftFace' ||
        map['token'] != _messageToken) {
      return;
    }
    final type = map['type'] as String? ?? '';
    if (type == 'status') {
      final msg = map['message'] as String? ?? '';
      _emit(() => widget.onStatus(msg));
    } else if (type == 'error') {
      final msg = map['message'] as String? ?? 'Face capture error';
      _emit(() => widget.onError(msg));
    } else if (type == 'descriptors' || type == 'descriptor') {
      final rawDescriptors =
          type == 'descriptors' ? map['descriptors'] : [map['descriptor']];
      final photoBase64 = map['photoBase64'];
      if (rawDescriptors is! List ||
          photoBase64 is! String ||
          photoBase64.isEmpty) {
        _emitError('Camera did not provide a valid capture.');
        return;
      }
      try {
        final descriptors = rawDescriptors
            .map((d) => (d as List).map((x) => (x as num).toDouble()).toList())
            .toList();
        final rawSampleImages = map['sampleImagesBase64'];
        final sampleImagesBase64 = rawSampleImages is List
            ? rawSampleImages.whereType<String>().toList()
            : const <String>[];
        final rawSamplePoses = map['samplePoses'];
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
          _emitError(
            'Face samples were incomplete. Refresh the app and capture again.',
          );
          return;
        }
        final requireBlink = widget.config.mode == FaceCaptureModeName.verify &&
            widget.config.requireBlink;
        final liveness = normalizeLivenessEvidence(
          map['liveness'],
          requireBlink: requireBlink,
        );
        if (liveness == null) {
          _emitError('The liveness check did not complete. Please retry.');
          return;
        }
        final rawLivenessFrames = map['livenessFramesBase64'];
        final livenessFramesBase64 = rawLivenessFrames is List
            ? rawLivenessFrames.whereType<String>().toList()
            : const <String>[];
        if (requireBlink && livenessFramesBase64.length < 3) {
          _emitError('Blink evidence was incomplete. Face the camera and retry.');
          return;
        }
        _finished = true;
        _emit(
          () => widget.onCapture(
            FaceCaptureResult(
              descriptors: descriptors,
              photoBase64: photoBase64,
              sampleImagesBase64: sampleImagesBase64,
              samplePoses: samplePoses,
              livenessFramesBase64: livenessFramesBase64,
              liveness: liveness,
            ),
          ),
        );
      } catch (_) {
        _emitError('Camera returned an invalid face sample.');
      }
    }
  }

  @override
  void dispose() {
    _iframe?.contentWindow?.postMessage({
      'source': 'ftFaceHost',
      'type': 'stop',
    }, html.window.location.origin);
    _sub?.cancel();
    _iframe = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_factoryRegistered) {
      return const ColoredBox(
        color: Color(0xFF020617),
        child: Center(
          child: Text(
            'Camera unavailable',
            style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 12),
          ),
        ),
      );
    }
    // SizedBox.expand helps HtmlElementView attach with non-zero size.
    return SizedBox.expand(child: HtmlElementView(viewType: _viewType));
  }
}
