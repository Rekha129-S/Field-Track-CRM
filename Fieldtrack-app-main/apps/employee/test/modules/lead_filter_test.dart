import 'package:employee/modules/leads_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/ft_supabase.dart';

void main() {
  test('lead status tabs and search filter the real lead list', () {
    final newLead = _lead(
      id: 'lead-1',
      companyName: 'Acme Retail',
      contactName: 'Asha Rao',
      status: 'new',
    );
    final wonLead = _lead(
      id: 'lead-2',
      companyName: 'Northwind',
      contactName: 'Ravi Shah',
      status: 'won',
    );
    final leads = [newLead, wonLead];

    expect(
      filterLeads(leads, query: 'ACME', status: 'new'),
      [newLead],
    );
    expect(
      filterLeads(leads, query: '', status: 'won'),
      [wonLead],
    );
    expect(
      filterLeads(leads, query: '', status: 'all'),
      leads,
    );
  });
}

LeadItem _lead({
  required String id,
  required String companyName,
  required String contactName,
  required String status,
}) {
  return LeadItem(
    id: id,
    companyName: companyName,
    contactName: contactName,
    status: status,
    source: '',
    notes: '',
    createdBy: 'employee',
    createdAt: '',
    updatedAt: '',
  );
}
