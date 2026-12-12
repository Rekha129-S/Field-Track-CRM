import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/src/attendance_repository.dart';
import 'package:ft_supabase/src/field_repositories.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('visit history falls back when place-name migration is not installed',
      () async {
    var modernSelectFailed = false;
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
        if (request.url.path.endsWith('/customer_visits') &&
            request.method == 'GET') {
          final columns = request.url.queryParameters['select'] ?? '';
          if (columns.contains('from_place_name')) {
            modernSelectFailed = true;
            return http.Response(
              jsonEncode({
                'code': '42703',
                'details': null,
                'hint': null,
                'message':
                    'column customer_visits.from_place_name does not exist',
              }),
              400,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          expect(modernSelectFailed, isTrue);
          expect(columns, isNot(contains('from_place_name')));
          return http.Response(
            jsonEncode([
              _visitRow()
                ..remove('from_place_name')
                ..remove('to_place_name')
            ]),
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
    final result = await VisitsRepository(client: client).listMine();

    result.when(
      ok: (visits) {
        expect(visits, hasLength(1));
        expect(visits.single.fromPlaceName, isEmpty);
      },
      err: (message) => fail(message),
    );
  });

  test(
      'visit history retains origin data without destination geocoding columns',
      () async {
    var modernSelectFailed = false;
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
        if (request.url.path.endsWith('/customer_visits') &&
            request.method == 'GET') {
          final columns = request.url.queryParameters['select'] ?? '';
          if (columns.contains('to_place_address')) {
            modernSelectFailed = true;
            return http.Response(
              jsonEncode({
                'code': '42703',
                'details': null,
                'hint': null,
                'message':
                    'column customer_visits.to_place_address does not exist',
              }),
              400,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          expect(modernSelectFailed, isTrue);
          expect(columns, contains('from_place_address'));
          expect(columns, isNot(contains('to_place_address')));
          return http.Response(
            jsonEncode([
              _visitRow()
                ..remove('to_place_address')
                ..remove('to_place_latitude')
                ..remove('to_place_longitude')
            ]),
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
    final result = await VisitsRepository(client: client).listMine();

    result.when(
      ok: (visits) {
        expect(visits, hasLength(1));
        expect(visits.single.fromPlaceName, 'Electronic City');
        expect(visits.single.toPlaceName, 'Bommanahalli');
        expect(visits.single.toPlaceAddress, isEmpty);
      },
      err: (message) => fail(message),
    );
  });

  test('starting a visit persists From and To place names', () async {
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
            request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'id': 'attendance-id',
              'user_id': 'employee-id',
              'work_date': AttendanceRepository.todayWorkDate(),
              'attendance_status': 'present',
              'check_in': DateTime.now().toUtc().toIso8601String(),
              'check_out': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path.endsWith('/customer_visits') &&
            request.method == 'GET') {
          expect(request.url.queryParameters['select'], 'id');
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path.endsWith('/customer_visits') &&
            request.method == 'POST') {
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          expect(payload['from_place_name'], 'Electronic City');
          expect(payload['from_place_address'], 'Electronic City, Bengaluru');
          expect(payload['from_place_latitude'], 12.845);
          expect(payload['from_place_longitude'], 77.66);
          expect(payload['to_place_name'], 'Bommanahalli');
          expect(payload['to_place_address'], 'Bommanahalli, Bengaluru');
          expect(payload['to_place_latitude'], 12.95);
          expect(payload['to_place_longitude'], 77.61);
          expect(payload['purpose'], 'Customer Support');
          return http.Response(
            jsonEncode({
              ..._visitRow(),
              'from_place_name': 'Electronic City',
              'from_place_address': 'Electronic City, Bengaluru',
              'from_place_latitude': 12.845,
              'from_place_longitude': 77.66,
              'to_place_name': 'Bommanahalli',
              'to_place_address': 'Bommanahalli, Bengaluru',
              'to_place_latitude': 12.95,
              'to_place_longitude': 77.61,
              'purpose': 'Customer Support',
            }),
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
    final result = await VisitsRepository(client: client).startVisit(
      attendanceId: 'attendance-id',
      distributorId: 'customer-id',
      distributorName: 'Example Customer',
      lat: 12.9716,
      lng: 77.5946,
      fromPlaceName: 'Electronic City',
      fromPlaceAddress: 'Electronic City, Bengaluru',
      fromPlaceLatitude: 12.845,
      fromPlaceLongitude: 77.66,
      toPlaceName: 'Bommanahalli',
      toPlaceAddress: 'Bommanahalli, Bengaluru',
      toPlaceLatitude: 12.95,
      toPlaceLongitude: 77.61,
      purpose: 'Customer Support',
    );

    result.when(
      ok: (visit) {
        expect(visit.fromPlaceName, 'Electronic City');
        expect(visit.fromPlaceAddress, 'Electronic City, Bengaluru');
        expect(visit.fromPlaceLatitude, 12.845);
        expect(visit.fromPlaceLongitude, 77.66);
        expect(visit.toPlaceName, 'Bommanahalli');
        expect(visit.toPlaceAddress, 'Bommanahalli, Bengaluru');
        expect(visit.toPlaceLatitude, 12.95);
        expect(visit.toPlaceLongitude, 77.61);
        expect(visit.purpose, 'Customer Support');
      },
      err: (message) => fail(message),
    );
  });

  test('scheduled visit saves the selected date, place, purpose, and notes',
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
        if (request.url.path.endsWith('/customer_visit_schedules') &&
            request.method == 'POST') {
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          expect(payload['distributor_id'], 'customer-id');
          expect(payload['distributor_name'], 'Example Customer');
          expect(payload['scheduled_at'], '2026-12-11T05:30:00.000Z');
          expect(payload['location_name'], 'Central Market');
          expect(payload['location_address'], 'Central Market, Bengaluru');
          expect(payload['location_latitude'], 12.845);
          expect(payload['location_longitude'], 77.66);
          expect(payload['purpose'], 'Customer Support');
          expect(payload['remarks'], 'Review the new order.');
          return http.Response(
            jsonEncode(_scheduledVisitRow()),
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
    final result = await ScheduledVisitsRepository(client: client).create(
      distributorId: 'customer-id',
      distributorName: 'Example Customer',
      scheduledAt: DateTime.utc(2026, 12, 11, 5, 30),
      locationName: 'Central Market',
      locationAddress: 'Central Market, Bengaluru',
      locationLatitude: 12.845,
      locationLongitude: 77.66,
      purpose: 'Customer Support',
      remarks: 'Review the new order.',
    );

    result.when(
      ok: (schedule) {
        expect(schedule.scheduledAt, '2026-12-11T05:30:00.000Z');
        expect(schedule.locationName, 'Central Market');
        expect(schedule.purpose, 'Customer Support');
        expect(schedule.remarks, 'Review the new order.');
      },
      err: (message) => fail(message),
    );
  });

  test('scheduled visit start uses the atomic schedule transition', () async {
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
        if (request.url.path.endsWith('/rpc/start_scheduled_customer_visit') &&
            request.method == 'POST') {
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          expect(payload['p_schedule_id'], 'schedule-id');
          expect(payload['p_attendance_id'], 'attendance-id');
          expect(payload['p_check_in_lat'], 12.97);
          expect(payload['p_check_in_lng'], 77.59);
          expect(payload['p_from_place_name'], 'Current Location');
          expect(payload['p_site_photo_path'], 'visit-photo.jpg');
          return http.Response(
            jsonEncode([
              {
                ..._visitRow(),
                'purpose': 'Customer Support',
                'visit_type': 'Demo',
              },
            ]),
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
    final result = await ScheduledVisitsRepository(client: client).start(
      schedule: _scheduledVisit(),
      attendanceId: 'attendance-id',
      checkInLatitude: 12.97,
      checkInLongitude: 77.59,
      fromPlaceName: 'Current Location',
      fromPlaceAddress: '12.97, 77.59',
      fromPlaceLatitude: 12.97,
      fromPlaceLongitude: 77.59,
      sitePhotoPath: 'visit-photo.jpg',
    );

    result.when(
      ok: (visit) => expect(visit.purpose, 'Customer Support'),
      err: (message) => fail(message),
    );
  });

  test('active visit details update the existing open visit record', () async {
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
        if (request.url.path.endsWith('/customer_visits') &&
            request.method == 'PATCH') {
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          expect(payload['visit_type'], 'Demo');
          expect(payload['purpose'], 'Product Demo');
          expect(payload['remarks'], 'Reviewed the new product line.');
          expect(payload['lead_id'], 'lead-id');
          expect(payload['document_paths'], [
            'employee-id/visits/visit-id/documents/brief.pdf',
          ]);
          expect(
            request.url.queryParametersAll['check_out'],
            contains('is.null'),
          );
          return http.Response(
            jsonEncode({
              ..._visitRow(),
              'check_out': null,
              'visit_type': 'Demo',
              'purpose': 'Product Demo',
              'lead_id': 'lead-id',
              'document_paths': [
                'employee-id/visits/visit-id/documents/brief.pdf',
              ],
              'remarks': 'Reviewed the new product line.',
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
    final result = await VisitsRepository(client: client).updateActiveVisit(
      visitId: 'visit-id',
      visitType: 'Demo',
      purpose: 'Product Demo',
      remarks: 'Reviewed the new product line.',
      sitePhotoPath: null,
      leadId: 'lead-id',
      documentPaths: [
        'employee-id/visits/visit-id/documents/brief.pdf',
      ],
    );

    result.when(
      ok: (visit) {
        expect(visit.isOpen, isTrue);
        expect(visit.visitType, 'Demo');
        expect(visit.purpose, 'Product Demo');
        expect(visit.leadId, 'lead-id');
        expect(visit.documentPaths, [
          'employee-id/visits/visit-id/documents/brief.pdf',
        ]);
      },
      err: (message) => fail(message),
    );
  });

  test('visit history applies inclusive local date range as UTC bounds',
      () async {
    final fromDate = DateTime(2026, 12, 3);
    final toDate = DateTime(2026, 12, 5);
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
        if (request.url.path.endsWith('/customer_visits') &&
            request.method == 'GET') {
          final filters = request.url.queryParametersAll['check_in'] ?? [];
          expect(
            filters,
            contains('gte.${DateTime(2026, 12, 3).toUtc().toIso8601String()}'),
          );
          expect(
            filters,
            contains('lt.${DateTime(2026, 12, 6).toUtc().toIso8601String()}'),
          );
          expect(request.url.queryParameters['user_id'], 'eq.employee-id');
          return http.Response(
            jsonEncode([_visitRow()]),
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
    final result = await VisitsRepository(client: client).listMine(
      fromDate: fromDate,
      toDate: toDate,
    );

    result.when(
      ok: (visits) {
        expect(visits, hasLength(1));
        expect(visits.single.distributorName, 'Example Customer');
        expect(visits.single.fromPlaceName, 'Electronic City');
        expect(visits.single.toPlaceName, 'Bommanahalli');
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

Map<String, dynamic> _visitRow() => {
      'id': 'visit-id',
      'attendance_id': 'attendance-id',
      'distributor_id': 'customer-id',
      'distributor_name': 'Example Customer',
      'check_in': '2026-12-04T08:30:00.000Z',
      'check_out': '2026-12-04T09:00:00.000Z',
      'site_photo_path': null,
      'remarks': 'Follow-up completed',
      'feedback': 'good',
      'from_place_name': 'Electronic City',
      'from_place_address': 'Electronic City, Bengaluru',
      'from_place_latitude': 12.845,
      'from_place_longitude': 77.66,
      'to_place_name': 'Bommanahalli',
      'to_place_address': 'Bommanahalli, Bengaluru',
      'to_place_latitude': 12.95,
      'to_place_longitude': 77.61,
      'check_in_lat': 12.9716,
      'check_in_lng': 77.5946,
      'check_out_lat': 12.9716,
      'check_out_lng': 77.5946,
    };

ScheduledVisitItem _scheduledVisit() => const ScheduledVisitItem(
      id: 'schedule-id',
      distributorId: 'customer-id',
      distributorName: 'Example Customer',
      scheduledAt: '2026-12-11T05:30:00.000Z',
      locationName: 'Central Market',
      locationAddress: 'Central Market, Bengaluru',
      locationLatitude: 12.845,
      locationLongitude: 77.66,
      purpose: 'Customer Support',
      remarks: 'Review the new order.',
    );

Map<String, dynamic> _scheduledVisitRow() => {
      'id': 'schedule-id',
      'user_id': 'employee-id',
      'distributor_id': 'customer-id',
      'distributor_name': 'Example Customer',
      'scheduled_at': '2026-12-11T05:30:00.000Z',
      'location_name': 'Central Market',
      'location_address': 'Central Market, Bengaluru',
      'location_latitude': 12.845,
      'location_longitude': 77.66,
      'purpose': 'Customer Support',
      'remarks': 'Review the new order.',
      'status': 'scheduled',
      'started_visit_id': null,
      'created_at': '2026-12-10T12:00:00.000Z',
      'updated_at': '2026-12-10T12:00:00.000Z',
    };
