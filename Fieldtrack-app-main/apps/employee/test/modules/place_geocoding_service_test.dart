import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:employee/modules/place_geocoding_service.dart';

void main() {
  test('search returns worldwide Nominatim results and coordinates', () async {
    final service = PlaceGeocodingService(
      client: MockClient((request) async {
        expect(request.url.host, 'nominatim.openstreetmap.org');
        expect(request.url.path, '/search');
        expect(request.url.queryParameters['q'], 'Eiffel Tower');
        expect(request.url.queryParameters['format'], 'jsonv2');
        expect(request.url.queryParameters['addressdetails'], '1');
        expect(request.url.queryParameters['limit'], '8');
        expect(request.url.queryParameters.containsKey('lat'), isFalse);
        expect(request.url.queryParameters.containsKey('lon'), isFalse);
        expect(request.url.queryParameters.containsKey('viewbox'), isFalse);
        expect(request.headers['user-agent'], contains('FieldTrack'));
        return http.Response(
          jsonEncode([
            {
              'lat': '48.8582599',
              'lon': '2.2945006',
              'name': 'Eiffel Tower',
              'display_name':
                  'Eiffel Tower, Avenue Gustave Eiffel, Paris, France',
              'address': {
                'tourism': 'Eiffel Tower',
                'road': 'Avenue Gustave Eiffel',
                'city': 'Paris',
                'country': 'France',
              },
            },
          ]),
          200,
        );
      }),
    );

    final places = await service.search('Eiffel Tower');

    expect(places, hasLength(1));
    expect(places.single.name, 'Eiffel Tower');
    expect(
      places.single.address,
      'Eiffel Tower, Avenue Gustave Eiffel, Paris, France',
    );
    expect(places.single.latitude, 48.8582599);
    expect(places.single.longitude, 2.2945006);
    service.close();
  });

  test('reverse lookup uses the selected map coordinates', () async {
    final service = PlaceGeocodingService(
      client: MockClient((request) async {
        expect(request.url.host, 'nominatim.openstreetmap.org');
        expect(request.url.path, '/reverse');
        expect(request.url.queryParameters['lat'], '12.8450000');
        expect(request.url.queryParameters['lon'], '77.6600000');
        return http.Response(
          jsonEncode({
            'lat': '12.845',
            'lon': '77.66',
            'name': 'Map selection',
            'display_name': 'Main Road, Bengaluru, India',
            'address': {
              'road': 'Main Road',
              'city': 'Bengaluru',
              'country': 'India',
            },
          }),
          200,
        );
      }),
    );

    final place = await service.reverse(12.845, 77.66);

    expect(place?.name, 'Map selection');
    expect(place?.address, 'Main Road, Bengaluru, India');
    service.close();
  });

  test('search reports an unsuccessful geocoder response', () async {
    final service = PlaceGeocodingService(
      client: MockClient((_) async => http.Response('unavailable', 503)),
    );

    await expectLater(
      service.search('Bengaluru'),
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

  test('search accepts short global place names', () async {
    var requests = 0;
    final service = PlaceGeocodingService(
      client: MockClient((request) async {
        requests++;
        expect(request.url.queryParameters['q'], 'LA');
        return http.Response('[]', 200);
      }),
    );

    expect(await service.search('LA'), isEmpty);
    expect(requests, 1);
    service.close();
  });
}
