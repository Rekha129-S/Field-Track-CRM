import 'package:flutter/material.dart';

import 'face_capture_platform.dart';

/// Fallback when neither dart:html nor dart:io face impl is selected.
class FaceCapturePlatformImpl implements FaceCapturePlatform {
  @override
  Widget build({
    required FaceCaptureConfig config,
    required void Function(FaceCaptureResult capture) onCapture,
    required void Function(String message) onStatus,
    required void Function(String message) onError,
  }) {
    onError('Face capture is not supported on this platform.');
    return const Center(child: Text('Face capture unavailable'));
  }
}
