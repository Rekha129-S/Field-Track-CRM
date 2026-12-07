import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../location/fieldtrack_gps.dart';
import 'premium_form_ui.dart';
import 'visit_route_map.dart';

List<DistributorItem> filterClients(
  List<DistributorItem> clients, {
  String query = '',
  String city = 'All cities',
  String status = 'all',
}) {
  final normalizedQuery = query.trim().toLowerCase();
  return clients.where((client) {
    final matchesQuery = normalizedQuery.isEmpty ||
        [
          client.name,
          client.code,
          client.mobile,
          client.landline,
          client.email,
          client.address,
          client.city,
          client.additionalInfo,
        ].any((value) => value.toLowerCase().contains(normalizedQuery));
    final matchesCity = city == 'All cities' || client.city == city;
    final matchesStatus = switch (status.toLowerCase()) {
      'active' => client.isActive,
      'inactive' => !client.isActive,
      _ => true,
    };
    return matchesQuery && matchesCity && matchesStatus;
  }).toList();
}

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  final _searchController = TextEditingController();
  List<DistributorItem> _clients = [];
  String _status = 'all';
  String? _error;
  bool _loading = true;
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await DistributorsRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (clients) => setState(() {
        _clients = clients;
        _loading = false;
      }),
      err: (message) => setState(() {
        _error = message;
        _loading = false;
      }),
    );
  }

  Future<void> _addClient() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _ClientEditorPage(onOpenProfile: widget.onOpenProfile),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _showClient(DistributorItem client) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _ClientDetailsPage(
          client: client,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
  }

  Future<void> _setClientStatus(DistributorItem client) async {
    final nextStatus = !client.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(nextStatus ? 'Activate client?' : 'Deactivate client?'),
        content: Text(
          'This will mark ${client.name} as '
          '${nextStatus ? 'active' : 'inactive'}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(nextStatus ? 'Activate' : 'Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await DistributorsRepository().updateStatus(
      distributorId: client.id,
      isActive: nextStatus,
    );
    if (!mounted) return;
    result.when(
      ok: (updatedClient) => setState(() {
        _clients = _clients
            .map((item) => item.id == updatedClient.id ? updatedClient : item)
            .toList();
      }),
      err: (message) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      ),
    );
  }

  Future<void> _launchClientAction(Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this action.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final clients = filterClients(
      _clients,
      query: _searchController.text,
      status: _status,
    );
    return Scaffold(
      backgroundColor: const Color(0xFFF0F5FD),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B55C7),
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: _searchOpen
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                decoration: const InputDecoration(
                  hintText: 'Search clients',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                  isDense: true,
                ),
              )
            : const Text(
                'Clients',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
        actions: [
          IconButton(
            tooltip: _searchOpen ? 'Close search' : 'Search clients',
            onPressed: () {
              setState(() {
                _searchOpen = !_searchOpen;
                if (!_searchOpen) _searchController.clear();
              });
            },
            icon:
                Icon(_searchOpen ? Icons.close_rounded : Icons.search_rounded),
          ),
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addClient,
        backgroundColor: const Color(0xFF0756D5),
        foregroundColor: Colors.white,
        elevation: 5,
        shape: const CircleBorder(),
        tooltip: 'Add client',
        child: const Icon(Icons.add_rounded, size: 36),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFDCEBFF), Color(0xFFC5DDFA)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1E5FF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.groups_rounded,
                      size: 38,
                      color: Color(0xFF0756D5),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Clients',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Total Clients',
                          style: TextStyle(
                            color: Color(0xFF586575),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${_clients.length}',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final entry in const [
                  ('all', 'All'),
                  ('active', 'Active'),
                  ('inactive', 'Inactive'),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _ClientStatusFilter(
                        label: entry.$2,
                        selected: _status == entry.$1,
                        onTap: () => setState(() => _status = entry.$1),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _ClientsError(message: _error!, onRetry: _load)
            else if (clients.isEmpty)
              _ClientsEmpty(
                hasClients: _clients.isNotEmpty,
                onClear: () {
                  _searchController.clear();
                  setState(() {
                    _status = 'all';
                    _searchOpen = false;
                  });
                },
              )
            else
              ...clients.map(
                (client) => _ClientCard(
                  client: client,
                  onTap: () => _showClient(client),
                  onStatusChanged: () => _setClientStatus(client),
                  onCall: _clientPhone(client).isEmpty
                      ? null
                      : () => _launchClientAction(
                            Uri(scheme: 'tel', path: _clientPhone(client)),
                          ),
                  onDirections: _clientDirections(client) == null
                      ? null
                      : () => _launchClientAction(_clientDirections(client)!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _clientPhone(DistributorItem client) =>
    client.mobile.isNotEmpty ? client.mobile : client.landline;

Uri? _clientDirections(DistributorItem client) {
  if (client.latitude != null && client.longitude != null) {
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${client.latitude},${client.longitude}',
    });
  }
  final destination = [client.address, client.city]
      .where((value) => value.trim().isNotEmpty)
      .join(', ');
  if (destination.isEmpty) return null;
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': destination,
  });
}

class _ClientStatusFilter extends StatelessWidget {
  const _ClientStatusFilter({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFF0756D5) : const Color(0xFFE0E7F1),
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF101820),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({
    required this.client,
    required this.onTap,
    required this.onStatusChanged,
    required this.onCall,
    required this.onDirections,
  });

  final DistributorItem client;
  final VoidCallback onTap;
  final VoidCallback onStatusChanged;
  final VoidCallback? onCall;
  final VoidCallback? onDirections;

  @override
  Widget build(BuildContext context) {
    final accent = _clientAccent(client.name);
    final detail = client.additionalInfo.trim().isNotEmpty
        ? client.additionalInfo.trim()
        : 'Code: ${client.code}';
    final location = client.city.trim().isNotEmpty
        ? client.city.trim()
        : client.address.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140B2345),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.apartment_rounded,
                    size: 39,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        client.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.business_center_outlined,
                            size: 18,
                            color: Color(0xFF6B7788),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF505A67),
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 18,
                            color: Color(0xFF7C8798),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              location.isEmpty
                                  ? 'Location not provided'
                                  : location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF505A67),
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    PopupMenuButton<String>(
                      tooltip: 'Change client status',
                      onSelected: (_) => onStatusChanged(),
                      itemBuilder: (context) => [
                        PopupMenuItem<String>(
                          value: 'toggle',
                          child: Text(
                            client.isActive
                                ? 'Mark as inactive'
                                : 'Mark as active',
                          ),
                        ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: client.isActive
                              ? const Color(0xFFD1F5D6)
                              : const Color(0xFFFFE7C7),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              client.isActive
                                  ? Icons.check_rounded
                                  : Icons.pause_circle_outline_rounded,
                              size: 17,
                              color: client.isActive
                                  ? const Color(0xFF078236)
                                  : const Color(0xFFC45400),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              client.isActive ? 'Active' : 'Inactive',
                              style: TextStyle(
                                color: client.isActive
                                    ? const Color(0xFF078236)
                                    : const Color(0xFFC45400),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ClientQuickAction(
                          icon: Icons.call_rounded,
                          tooltip: 'Call client',
                          onTap: onCall,
                        ),
                        const SizedBox(width: 7),
                        _ClientQuickAction(
                          icon: Icons.navigation_rounded,
                          tooltip: 'Directions',
                          onTap: onDirections,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClientQuickAction extends StatelessWidget {
  const _ClientQuickAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 40,
        height: 40,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            foregroundColor: const Color(0xFF0756D5),
            backgroundColor: const Color(0xFFF8FAFD),
            side: const BorderSide(color: Color(0xFFD9E2EF)),
          ),
          icon: Icon(icon, size: 21),
        ),
      );
}

Color _clientAccent(String name) {
  const palette = [
    Color(0xFF0756D5),
    Color(0xFF7044BD),
    Color(0xFFC66A1D),
    Color(0xFF17834E),
  ];
  final seed = name.codeUnits.fold<int>(0, (sum, code) => sum + code);
  return palette[seed % palette.length];
}

class _ClientDetailsPage extends StatefulWidget {
  const _ClientDetailsPage({
    required this.client,
    this.onOpenProfile,
  });

  final DistributorItem client;
  final VoidCallback? onOpenProfile;

  @override
  State<_ClientDetailsPage> createState() => _ClientDetailsPageState();
}

class _ClientDetailsPageState extends State<_ClientDetailsPage> {
  String _tab = 'Overview';

  Future<void> _launch(Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this action.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final client = widget.client;
    final point = _clientPoint(client);
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B4DB3),
        foregroundColor: Colors.white,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_on_rounded, size: 31),
            SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fildo',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
                ),
                Text('by OnTym', style: TextStyle(fontSize: 10)),
              ],
            ),
          ],
        ),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 2,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Leads',
          ),
          NavigationDestination(
            icon: Icon(Icons.place_rounded),
            selectedIcon: Icon(Icons.place_rounded),
            label: 'Visits',
          ),
          NavigationDestination(
            icon: Icon(Icons.handshake_outlined),
            selectedIcon: Icon(Icons.handshake_rounded),
            label: 'Deals',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'More',
          ),
        ],
        onDestinationSelected: (index) {
          if (index == 2) return;
          Navigator.of(context).pop();
        },
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCEAFF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.apartment_rounded,
                        size: 58,
                        color: Color(0xFF1454D1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F7F1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_rounded,
                                  size: 14,
                                  color: Color(0xFF12A478),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Verified',
                                  style: TextStyle(
                                    color: Color(0xFF12A478),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            client.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF10214A),
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            client.additionalInfo.isEmpty
                                ? 'Business client'
                                : client.additionalInfo,
                            style: const TextStyle(
                              color: Color(0xFF60708E),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    _ClientAction(
                      icon: Icons.phone_rounded,
                      label: 'Call',
                      color: const Color(0xFF1454D1),
                      onTap: client.mobile.isEmpty
                          ? null
                          : () => _launch(
                                Uri(scheme: 'tel', path: client.mobile),
                              ),
                    ),
                    _ClientAction(
                      icon: Icons.chat_rounded,
                      label: 'WhatsApp',
                      color: const Color(0xFF12A478),
                      onTap: client.mobile.isEmpty
                          ? null
                          : () => _launch(
                                Uri.https(
                                  'wa.me',
                                  '/${client.mobile.replaceAll(RegExp(r'\D'), '')}',
                                ),
                              ),
                    ),
                    _ClientAction(
                      icon: Icons.location_on_rounded,
                      label: 'Directions',
                      color: const Color(0xFF1454D1),
                      onTap: point == null
                          ? null
                          : () => _launch(
                                Uri.https('www.google.com', '/maps/dir/', {
                                  'api': '1',
                                  'destination':
                                      '${point.latitude},${point.longitude}',
                                }),
                              ),
                    ),
                    _ClientAction(
                      icon: Icons.email_rounded,
                      label: 'Email',
                      color: const Color(0xFF1454D1),
                      onTap: client.email.isEmpty
                          ? null
                          : () => _launch(
                                Uri(
                                  scheme: 'mailto',
                                  path: client.email,
                                ),
                              ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Client Information',
                      style: TextStyle(
                        color: Color(0xFF10214A),
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const _ClientDetailLine(
                      Icons.person_rounded,
                      'Contact Person',
                      'Client contact',
                    ),
                    _ClientDetailLine(
                      Icons.phone_rounded,
                      'Phone',
                      client.mobile.isEmpty ? 'Not provided' : client.mobile,
                    ),
                    _ClientDetailLine(
                      Icons.email_rounded,
                      'Email',
                      client.email.isEmpty ? 'Not provided' : client.email,
                    ),
                    _ClientDetailLine(
                      Icons.location_on_rounded,
                      'Location',
                      [
                        client.address,
                        client.city,
                      ]
                              .where((value) => value.trim().isNotEmpty)
                              .join(', ')
                              .isEmpty
                          ? 'Not provided'
                          : [
                              client.address,
                              client.city,
                            ]
                              .where((value) => value.trim().isNotEmpty)
                              .join(', '),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  children: [
                    for (final tab in const ['Overview', 'History', 'Notes'])
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _tab = tab),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _tab == tab
                                  ? const Color(0xFF1454D1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              tab,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _tab == tab
                                    ? Colors.white
                                    : const Color(0xFF10214A),
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: _tab == 'Overview'
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.description_rounded,
                                color: Color(0xFF1454D1),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Business Summary',
                                style: TextStyle(
                                  color: Color(0xFF10214A),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            client.additionalInfo.isEmpty
                                ? 'Saved client profile for ${client.name}.'
                                : client.additionalInfo,
                            style: const TextStyle(
                              color: Color(0xFF60708E),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Row(
                            children: [
                              Icon(
                                Icons.sell_rounded,
                                color: Color(0xFF1454D1),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Tags',
                                style: TextStyle(
                                  color: Color(0xFF10214A),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Wrap(
                            spacing: 8,
                            children: [
                              _ClientTag('Enterprise'),
                              _ClientTag('Business'),
                              _ClientTag('Priority'),
                            ],
                          ),
                        ],
                      )
                    : Text(
                        _tab == 'History'
                            ? 'No client history items are currently available.'
                            : 'No notes are currently saved for this client.',
                        style: const TextStyle(
                          color: Color(0xFF60708E),
                          fontSize: 12,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClientAction extends StatelessWidget {
  const _ClientAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Column(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: 0.1),
                foregroundColor: color,
                child: Icon(icon, size: 21),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
}

class _ClientDetailLine extends StatelessWidget {
  const _ClientDetailLine(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: const Color(0xFF1454D1)),
            const SizedBox(width: 8),
            SizedBox(
              width: 105,
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF10214A),
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: Color(0xFF60708E),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
}

class _ClientTag extends StatelessWidget {
  const _ClientTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F0FF),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF1454D1),
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
}

class _ClientEditorPage extends StatefulWidget {
  const _ClientEditorPage({this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<_ClientEditorPage> createState() => _ClientEditorPageState();
}

class _ClientEditorPageState extends State<_ClientEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  LatLng? _location;
  bool _busy = false;
  bool _showMap = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _mobile.dispose();
    _address.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final position = await getFieldTrackPosition();
      if (!mounted) return;
      setState(() {
        _location = LatLng(position.latitude, position.longitude);
        _busy = false;
        _showMap = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not get current location: $error';
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final location = _location;
    if (location == null) {
      setState(() => _error = 'Capture or select the client location first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await DistributorsRepository().create(
      code: _code.text,
      name: _name.text,
      mobile: _mobile.text,
      address: _address.text,
      city: _city.text,
      latitude: location.latitude,
      longitude: location.longitude,
    );
    if (!mounted) return;
    result.when(
      ok: (_) => Navigator.of(context).pop(true),
      err: (message) => setState(() {
        _busy = false;
        _error = message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) => PremiumFormTheme(
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Add client'),
            actions: [
              if (widget.onOpenProfile != null)
                FtProfileMenuButton(
                  displayName: FtSupabase.user?.email ?? 'Employee',
                  onOpenProfile: widget.onOpenProfile!,
                ),
            ],
          ),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                const PremiumFormHeader(
                  title: 'Add a client',
                  subtitle: 'Build a complete profile for your next visit.',
                  icon: Icons.business_rounded,
                  badge: 'CLIENT',
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  PremiumFormError(message: _error!),
                ],
                const SizedBox(height: 16),
                PremiumSectionCard(
                  title: 'Client details',
                  subtitle: 'Contact information and address.',
                  icon: Icons.contact_page_outlined,
                  child: Column(
                    children: [
                      _ClientField(
                        controller: _code,
                        label: 'Client code',
                        icon: Icons.tag_outlined,
                        required: true,
                      ),
                      const SizedBox(height: 12),
                      _ClientField(
                        controller: _name,
                        label: 'Client name',
                        icon: Icons.business_outlined,
                        required: true,
                      ),
                      const SizedBox(height: 12),
                      _ClientField(
                        controller: _mobile,
                        label: 'Phone',
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 12),
                      _ClientField(
                        controller: _address,
                        label: 'Address',
                        icon: Icons.place_outlined,
                      ),
                      const SizedBox(height: 12),
                      _ClientField(
                        controller: _city,
                        label: 'City',
                        icon: Icons.location_city_outlined,
                        required: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                PremiumSectionCard(
                  title: 'Map & location',
                  subtitle: 'Save a precise location for client visits.',
                  icon: Icons.location_on_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _location == null
                            ? 'Location is required for client visits.'
                            : '${_location!.latitude.toStringAsFixed(6)}, '
                                '${_location!.longitude.toStringAsFixed(6)}',
                        style: const TextStyle(color: premiumFormMuted),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _useCurrentLocation,
                        icon: const Icon(Icons.my_location_rounded),
                        label: const Text('Use current location'),
                      ),
                      if (_location != null && _showMap) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: SizedBox(
                            height: 240,
                            child: VisitRouteMap(
                              center: _location!,
                              to: _location,
                              selectingDestination: true,
                              onDestinationSelected: (point) =>
                                  setState(() => _location = point),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tap the map to adjust the saved location.',
                          style: TextStyle(
                            color: premiumFormMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: PremiumStickyAction(
            label: 'Save client',
            icon: Icons.save_outlined,
            onPressed: _busy ? null : _save,
            isLoading: _busy,
          ),
        ),
      );
}

class _ClientField extends StatelessWidget {
  const _ClientField({
    required this.controller,
    required this.label,
    required this.icon,
    this.required = false,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool required;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
        ),
        validator: required
            ? (value) =>
                value == null || value.trim().isEmpty ? 'Enter $label' : null
            : null,
      );
}

class _ClientsError extends StatelessWidget {
  const _ClientsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FtCard(
        child: Column(
          children: [
            const Icon(Icons.cloud_off_outlined, color: Colors.deepOrange),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
}

class _ClientsEmpty extends StatelessWidget {
  const _ClientsEmpty({required this.hasClients, required this.onClear});

  final bool hasClients;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => FtCard(
        child: Column(
          children: [
            const Icon(Icons.groups_2_outlined,
                size: 32, color: FtTheme.slate700),
            const SizedBox(height: 8),
            Text(
              hasClients ? 'No clients match these filters' : 'No clients yet',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              hasClients
                  ? 'Try another name, phone or status filter.'
                  : 'Add a client to see real customer records here.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: FtTheme.slate700),
            ),
            if (hasClients)
              TextButton(
                  onPressed: onClear, child: const Text('Clear filters')),
          ],
        ),
      );
}

LatLng? _clientPoint(DistributorItem client) {
  final latitude = client.latitude;
  final longitude = client.longitude;
  if (latitude == null ||
      longitude == null ||
      !latitude.isFinite ||
      !longitude.isFinite ||
      latitude < -90 ||
      latitude > 90 ||
      longitude < -180 ||
      longitude > 180) {
    return null;
  }
  return LatLng(latitude, longitude);
}
