import 'package:ft_core/ft_core.dart';
import 'package:test/test.dart';

void main() {
  DailyAttendance attendance({
    String status = 'present',
    String? checkIn = '2026-12-01T09:00:00Z',
    String? checkOut,
  }) {
    return DailyAttendance(
      id: 'attendance-1',
      userId: 'employee-1',
      workDate: '2026-12-01',
      status: status,
      checkIn: checkIn,
      checkOut: checkOut,
    );
  }

  test('active Present attendance requires an open check-in', () {
    expect(attendance().isActivePresent, isTrue);
    expect(attendance(status: 'leave').isActivePresent, isFalse);
    expect(attendance(checkIn: null).isActivePresent, isFalse);
    expect(
        attendance(checkOut: '2026-12-01T17:00:00Z').isActivePresent, isFalse);
  });
}
