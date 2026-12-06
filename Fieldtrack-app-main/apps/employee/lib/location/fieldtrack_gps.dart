import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

Future<Position> getFieldTrackPosition() async {
  const settings = LocationSettings(accuracy: LocationAccuracy.high);

  if (kIsWeb) {
    try {
      return await Geolocator.getCurrentPosition(locationSettings: settings);
    } on PermissionDeniedException {
      throw StateError(
        'The browser still denies location for this FieldTrack address. '
        'Set Location to Allow in the address bar, fully reload, and retry.',
      );
    }
  }

  if (!await Geolocator.isLocationServiceEnabled()) {
    throw StateError('Enable GPS/location services, then retry.');
  }

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    throw StateError(
      'Location is blocked for FieldTrack. Allow it in app settings, then retry.',
    );
  }
  if (permission == LocationPermission.denied) {
    throw StateError('Location permission was denied. Allow it, then retry.');
  }

  return Geolocator.getCurrentPosition(locationSettings: settings);
}
