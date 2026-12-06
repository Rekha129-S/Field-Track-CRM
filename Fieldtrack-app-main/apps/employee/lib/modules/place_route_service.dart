import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class PlaceRoute {
  const PlaceRoute({
    required this.distanceMeters,
    required this.points,
  });

  final double distanceMeters;
  final List<LatLng> points;
}

class PlaceRouteService {
  PlaceRouteService({
    http.Client? client,
    String? baseUrl,
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _baseUri = Uri.parse(
          baseUrl ??
              const String.fromEnvironment(
                'FIELDTRACK_ROUTING_URL',
                defaultValue: 'https://router.project-osrm.org',
              ),
        );

  final http.Client _client;
  final bool _ownsClient;
  final Uri _baseUri;

  Future<PlaceRoute> route({
    required LatLng from,
    required LatLng to,
  }) async {
    final basePath = _baseUri.path.replaceFirst(RegExp(r'/$'), '');
    final uri = _baseUri.replace(
      path:
          '$basePath/route/v1/driving/${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
      queryParameters: const {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'false',
      },
    );
    final response = await _client.get(uri, headers: const {
      'Accept': 'application/json'
    }).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('Road route failed (HTTP ${response.statusCode}).');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['code'] != 'Ok') {
      throw const FormatException('Road routing returned no valid route.');
    }
    final routes = decoded['routes'];
    if (routes is! List || routes.isEmpty || routes.first is! Map) {
      throw const FormatException('Road routing returned no route geometry.');
    }
    final route = Map<String, dynamic>.from(routes.first as Map);
    final distanceMeters = (route['distance'] as num?)?.toDouble();
    final geometry = route['geometry'];
    final coordinates = geometry is Map ? geometry['coordinates'] : null;
    if (distanceMeters == null ||
        !distanceMeters.isFinite ||
        distanceMeters < 0 ||
        coordinates is! List) {
      throw const FormatException('Road routing returned invalid route data.');
    }

    final points = <LatLng>[];
    for (final coordinate in coordinates) {
      if (coordinate is! List || coordinate.length < 2) continue;
      final longitude = (coordinate[0] as num?)?.toDouble();
      final latitude = (coordinate[1] as num?)?.toDouble();
      if (latitude == null ||
          longitude == null ||
          !latitude.isFinite ||
          !longitude.isFinite ||
          latitude < -90 ||
          latitude > 90 ||
          longitude < -180 ||
          longitude > 180) {
        continue;
      }
      points.add(LatLng(latitude, longitude));
    }
    if (points.length < 2) {
      throw const FormatException('Road routing returned invalid geometry.');
    }
    return PlaceRoute(distanceMeters: distanceMeters, points: points);
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
