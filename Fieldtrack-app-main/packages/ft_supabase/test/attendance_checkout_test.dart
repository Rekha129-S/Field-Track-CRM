import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/src/attendance_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('checkout updates photo and GPS without face verification fields',
      () async {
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
        if (request.url.path.endsWith('/attendance') &&
            request.method == 'PATCH') {
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          expect(payload['check_out_lat'], 12.9716);
          expect(payload['check_out_lng'], 77.5946);
          expect(payload['check_out_work_photo_path'],
              'employee-id/checkout/photo.jpg');
          expect(payload.keys, isNot(contains('check_out_face_verified_at')));
          expect(
              payload.keys, isNot(contains('check_out_face_match_distance')));
          expect(
              payload.keys, isNot(contains('check_out_face_verify_event_id')));
          return http.Response(
            jsonEncode({
              'id': 'attendance-id',
              'user_id': 'employee-id',
              'work_date': '2026-12-04',
              'attendance_status': 'present',
              'check_in': '2026-12-04T08:30:00.000Z',
              'check_out': '2026-12-04T17:00:00.000Z',
              'check_out_work_photo_path': 'employee-id/checkout/photo.jpg',
            }),
            200,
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
    final result = await AttendanceRepository(client: client).checkOut(
      attendanceId: 'attendance-id',
      lat: 12.9716,
      lng: 77.5946,
      checkoutPhotoPath: 'employee-id/checkout/photo.jpg',
    );

    result.when(
      ok: (attendance) {
        expect(attendance.id, 'attendance-id');
        expect(
            attendance.checkOutWorkPhotoPath, 'employee-id/checkout/photo.jpg');
      },
      err: (message) => fail(message),
    );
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
