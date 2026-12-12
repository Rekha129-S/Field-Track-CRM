import 'package:employee/modules/lists_pages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/ft_supabase.dart';

void main() {
  test('visit status filters include all, completed, and upcoming records', () {
    final now = DateTime.now();
    final completed = _visit(
      id: 'completed',
      checkIn: now.subtract(const Duration(days: 1)),
      checkOut: now.subtract(const Duration(hours: 23)),
    );
    final inProgress = _visit(
      id: 'in-progress',
      checkIn: now.subtract(const Duration(hours: 1)),
    );
    final upcoming = _visit(
      id: 'upcoming',
      checkIn: now.add(const Duration(days: 1)),
    );
    final visits = [completed, inProgress, upcoming];

    expect(filterVisitsByStatus(visits, status: 'all'), visits);
    expect(filterVisitsByStatus(visits, status: 'completed'), [completed]);
    expect(filterVisitsByStatus(visits, status: 'upcoming'), [upcoming]);
  });
}

VisitItem _visit({
  required String id,
  required DateTime checkIn,
  DateTime? checkOut,
}) {
  return VisitItem(
    id: id,
    distributorId: 'customer-$id',
    distributorName: 'Customer $id',
    checkIn: checkIn.toIso8601String(),
    checkOut: checkOut?.toIso8601String(),
  );
}
