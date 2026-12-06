import 'package:flutter/material.dart';

import 'face_capture_platform.dart';
import 'face_capture_stub.dart'
    if (dart.library.html) 'face_capture_web.dart'
    if (dart.library.io) 'face_capture_io.dart' as impl;

/// Modes for the embedded face-api.js bridge (Decision A1).
enum FaceCaptureMode { enroll, verify }

/// Hosts FaceAttend-compatible face-api.js (A1).
///
/// - **Web:** same-origin iframe → getUserMedia (needs HTTPS).
/// - **Mobile:** InAppWebView + local asset server.
class FaceCaptureWebView extends StatefulWidget {
  const FaceCaptureWebView({
    super.key,
    required this.mode,
    required this.requireBlink,
    required this.onCapture,
    required this.onStatus,
    required this.onError,
    this.sampleCount = 4,
  });

  final FaceCaptureMode mode;
  final bool requireBlink;
  final int sampleCount;
  final void Function(FaceCaptureResult capture) onCapture;
  final void Function(String message) onStatus;
  final void Function(String message) onError;

  @override
  State<FaceCaptureWebView> createState() => _FaceCaptureWebViewState();
}

class _FaceCaptureWebViewState extends State<FaceCaptureWebView> {
  final _platform = impl.FaceCapturePlatformImpl();

  @override
  Widget build(BuildContext context) {
    return _platform.build(
      config: FaceCaptureConfig(
        mode: widget.mode == FaceCaptureMode.enroll
            ? FaceCaptureModeName.enroll
            : FaceCaptureModeName.verify,
        requireBlink:
            widget.mode == FaceCaptureMode.enroll ? false : widget.requireBlink,
        sampleCount: widget.sampleCount,
      ),
      onCapture: widget.onCapture,
      onStatus: widget.onStatus,
      onError: widget.onError,
    );
  }
}
