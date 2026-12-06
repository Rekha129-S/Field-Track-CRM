import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/src/auth_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('signup, sign-in, local sign-out, then another employee can sign in',
      () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/signup')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['email'], 'first@example.com');
          expect(body['data'], {
            'full_name': 'First Employee',
            'employee_code': 'FT-101',
          });
          return http.Response(
            jsonEncode(_user('first-user', 'first@example.com')),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.endsWith('/token')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final firstEmployee = body['email'] == 'first@example.com';
          return http.Response(
            jsonEncode(_session(
              firstEmployee ? 'first-user' : 'second-user',
              body['email'] as String,
            )),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.endsWith('/logout')) {
          return http.Response('', 204);
        }
        fail('Unexpected Supabase request: ${request.method} ${request.url}');
      }),
    );
    final auth = AuthRepository(client: client);
    addTearDown(client.dispose);

    final signup = await auth.signUpEmployee(
      fullName: ' First Employee ',
      employeeCode: ' FT-101 ',
      email: ' First@Example.com ',
      password: 'first-password',
    );
    expect(signup.user?.id, 'first-user');
    expect(signup.session, isNull);
    expect(client.auth.currentSession, isNull);

    await auth.signIn(
      email: 'First@Example.com',
      password: 'first-password',
    );
    expect(client.auth.currentUser?.id, 'first-user');

    await auth.signOut();
    expect(client.auth.currentSession, isNull);
    expect(requests.any((request) => request.url.path.endsWith('/logout')),
        isTrue);

    await auth.signIn(
      email: 'second@example.com',
      password: 'second-password',
    );
    expect(client.auth.currentUser?.id, 'second-user');
  });

  test('invalid credentials remain an explicit auth error', () async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'code': 'invalid_credentials',
            'msg': 'Invalid login credentials',
          }),
          400,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final auth = AuthRepository(client: client);
    addTearDown(client.dispose);

    await expectLater(
      auth.signIn(email: 'employee@example.com', password: 'wrong-password'),
      throwsA(
        isA<AuthApiException>().having(
          (error) => error.message,
          'message',
          contains('Invalid login credentials'),
        ),
      ),
    );
  });
}

Map<String, dynamic> _user(String id, String email) => {
      'id': id,
      'aud': 'authenticated',
      'role': 'authenticated',
      'email': email,
      'app_metadata': {
        'provider': 'email',
        'providers': ['email'],
      },
      'user_metadata': {},
      'created_at': '2026-01-01T00:00:00.000Z',
    };

Map<String, dynamic> _session(String id, String email) => {
      'access_token': 'access-$id',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'refresh-$id',
      'user': _user(id, email),
    };
