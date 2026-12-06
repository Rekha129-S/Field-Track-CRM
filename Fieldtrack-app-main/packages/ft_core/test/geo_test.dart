import 'package:ft_core/ft_core.dart';
import 'package:test/test.dart';

void main() {
  test('withinWorkingHours 09:30–18:30 Asia/Kolkata offset clock', () {
    // Construct "Kolkata local" as naive DateTime used by FtGeo helper.
    final morning = DateTime(2026, 11, 27, 9, 29);
    final open = DateTime(2026, 11, 27, 9, 30);
    final mid = DateTime(2026, 11, 27, 12, 0);
    final close = DateTime(2026, 11, 27, 18, 30);
    final after = DateTime(2026, 11, 27, 18, 31);
    expect(FtGeo.withinWorkingHours(morning), isFalse);
    expect(FtGeo.withinWorkingHours(open), isTrue);
    expect(FtGeo.withinWorkingHours(mid), isTrue);
    expect(FtGeo.withinWorkingHours(close), isTrue);
    expect(FtGeo.withinWorkingHours(after), isFalse);
  });

  test('distanceMeters near zero for same point', () {
    expect(FtGeo.distanceMeters(12.97, 77.59, 12.97, 77.59), closeTo(0, 0.01));
  });

  test('distanceMeters ~111m for ~0.001 deg lat', () {
    final d = FtGeo.distanceMeters(12.0, 77.0, 12.001, 77.0);
    expect(d, greaterThan(100));
    expect(d, lessThan(120));
  });

  test('geofence accepts a location inside 50m and rejects one outside', () {
    expect(
      FtGeo.isWithinRadius(
        fromLat: 0,
        fromLng: 0,
        toLat: 0,
        toLng: 0.0004,
        radiusMeters: FtConstants.geofenceRadiusMeters,
      ),
      isTrue,
    );
    expect(
      FtGeo.isWithinRadius(
        fromLat: 0,
        fromLng: 0,
        toLat: 0,
        toLng: 0.0006,
        radiusMeters: FtConstants.geofenceRadiusMeters,
      ),
      isFalse,
    );
  });

  test('geofence rejects invalid coordinates', () {
    expect(
      FtGeo.isWithinRadius(
        fromLat: 91,
        fromLng: 0,
        toLat: 0,
        toLng: 0,
      ),
      isFalse,
    );
  });
}
