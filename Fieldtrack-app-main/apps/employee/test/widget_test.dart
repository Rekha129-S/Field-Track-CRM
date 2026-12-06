import 'package:employee/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('face service URL has no localhost default (phones cannot reach it)',
      () {
    // Tests run without --dart-define, so the URL is empty and reported as a problem
    // instead of silently pointing at localhost.
    expect(AppConfig.faceVerifyUrl, isEmpty);
    expect(AppConfig.faceServiceProblem, isNotNull);
  });

  test('check-in blink follows the API and uses the build setting as fallback',
      () {
    expect(
      AppConfig.shouldRequireCheckInBlink(null),
      AppConfig.faceRequireBlink,
    );
    expect(AppConfig.shouldRequireCheckInBlink(true), isTrue);
    expect(AppConfig.shouldRequireCheckInBlink(false), isFalse);
  });
}
