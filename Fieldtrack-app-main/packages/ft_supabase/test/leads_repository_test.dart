import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/src/leads_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('lead insert sends company and legacy customer names', () async {
    Map<String, dynamic>? inserted;
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/token')) {
          return http.Response(
            jsonEncode(_session()),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path.endsWith('/leads') &&
            request.method == 'POST') {
          inserted = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(_leadRow()),
            201,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        fail('Unexpected Supabase request: ${request.method} ${request.url}');
      }),
    );
    addTearDown(client.dispose);

    await client.auth.signInWithPassword(
      email: 'employee@example.com',
      password: 'password',
    );
    final result = await LeadsRepository(client: client).save(
      companyName: ' Example Company ',
      contactName: 'Example Contact',
      email: '',
      phone: '',
      status: 'new',
      source: '',
      notes: '',
      assignedTo: null,
    );

    result.when(
      ok: (_) {},
      err: (message) => fail(message),
    );
    expect(inserted?['company_name'], 'Example Company');
    expect(inserted?['customer_name'], 'Example Company');
    expect(inserted?['created_by'], 'employee-id');
  });
}

Map<String, dynamic> _session() => {
      'access_token': 'access-employee-id',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'refresh-employee-id',
      'user': {
        'id': 'employee-id',
        'aud': 'authenticated',
        'role': 'authenticated',
        'email': 'employee@example.com',
        'app_metadata': {
          'provider': 'email',
          'providers': ['email'],
        },
        'user_metadata': {},
        'created_at': '2026-01-01T00:00:00.000Z',
      },
    };

Map<String, dynamic> _leadRow() => {
      'id': 'lead-id',
      'company_name': 'Example Company',
      'customer_name': 'Example Company',
      'contact_name': 'Example Contact',
      'status': 'new',
      'source': '',
      'notes': '',
      'created_by': 'employee-id',
      'assigned_to': 'employee-id',
      'created_at': '2026-01-01T00:00:00.000Z',
      'updated_at': '2026-01-01T00:00:00.000Z',
    };
