import 'dart:math' as math;

/// Asia/Kolkata wall-clock helpers + haversine (parity with FieldTrack portal).
class FtGeo {
  /// Same window as portal `withinWorkingHours`: 09:30–18:30.
  static bool withinWorkingHours([DateTime? now]) {
    final local = now ??
        DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final minutes = local.hour * 60 + local.minute;
    return minutes >= 9 * 60 + 30 && minutes <= 18 * 60 + 30;
  }

  static double distanceMeters(
    double fromLat,
    double fromLng,
    double toLat,
    double toLng,
  ) {
    double toRad(double v) => v * math.pi / 180;
    final dLat = toRad(toLat - fromLat);
    final dLng = toRad(toLng - fromLng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(toRad(fromLat)) *
            math.cos(toRad(toLat)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * 6371000 * math.asin(math.sqrt(a));
  }

  static bool isWithinRadius({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    double radiusMeters = 50,
  }) {
    if (![fromLat, fromLng, toLat, toLng, radiusMeters]
            .every((value) => value.isFinite) ||
        fromLat < -90 ||
        fromLat > 90 ||
        toLat < -90 ||
        toLat > 90 ||
        fromLng < -180 ||
        fromLng > 180 ||
        toLng < -180 ||
        toLng > 180 ||
        radiusMeters < 0) {
      return false;
    }
    return distanceMeters(fromLat, fromLng, toLat, toLng) <= radiusMeters;
  }
}
