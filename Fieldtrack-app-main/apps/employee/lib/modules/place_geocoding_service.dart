import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class PlaceSuggestion {
  const PlaceSuggestion({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String address;
  final double latitude;
  final double longitude;
}

class PlaceGeocodingService {
  PlaceGeocodingService({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  DateTime? _lastRequestAt;
  Future<void> _requestQueue = Future<void>.value();

  Future<List<PlaceSuggestion>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];
    await _waitForRequestSlot();
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': trimmed,
      'format': 'jsonv2',
      'addressdetails': '1',
      'limit': '8',
      'accept-language': 'en',
    });
    final response = await _client
        .get(uri, headers: _requestHeaders)
        .timeout(const Duration(seconds: 10));
    return _parseSearchResponse(response);
  }

  Future<PlaceSuggestion?> reverse(double latitude, double longitude) async {
    await _waitForRequestSlot();
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': latitude.toStringAsFixed(7),
      'lon': longitude.toStringAsFixed(7),
      'format': 'jsonv2',
      'addressdetails': '1',
      'accept-language': 'en',
    });
    final response = await _client
        .get(uri, headers: _requestHeaders)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw StateError('Place lookup failed (HTTP ${response.statusCode}).');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException('Place lookup returned invalid data.');
    }
    return _parsePlace(Map<String, dynamic>.from(decoded));
  }

  static const _requestHeaders = {
    'Accept': 'application/json',
    'User-Agent': 'FieldTrack Employee App/0.1.0 (app.fieldtrack.employee)',
  };

  List<PlaceSuggestion> _parseSearchResponse(http.Response response) {
    if (response.statusCode != 200) {
      throw StateError('Place search failed (HTTP ${response.statusCode}).');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const FormatException('Place search returned invalid data.');
    }
    return decoded
        .whereType<Map>()
        .map((result) => _parsePlace(Map<String, dynamic>.from(result)))
        .whereType<PlaceSuggestion>()
        .toList();
  }

  PlaceSuggestion? _parsePlace(Map<String, dynamic> result) {
    final latitude = _coordinate(result['lat']);
    final longitude = _coordinate(result['lon']);
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return null;
    }

    final addressData = result['address'];
    final address = addressData is Map
        ? Map<String, dynamic>.from(addressData)
        : <String, dynamic>{};
    String value(Map<String, dynamic> data, String key) =>
        (data[key] as String?)?.trim() ?? '';
    final displayAddress = value(result, 'display_name');
    final name = value(result, 'name').isNotEmpty
        ? value(result, 'name')
        : [
            value(address, 'attraction'),
            value(address, 'amenity'),
            value(address, 'shop'),
            value(address, 'tourism'),
            value(address, 'building'),
            value(address, 'road'),
            value(address, 'neighbourhood'),
            value(address, 'suburb'),
            value(address, 'village'),
            value(address, 'town'),
            value(address, 'city'),
            value(address, 'county'),
            value(address, 'state'),
            value(address, 'country'),
          ].firstWhere((part) => part.isNotEmpty, orElse: () => '');
    if (name.isEmpty && displayAddress.isEmpty) return null;
    return PlaceSuggestion(
      name: name.isEmpty ? displayAddress : name,
      address: displayAddress.isEmpty ? name : displayAddress,
      latitude: latitude,
      longitude: longitude,
    );
  }

  double? _coordinate(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  Future<void> _waitForRequestSlot() async {
    final previous = _requestQueue;
    final completer = Completer<void>();
    _requestQueue = completer.future;
    await previous;
    final lastRequestAt = _lastRequestAt;
    if (lastRequestAt != null) {
      final remaining =
          const Duration(seconds: 1) - DateTime.now().difference(lastRequestAt);
      if (remaining > Duration.zero) await Future<void>.delayed(remaining);
    }
    _lastRequestAt = DateTime.now();
    completer.complete();
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
