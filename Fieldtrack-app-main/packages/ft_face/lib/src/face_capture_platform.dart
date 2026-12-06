import 'package:flutter/widgets.dart';

enum FaceCaptureModeName { enroll, verify }

class FaceCaptureResult {
  const FaceCaptureResult({
    required this.descriptors,
    required this.photoBase64,
    this.sampleImagesBase64 = const [],
    this.samplePoses = const [],
    this.livenessFramesBase64 = const [],
    this.liveness,
  });

  final List<List<double>> descriptors;
  final String photoBase64;
  final List<String> sampleImagesBase64;
  final List<String> samplePoses;
  final List<String> livenessFramesBase64;

  /// Challenge evidence from the bridge; enrollment does not request a blink.
  final Map<String, dynamic>? liveness;
}

class FaceCaptureConfig {
  const FaceCaptureConfig({
    required this.mode,
    required this.requireBlink,
    this.sampleCount = 4,
  });

  final FaceCaptureModeName mode;
  final bool requireBlink;
  final int sampleCount;
}

Map<String, dynamic>? normalizeLivenessEvidence(
  Object? evidence, {
  required bool requireBlink,
}) {
  if (evidence is Map) return Map<String, dynamic>.from(evidence);
  if (!requireBlink) return const {};
  return null;
}

bool hasCompleteEnrollmentSamples({
  required int expectedCount,
  required List<List<double>> descriptors,
  required List<String> images,
  required List<String> poses,
}) {
  const requiredPoses = ['front', 'left', 'right', 'up'];
  return expectedCount == requiredPoses.length &&
      images.length == requiredPoses.length &&
      images.every((image) => image.isNotEmpty) &&
      descriptors.length == images.length &&
      descriptors.every(
        (descriptor) =>
            descriptor.length == 128 &&
            descriptor.every((value) => value.isFinite),
      ) &&
      poses.length == requiredPoses.length &&
      poses.asMap().entries.every(
            (entry) => entry.value == requiredPoses[entry.key],
          );
}

abstract class FaceCapturePlatform {
  Widget build({
    required FaceCaptureConfig config,
    required void Function(FaceCaptureResult capture) onCapture,
    required void Function(String message) onStatus,
    required void Function(String message) onError,
  });
}
