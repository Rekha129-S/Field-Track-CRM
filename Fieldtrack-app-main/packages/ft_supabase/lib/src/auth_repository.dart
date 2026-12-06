import 'package:supabase_flutter/supabase_flutter.dart';

import 'ft_supabase_client.dart';

class AuthRepository {
  AuthRepository({SupabaseClient? client}) : _client = client ?? FtSupabase.client;

  final SupabaseClient _client;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  Future<AuthResponse> signUpEmployee({
    required String fullName,
    required String employeeCode,
    required String email,
    required String password,
  }) {
    return _client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'employee_code': employeeCode.trim(),
      },
    );
  }

  Future<void> signOut() {
    return _client.auth.signOut(scope: SignOutScope.local);
  }
}
