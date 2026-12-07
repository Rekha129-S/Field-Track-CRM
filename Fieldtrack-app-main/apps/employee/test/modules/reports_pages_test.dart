import 'package:employee/modules/reports_pages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/ft_supabase.dart';

void main() {
  test('lead report metrics group the real lead statuses', () {
    final leads = [
      _lead('new'),
      _lead('contacted'),
      _lead('qualified'),
      _lead('won'),
      _lead('converted'),
      _lead('lost'),
    ];

    expect(leadReportStatusCounts(leads), {
      'new': 1,
      'in_progress': 2,
      'converted': 2,
      'lost': 1,
    });
  });
}

LeadItem _lead(String status) => LeadItem(
      id: status,
      companyName: 'Example',
      contactName: 'Contact',
      status: status,
      source: 'Referral',
      notes: '',
      createdBy: 'employee',
      createdAt: '2026-12-01T10:00:00Z',
      updatedAt: '2026-12-01T10:00:00Z',
    );
