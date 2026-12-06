import 'package:employee/modules/leads_page.dart';
import 'package:employee/modules/quotation_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/ft_supabase.dart';

void main() {
  const leads = [
    LeadItem(
      id: 'contacted',
      companyName: 'Northwind Retail',
      contactName: 'Asha',
      status: 'contacted',
      source: 'Referral',
      notes: '',
      createdBy: 'employee',
      createdAt: '',
      updatedAt: '',
    ),
    LeadItem(
      id: 'qualified',
      companyName: 'Southside Market',
      contactName: 'Ravi',
      status: 'qualified',
      source: 'Website',
      notes: '',
      createdBy: 'employee',
      createdAt: '',
      updatedAt: '',
    ),
    LeadItem(
      id: 'won',
      companyName: 'Metro Stores',
      contactName: 'Nina',
      status: 'won',
      source: 'Referral',
      notes: '',
      createdBy: 'employee',
      createdAt: '',
      updatedAt: '',
    ),
  ];

  test('lead status cards include the mapped existing statuses', () {
    expect(
      filterLeads(leads, query: '', status: 'in_progress')
          .map((lead) => lead.id),
      ['contacted', 'qualified'],
    );
    expect(
      filterLeads(leads, query: '', status: 'converted').map((lead) => lead.id),
      ['won'],
    );
  });

  test('quotation filters normalize status and customer search', () {
    const quotations = [
      QuotationItem(
        id: 'sent-one',
        customerName: 'Northwind Retail',
        title: 'Seasonal stock',
        lines: [
          QuotationLine(
            description: 'Display units',
            quantity: 2,
            unitPrice: 10,
          ),
        ],
        total: 20,
        status: 'sent',
        createdAt: '2026-12-01T10:00:00Z',
      ),
      QuotationItem(
        id: 'draft-one',
        customerName: 'Southside Market',
        title: 'Starter order',
        lines: [],
        total: 0,
        status: 'draft',
        createdAt: '2026-12-02T10:00:00Z',
      ),
    ];

    expect(
      filterQuotations(
        quotations,
        query: '  NORTHWIND ',
        status: 'SENT',
      ).map((quotation) => quotation.id),
      ['sent-one'],
    );
    expect(
      filterQuotations(quotations, status: 'all'),
      hasLength(2),
    );
  });
}
