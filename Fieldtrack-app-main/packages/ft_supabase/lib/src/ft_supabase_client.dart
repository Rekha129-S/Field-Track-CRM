import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FtSupabase {
  FtSupabase._();

  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> init({
    required String url,
    required String anonKey,
  }) async {
    await Supabase.initialize(
      url: url,
      // ignore: deprecated_member_use — publishableKey rename not required yet
      anonKey: anonKey,
      debug: kDebugMode,
    );
  }

  static Session? get session => client.auth.currentSession;
  static User? get user => client.auth.currentUser;
  static String? get accessToken => session?.accessToken;

  static Stream<AuthState> get onAuthStateChange => client.auth.onAuthStateChange;

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return client.auth.signInWithPassword(email: email, password: password);
  }

  static Future<void> signOut() =>
      client.auth.signOut(scope: SignOutScope.local);
}
