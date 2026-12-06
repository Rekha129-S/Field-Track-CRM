import 'package:flutter/foundation.dart' show kIsWeb;

/// Runtime config via --dart-define.
///
/// Example:
/// flutter run -d chrome \
///   --dart-define=SUPABASE_URL=https://xxx.supabase.co \
///   --dart-define=SUPABASE_ANON_KEY=eyJ... \
///   --dart-define=FACE_VERIFY_URL=https://face.your-domain.com
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// HTTPS URL of the deployed face_verify service. There is deliberately NO default:
  /// `localhost` on a phone is the phone itself, so a default would make every face
  /// check fail with "cannot reach the face service" on a real device.
  static const faceVerifyUrl = String.fromEnvironment(
    'FACE_VERIFY_URL',
    defaultValue: '',
  );

  static const faceRequireBlink = bool.fromEnvironment(
    'FACE_REQUIRE_BLINK',
    defaultValue: false,
  );

  static bool shouldRequireCheckInBlink(bool? serviceRequirement) =>
      serviceRequirement ?? faceRequireBlink;

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get hasFaceService => faceVerifyUrl.trim().isNotEmpty;

  /// Why the face service URL is unusable on this build, or null when it is fine.
  static String? get faceServiceProblem {
    final raw = faceVerifyUrl.trim();
    if (raw.isEmpty) {
      return 'FACE_VERIFY_URL was not set when this app was built.';
    }
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'FACE_VERIFY_URL is not a valid URL.';
    }
    final local = uri.host == 'localhost' || uri.host == '127.0.0.1';
    if (local && !kIsWeb) {
      // On web localhost is the developer machine; on a phone it is the phone itself.
      return 'FACE_VERIFY_URL points to localhost, which a phone cannot reach. '
          'Deploy face_verify over HTTPS and rebuild with that URL.';
    }
    if (uri.scheme != 'https' && !local) {
      return 'FACE_VERIFY_URL must be https:// (Android blocks plain http).';
    }
    return null;
  }
}
