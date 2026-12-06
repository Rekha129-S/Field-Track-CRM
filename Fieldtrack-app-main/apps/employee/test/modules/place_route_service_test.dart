import 'dart:convert';

import 'package:employee/modules/place_route_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('requests a road route and returns route geometry and distance',
      () async {
    final service = PlaceRouteService(
      client: MockClient((request) async {
        expect(request.url.host, 'router.project-osrm.org');
        expect(
          request.url.path,
          '/route/v1/driving/77.66,12.845;77.61,12.95',
        );
        expect(request.url.queryParameters['geometries'], 'geojson');
        return http.Response(
          jsonEncode({
            'code': 'Ok',
            'routes': [
              {
                'distance': 12500.5,
                'geometry': {
                  'coordinates': [
                    [77.66, 12.845],
                    [77.64, 12.89],
                    [77.61, 12.95],
                  ],
                },
              },
            ],
          }),
          200,
        );
      }),
    );

    final route = await service.route(
      from: const LatLng(12.845, 77.66),
      to: const LatLng(12.95, 77.61),
    );

    expect(route.distanceMeters, 12500.5);
    expect(route.points, const [
      LatLng(12.845, 77.66),
      LatLng(12.89, 77.64),
      LatLng(12.95, 77.61),
    ]);
    service.close();
  });

  test('reports unavailable routing instead of drawing a fake route', () async {
    final service = PlaceRouteService(
      client: MockClient((_) async => http.Response('unavailable', 503)),
    );

    await expectLater(
      service.route(
        from: const LatLng(12.845, 77.66),
        to: const LatLng(12.95, 77.61),
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('HTTP 503'),
        ),
      ),
    );
    service.close();
  });
}
