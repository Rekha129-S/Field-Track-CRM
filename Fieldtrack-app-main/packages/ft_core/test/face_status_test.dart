import 'package:ft_core/ft_core.dart';
import 'package:test/test.dart';

void main() {
  test('face status keeps blink liveness enabled when omitted by the API', () {
    final status = FaceStatus.fromJson(const {'enrolled': false});

    expect(status.requireBlinkDefault, isTrue);
  });

  test('face status honors the explicit demo setting from the API', () {
    final status = FaceStatus.fromJson(const {
      'enrolled': false,
      'require_blink_default': false,
      'require_blink_for_enrollment': false,
    });

    expect(status.requireBlinkDefault, isFalse);
    expect(status.requireBlinkForEnrollment, isFalse);
  });

  test('face status does not require enrollment blink when omitted', () {
    final status = FaceStatus.fromJson(const {'enrolled': false});

    expect(status.requireBlinkForEnrollment, isFalse);
  });
}
