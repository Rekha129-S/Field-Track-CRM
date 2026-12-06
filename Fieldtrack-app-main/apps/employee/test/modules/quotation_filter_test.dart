import 'package:employee/modules/quotation_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/ft_supabase.dart';

void main() {
  test('quotation pipeline filters by customer/title and real status', () {
    final sent = _quotation(
      id: 'quote-1',
      customerName: 'Metro Retail',
      title: 'Store launch',
      status: 'sent',
    );
    final accepted = _quotation(
      id: 'quote-2',
      customerName: 'Nova Traders',
      title: 'Supply renewal',
      status: 'accepted',
    );
    final quotations = [sent, accepted];

    expect(
      filterQuotations(quotations, query: 'METRO', status: 'sent'),
      [sent],
    );
    expect(filterQuotations(quotations, query: 'renewal'), [accepted]);
    expect(
      filterQuotations(quotations, status: 'rejected'),
      isEmpty,
    );
  });
}

QuotationItem _quotation({
  required String id,
  required String customerName,
  required String title,
  required String status,
}) {
  return QuotationItem(
    id: id,
    customerName: customerName,
    title: title,
    lines: const [],
    total: 0,
    status: status,
    createdAt: '',
  );
}
