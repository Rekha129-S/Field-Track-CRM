import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'premium_form_ui.dart';
import 'fieldtrack_action_button.dart';
import 'visit_route_map.dart';

const _clientBlue = Color(0xFF007BFF);
const _clientBlueSoft = Color(0xFFEAF3FF);
const _clientInk = Color(0xFF111827);
const _clientMuted = Color(0xFF6B7280);
const _clientBorder = Color(0xFFE5E7EB);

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
  final _searchFocus = FocusNode();
  List<DistributorItem> _clients = [];
  String _status = 'all';
  String _city = 'All cities';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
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
      city: _city,
      status: _status,
    );
    final activeCount = _clients.where((client) => client.isActive).length;
    final inactiveCount = _clients.length - activeCount;
    final cities = _clients
        .map((client) => client.city.trim())
        .where((city) => city.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: _clientInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(Icons.arrow_back_rounded, color: Colors.black),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Clients',
              style: TextStyle(
                color: _clientInk,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              'Manage your customers and companies',
              style: TextStyle(color: _clientMuted, fontSize: 11),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Search clients',
            onPressed: () => FocusScope.of(context).requestFocus(_searchFocus),
            icon: const FtAppIcon(Icons.search_rounded, size: 28),
          ),
          if (widget.onOpenProfile != null)
            _ClientsProfileButton(
              displayName: FtSupabase.user?.email ?? 'Rekha Patil',
              onPressed: widget.onOpenProfile!,
            ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FieldTrackActionButton(
        label: 'Add Client',
        onPressed: _addClient,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 112),
          children: [
            _ClientsHero(total: _clients.length),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final entry in [
                  ('all', 'All', _clients.length),
                  ('active', 'Active', activeCount),
                  ('inactive', 'Inactive', inactiveCount),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _ClientStatusFilter(
                        label: entry.$2,
                        count: entry.$3,
                        status: entry.$1,
                        selected: _status == entry.$1,
                        onTap: () => setState(() => _status = entry.$1),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: TextField(
                        controller: _searchController,
                        focusNode: _searchFocus,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText:
                              'Search clients by name, code, or location...',
                          hintStyle: const TextStyle(
                            color: Color(0xFF56627A),
                            fontSize: 12,
                          ),
                          prefixIcon: const FtAppIcon(
                            Icons.search_rounded,
                            size: 25,
                            color: Color(0xFF52617A),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0E7F1),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: const BorderSide(
                              color: Color(0xFFE0E7F1),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: const BorderSide(
                              color: _clientBlue,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ClientFilterButton(
                    onTap: () => _showClientFilters(cities),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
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
                    _city = 'All cities';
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
                  onEmail: client.email.trim().isEmpty
                      ? null
                      : () => _launchClientAction(
                            Uri(scheme: 'mailto', path: client.email),
                          ),
                  onWhatsapp: _clientPhone(client).isEmpty
                      ? null
                      : () => _launchClientAction(
                            Uri.https(
                              'wa.me',
                              '/${_clientPhone(client).replaceAll(
                                RegExp(r'[^0-9]'),
                                '',
                              )}',
                            ),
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

  Future<void> _showClientFilters(List<String> cities) async {
    final selectedCity = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            const Text(
              'Filter clients by city',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final city in ['All cities', ...cities])
              ListTile(
                title: Text(city),
                trailing: _city == city
                    ? const FtAppIcon(Icons.check_rounded, color: _clientBlue)
                    : null,
                onTap: () => Navigator.of(context).pop(city),
              ),
          ],
        ),
      ),
    );
    if (selectedCity != null && mounted) {
      setState(() => _city = selectedCity);
    }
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

class _ClientsHero extends StatelessWidget {
  const _ClientsHero({required this.total});

  final int total;

  @override
  Widget build(BuildContext context) => Container(
        height: 84,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _clientBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _clientBlueSoft,
                shape: BoxShape.circle,
              ),
              child: const FtAppIcon(
                Icons.groups_rounded,
                color: _clientBlue,
                size: 31,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Clients',
                    style: TextStyle(
                      color: _clientInk,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'Total: $total Clients',
                    style: const TextStyle(
                      color: _clientMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 104, child: _ClientBuildingArtwork()),
          ],
        ),
      );
}

class _ClientBuildingArtwork extends StatelessWidget {
  const _ClientBuildingArtwork();

  @override
  Widget build(BuildContext context) => const Center(
        child: FtAppIcon(
          Icons.location_city_rounded,
          color: _clientBlue,
          size: 40,
        ),
      );
}

class _ClientsProfileButton extends StatelessWidget {
  const _ClientsProfileButton({
    required this.displayName,
    required this.onPressed,
  });

  final String displayName;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final name = displayName.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: GestureDetector(
        onTap: onPressed,
        child: CircleAvatar(
          radius: 21,
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: _clientBlue,
          child: Text(
            name.isEmpty ? 'R' : name[0].toUpperCase(),
            style: const TextStyle(
              color: _clientBlue,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _ClientFilterButton extends StatelessWidget {
  const _ClientFilterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: const SizedBox(
            width: 44,
            height: 42,
            child: FtAppIcon(
              Icons.tune_rounded,
              color: _clientBlue,
              size: 25,
            ),
          ),
        ),
      );
}

class _ClientStatusFilter extends StatelessWidget {
  const _ClientStatusFilter({
    required this.label,
    required this.count,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final String status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? _clientBlueSoft : Colors.white,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(26),
          child: Container(
            height: 35,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: selected ? _clientBlue : _clientBorder,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D15315B),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (status != 'all') ...[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: status == 'active'
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFF28A00),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                if (status == 'all') ...[
                  FtAppIcon(
                    Icons.grid_view_rounded,
                    size: 16,
                    color: _clientBlue,
                  ),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    '$label ($count)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? _clientBlue : _clientInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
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
    required this.onEmail,
    required this.onWhatsapp,
    required this.onDirections,
  });

  final DistributorItem client;
  final VoidCallback onTap;
  final VoidCallback onStatusChanged;
  final VoidCallback? onCall;
  final VoidCallback? onEmail;
  final VoidCallback? onWhatsapp;
  final VoidCallback? onDirections;

  @override
  Widget build(BuildContext context) {
    final accent =
        client.isActive ? const Color(0xFF16A34A) : const Color(0xFFF28A00);
    final detail = client.additionalInfo.trim().isNotEmpty
        ? client.additionalInfo.trim()
        : 'Code: ${client.code}';
    final location = client.city.trim().isNotEmpty
        ? (client.address.trim().isEmpty
            ? client.city.trim()
            : '${client.city.trim()}, ${client.address.trim()}')
        : client.address.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EAF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1419335C),
            blurRadius: 5,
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
            padding: const EdgeInsets.fromLTRB(7, 9, 6, 9),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 66,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: FtAppIcon(
                    Icons.apartment_rounded,
                    size: 34,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        client.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _clientInk,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const FtAppIcon(
                            Icons.business_center_outlined,
                            size: 15,
                            color: Color(0xFF56627A),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _clientMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const FtAppIcon(
                            Icons.location_on_rounded,
                            size: 16,
                            color: Color(0xFF56627A),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              location.isEmpty ? 'Location not set' : location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _clientMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                _ClientQuickAction(
                  icon: Icons.call_rounded,
                  tooltip: 'Call client',
                  color: _clientBlue,
                  onTap: onCall,
                ),
                const SizedBox(width: 4),
                _ClientQuickAction(
                  icon: Icons.mail_outline_rounded,
                  tooltip: 'Email client',
                  color: _clientBlue,
                  onTap: onEmail,
                ),
                const SizedBox(width: 4),
                _ClientQuickAction(
                  icon: Icons.chat_rounded,
                  tooltip: 'WhatsApp client',
                  color: const Color(0xFF16A34A),
                  onTap: onWhatsapp,
                ),
                const SizedBox(width: 2),
                PopupMenuButton<String>(
                  tooltip: 'Client actions',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40),
                  onSelected: (action) {
                    if (action == 'status') onStatusChanged();
                    if (action == 'directions' && onDirections != null) {
                      onDirections!();
                    }
                    if (action == 'details') onTap();
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'details',
                      child: Text('View details'),
                    ),
                    if (onDirections != null)
                      const PopupMenuItem(
                        value: 'directions',
                        child: Text('Directions'),
                      ),
                    PopupMenuItem(
                      value: 'status',
                      child: Text(
                        client.isActive ? 'Mark inactive' : 'Mark active',
                      ),
                    ),
                  ],
                  icon: const FtAppIcon(
                    Icons.more_vert_rounded,
                    color: _clientInk,
                    size: 21,
                  ),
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
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 34,
        height: 34,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            foregroundColor: color,
            backgroundColor: Theme.of(context).colorScheme.surface,
            side:
                BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          icon: FtAppIcon(icon, size: 19),
        ),
      );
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: _clientInk,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(Icons.arrow_back_rounded),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FtAppIcon(Icons.location_on_rounded, size: 31, color: _clientBlue),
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
              avatarBackgroundColor: Colors.white,
              avatarForegroundColor: _clientBlue,
            ),
        ],
      ),
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: _clientBlue,
              ),
        ),
        child: NavigationBar(
          selectedIndex: 2,
          backgroundColor: Theme.of(context).colorScheme.surface,
          indicatorColor: _clientBlueSoft,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: FtAppIcon(Icons.home_outlined),
              selectedIcon: FtAppIcon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: FtAppIcon(Icons.people_outline_rounded),
              selectedIcon: FtAppIcon(Icons.people_rounded),
              label: 'Leads',
            ),
            NavigationDestination(
              icon: FtAppIcon(Icons.place_rounded),
              selectedIcon: FtAppIcon(Icons.place_rounded),
              label: 'Visits',
            ),
            NavigationDestination(
              icon: FtAppIcon(Icons.handshake_outlined),
              selectedIcon: FtAppIcon(Icons.handshake_rounded),
              label: 'Deals',
            ),
            NavigationDestination(
              icon: FtAppIcon(Icons.grid_view_outlined),
              selectedIcon: FtAppIcon(Icons.grid_view_rounded),
              label: 'More',
            ),
          ],
          onDestinationSelected: (index) {
            if (index == 2) return;
            Navigator.of(context).pop();
          },
        ),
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
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: _clientBlueSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const FtAppIcon(
                        Icons.apartment_rounded,
                        size: 58,
                        color: _clientBlue,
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
                                FtAppIcon(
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
                              color: _clientInk,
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
                              color: _clientMuted,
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
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    _ClientAction(
                      icon: Icons.phone_rounded,
                      label: 'Call',
                      color: _clientBlue,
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
                      color: _clientBlue,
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
                      color: _clientBlue,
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
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Client Information',
                      style: TextStyle(
                        color: _clientInk,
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
                  color: Theme.of(context).colorScheme.surface,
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
                                  ? _clientBlueSoft
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              tab,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _tab == tab ? _clientBlue : _clientInk,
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
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: _tab == 'Overview'
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              FtAppIcon(
                                Icons.description_rounded,
                                color: _clientBlue,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Business Summary',
                                style: TextStyle(
                                  color: _clientInk,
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
                              color: _clientMuted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Row(
                            children: [
                              FtAppIcon(
                                Icons.sell_rounded,
                                color: _clientBlue,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Tags',
                                style: TextStyle(
                                  color: _clientInk,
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
                          color: _clientMuted,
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
                child: FtAppIcon(icon, size: 21),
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
            FtAppIcon(icon, size: 18, color: _clientBlue),
            const SizedBox(width: 8),
            SizedBox(
              width: 105,
              child: Text(
                label,
                style: const TextStyle(
                  color: _clientInk,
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
                  color: _clientMuted,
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
          color: _clientBlueSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: _clientBlue,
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
  final _company = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  String? _state;
  LatLng? _location;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code.text =
        'CLI-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}';
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _company.dispose();
    _mobile.dispose();
    _email.dispose();
    _address.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _pickLocation() async {
    final location = await showModalBottomSheet<LatLng>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .78,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Set client location',
                        style: TextStyle(
                          color: premiumFormInk,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const FtAppIcon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  'Tap the map to place the client pin.',
                  style: TextStyle(color: premiumFormMuted),
                ),
              ),
              Expanded(
                child: VisitRouteMap(
                  center: _location ?? const LatLng(12.9716, 77.5946),
                  to: _location,
                  selectingDestination: true,
                  onDestinationSelected: (point) =>
                      Navigator.pop(context, point),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || location == null) return;
    setState(() {
      _location = location;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final location = _location;
    if (location == null) {
      setState(() => _error = 'Set the client location on the map first.');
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
      city: [
        _city.text.trim(),
        if (_state != null && _state!.isNotEmpty) _state!,
      ].join(', '),
      latitude: location.latitude,
      longitude: location.longitude,
      email: _email.text,
      additionalInfo: _company.text,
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
        child: Builder(
          builder: (context) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme: Theme.of(context).colorScheme.copyWith(
                    primary: _clientBlue,
                    secondary: _clientBlue,
                  ),
              inputDecorationTheme:
                  Theme.of(context).inputDecorationTheme.copyWith(
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: _clientBlue, width: 1.5),
                        ),
                        prefixIconColor: _clientBlue,
                      ),
            ),
            child: Scaffold(
              backgroundColor: Theme.of(context).colorScheme.surface,
              appBar: AppBar(
                toolbarHeight: 68,
                backgroundColor: Theme.of(context).colorScheme.surface,
                foregroundColor: _clientInk,
                iconTheme: const IconThemeData(color: _clientBlue),
                title: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add Client',
                      style: TextStyle(
                        color: _clientInk,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Create a new client profile',
                      style: TextStyle(
                        color: _clientMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                actions: [
                  if (widget.onOpenProfile != null)
                    FtProfileMenuButton(
                      displayName: FtSupabase.user?.email ?? 'Employee',
                      onOpenProfile: widget.onOpenProfile!,
                      avatarBackgroundColor: Colors.white,
                      avatarForegroundColor: _clientBlue,
                    ),
                ],
              ),
              body: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    _ClientFormHero(),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      PremiumFormError(message: _error!),
                    ],
                    const SizedBox(height: 16),
                    _ClientEditorSection(
                      title: 'Client Information',
                      subtitle: 'Basic details about your client',
                      icon: Icons.person_outline_rounded,
                      child: Column(
                        children: [
                          _ClientField(
                            controller: _name,
                            label: 'Client Name *',
                            icon: Icons.person_outline_rounded,
                            required: true,
                          ),
                          const SizedBox(height: 12),
                          _ClientField(
                            controller: _company,
                            label: 'Company Name',
                            icon: Icons.business_outlined,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ClientEditorSection(
                      title: 'Contact Information',
                      subtitle: 'How to reach this client',
                      icon: Icons.call_outlined,
                      child: Column(
                        children: [
                          _ClientField(
                            controller: _mobile,
                            label: 'Phone Number *',
                            icon: Icons.phone_outlined,
                            required: true,
                            keyboardType: TextInputType.phone,
                          ),
                          const SizedBox(height: 12),
                          _ClientField(
                            controller: _email,
                            label: 'Email Address (Optional)',
                            icon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              final email = value?.trim() ?? '';
                              if (email.isNotEmpty &&
                                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(email)) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ClientEditorSection(
                      title: 'Address Information',
                      subtitle: 'Where this client is located',
                      icon: Icons.location_on_outlined,
                      child: Column(
                        children: [
                          _ClientField(
                            controller: _address,
                            label: 'Address *',
                            icon: Icons.location_on_outlined,
                            required: true,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _ClientField(
                                  controller: _city,
                                  label: 'City *',
                                  icon: Icons.location_city_outlined,
                                  required: true,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _state,
                                  decoration: const InputDecoration(
                                    hintText: 'State',
                                    prefixIcon: FtAppIcon(Icons.map_outlined),
                                  ),
                                  items: _clientStates
                                      .map(
                                        (state) => DropdownMenuItem(
                                          value: state,
                                          child: Text(
                                            state,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (value) =>
                                      setState(() => _state = value),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ClientEditorSection(
                      title: 'Location on Map',
                      subtitle: 'Pin this location for easier field visits',
                      icon: Icons.map_outlined,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              height: 112,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  VisitRouteMap(
                                    center: _location ??
                                        const LatLng(12.9716, 77.5946),
                                    to: _location,
                                  ),
                                  if (_location == null)
                                    const IgnorePointer(
                                      child: Center(
                                        child: FtAppIcon(
                                          Icons.location_on_rounded,
                                          color: _clientBlue,
                                          size: 38,
                                        ),
                                      ),
                                    ),
                                  Positioned(
                                    right: 10,
                                    top: 10,
                                    child: FilledButton.icon(
                                      onPressed: _busy ? null : _pickLocation,
                                      icon: const FtAppIcon(Icons.map_outlined,
                                          size: 17),
                                      label: Text(
                                        _location == null
                                            ? 'Set on Map'
                                            : 'Change Pin',
                                      ),
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 38),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        backgroundColor: Theme.of(context)
                                            .colorScheme
                                            .surface,
                                        foregroundColor: _clientBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Row(
                            children: [
                              FtAppIcon(
                                Icons.info_outline_rounded,
                                color: _clientBlue,
                                size: 17,
                              ),
                              SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'Tap “Set on Map” to pin the client location.',
                                  style: TextStyle(
                                    color: premiumFormMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const FtAppIcon(Icons.save_outlined),
                    label: Text(_busy ? 'Saving…' : 'Save Client'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: _clientBlue,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

const _clientStates = [
  'Andhra Pradesh',
  'Arunachal Pradesh',
  'Assam',
  'Bihar',
  'Chhattisgarh',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Madhya Pradesh',
  'Maharashtra',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Odisha',
  'Punjab',
  'Rajasthan',
  'Sikkim',
  'Tamil Nadu',
  'Telangana',
  'Tripura',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
];

class _ClientFormHero extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _clientBorder),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add New Client',
                    style: TextStyle(
                      color: _clientInk,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Enter client details to create a profile',
                    style: TextStyle(
                      color: _clientMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FtAppIcon(
              Icons.apartment_rounded,
              size: 42,
              color: _clientBlue,
            ),
          ],
        ),
      );
}

class _ClientEditorSection extends StatelessWidget {
  const _ClientEditorSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _clientBorder),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080D2440),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _clientBlueSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: FtAppIcon(icon, color: _clientBlue, size: 20),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: _clientInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: _clientMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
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
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool required;
  final TextInputType? keyboardType;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText: label,
          prefixIcon: FtAppIcon(icon, color: _clientBlue),
        ),
        validator: validator ??
            (required
                ? (value) => value == null || value.trim().isEmpty
                    ? 'Enter $label'
                    : null
                : null),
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
            const FtAppIcon(Icons.cloud_off_outlined, color: Colors.deepOrange),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            TextButton.icon(
              onPressed: onRetry,
              icon: const FtAppIcon(Icons.refresh),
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
            const FtAppIcon(Icons.groups_2_outlined,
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
