import 'package:flutter_test/flutter_test.dart';
import 'package:ft_face/src/face_capture_platform.dart';

void main() {
  test('photo-only capture accepts missing blink evidence', () {
    expect(
      normalizeLivenessEvidence(null, requireBlink: false),
      isEmpty,
    );
  });

  test('blink-required capture still rejects missing evidence', () {
    expect(
      normalizeLivenessEvidence(null, requireBlink: true),
      isNull,
    );
  });

  test('capture preserves available blink evidence', () {
    expect(
      normalizeLivenessEvidence(
        const {'blinks': 1},
        requireBlink: true,
      ),
      {'blinks': 1},
    );
  });

  test('enrollment accepts only four ordered pose images and descriptors', () {
    expect(
      hasCompleteEnrollmentSamples(
        expectedCount: 4,
        descriptors: List.generate(4, (_) => List.filled(128, 0.01)),
        images: const [
          'front',
          'left',
          'right',
          'up',
        ],
        poses: const ['front', 'left', 'right', 'up'],
      ),
      isTrue,
    );
  });

  test('enrollment rejects missing or out-of-order poses and descriptors', () {
    expect(
      hasCompleteEnrollmentSamples(
        expectedCount: 4,
        descriptors: List.generate(4, (_) => List.filled(128, 0.01)),
        images: const ['front', 'left', 'right'],
        poses: const ['front', 'left', 'right'],
      ),
      isFalse,
    );
    expect(
      hasCompleteEnrollmentSamples(
        expectedCount: 4,
        descriptors: List.generate(4, (_) => List.filled(128, 0.01)),
        images: const ['front', 'left', 'right', 'up'],
        poses: const ['front', 'right', 'left', 'up'],
      ),
      isFalse,
    );
    expect(
      hasCompleteEnrollmentSamples(
        expectedCount: 4,
        descriptors: const [],
        images: const ['front', 'left', 'right', 'up'],
        poses: const ['front', 'left', 'right', 'up'],
      ),
      isFalse,
    );
  });
}
