import 'package:employee/modules/clients_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ft_supabase/ft_supabase.dart';

void main() {
  test('client search matches real profile fields and city filter', () {
    final whitefield = _client(
      id: 'client-1',
      name: 'Metro Retail',
      mobile: '9876543210',
      city: 'Whitefield',
    );
    final marathahalli = _client(
      id: 'client-2',
      name: 'Nova Traders',
      mobile: '9123456780',
      city: 'Marathahalli',
      isActive: false,
    );
    final clients = [whitefield, marathahalli];

    expect(
      filterClients(clients, query: '987654', city: 'Whitefield'),
      [whitefield],
    );
    expect(filterClients(clients, query: 'nova'), [marathahalli]);
    expect(filterClients(clients), clients);
    expect(filterClients(clients, status: 'active'), [whitefield]);
    expect(filterClients(clients, status: 'inactive'), [marathahalli]);
  });
}

DistributorItem _client({
  required String id,
  required String name,
  required String mobile,
  required String city,
  bool isActive = true,
}) {
  return DistributorItem(
    id: id,
    code: id,
    name: name,
    mobile: mobile,
    address: '',
    city: city,
    isActive: isActive,
  );
}
