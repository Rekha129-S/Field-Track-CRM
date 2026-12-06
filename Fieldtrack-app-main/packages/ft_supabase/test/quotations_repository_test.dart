import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/src/field_repositories.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('quotation create saves real line items and a server-default draft',
      () async {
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
        if (request.url.path.endsWith('/quotations') &&
            request.method == 'POST') {
          inserted = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(_quotationRow()),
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
    final result = await QuotationsRepository(client: client).create(
      customerName: ' Example Customer ',
      title: ' Field service ',
      lines: const [
        QuotationLine(
          description: 'Site inspection',
          quantity: 2,
          unitPrice: 125.5,
        ),
      ],
    );

    result.when(
      ok: (quotation) {
        expect(quotation.status, 'draft');
        expect(quotation.total, 251);
      },
      err: (message) => fail(message),
    );
    expect(inserted?['user_id'], 'employee-id');
    expect(inserted?['customer_name'], 'Example Customer');
    expect(inserted?['title'], 'Field service');
    expect(inserted?['total'], 251);
    expect(inserted?['status'], isNull);
    expect(
      (inserted?['line_items'] as List).single,
      {
        'description': 'Site inspection',
        'quantity': 2.0,
        'unit_price': 125.5,
        'total': 251.0,
      },
    );
  });

  test('missing quotations table explains which migration to apply', () async {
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
        if (request.url.path.endsWith('/quotations') &&
            request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'code': 'PGRST205',
              'message':
                  "Could not find the table 'public.quotations' in the schema cache",
              'details': null,
              'hint': null,
            }),
            404,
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
    final result = await QuotationsRepository(client: client).listMine();
    String? error;
    result.when(
      ok: (_) => fail('A missing quotations table must not look successful.'),
      err: (message) => error = message,
    );

    expect(error, contains('202612040008_quotations_and_expense_approval.sql'));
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

Map<String, dynamic> _quotationRow() => {
      'id': 'quotation-id',
      'customer_name': 'Example Customer',
      'title': 'Field service',
      'line_items': [
        {
          'description': 'Site inspection',
          'quantity': 2,
          'unit_price': 125.5,
          'total': 251,
        },
      ],
      'total': 251,
      'status': 'draft',
      'created_at': '2026-01-01T00:00:00.000Z',
    };
