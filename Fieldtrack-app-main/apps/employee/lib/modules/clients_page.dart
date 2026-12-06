import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../location/fieldtrack_gps.dart';
import 'visit_route_map.dart';

List<DistributorItem> filterClients(
  List<DistributorItem> clients, {
  String query = '',
  String city = 'All cities',
}) {
  final normalizedQuery = query.trim().toLowerCase();
  return clients.where((client) {
    final matchesQuery = normalizedQuery.isEmpty ||
        [
          client.name,
          client.code,
          client.mobile,
          client.address,
          client.city,
        ].any((value) => value.toLowerCase().contains(normalizedQuery));
    final matchesCity = city == 'All cities' || client.city == city;
    return matchesQuery && matchesCity;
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
        _city = _cityOptions.contains(_city) ? _city : 'All cities';
        _loading = false;
      }),
      err: (message) => setState(() {
        _error = message;
        _loading = false;
      }),
    );
  }

  List<String> get _cityOptions {
    final cities = _clients
        .map((client) => client.city.trim())
        .where((city) => city.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return ['All cities', ...cities];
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

  @override
  Widget build(BuildContext context) {
    final clients = filterClients(
      _clients,
      query: _searchController.text,
      city: _city,
    );
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: const Text('Clients'),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addClient,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add client'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            FtCard(
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: FtTheme.emeraldSoft,
                    foregroundColor: FtTheme.emeraldDark,
                    child: Icon(Icons.groups_2_outlined),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Client directory',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${clients.length} of ${_clients.length} clients',
                          style: const TextStyle(color: FtTheme.slate700),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: FtTheme.slate700),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search clients...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _city,
              decoration: const InputDecoration(
                labelText: 'City',
                prefixIcon: Icon(Icons.location_city_outlined),
              ),
              items: _cityOptions
                  .map((city) =>
                      DropdownMenuItem(value: city, child: Text(city)))
                  .toList(),
              onChanged: (value) =>
                  setState(() => _city = value ?? 'All cities'),
            ),
            const SizedBox(height: 12),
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
                  setState(() => _city = 'All cities');
                },
              )
            else
              ...clients.map(
                (client) => _ClientCard(
                  client: client,
                  onTap: () => _showClient(client),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.client, required this.onTap});

  final DistributorItem client;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(FtTheme.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: FtTheme.emeraldSoft,
                      foregroundColor: FtTheme.emeraldDark,
                      child: Text(
                        client.name.isEmpty
                            ? '?'
                            : client.name.substring(0, 1).toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            client.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            client.city.isEmpty ? client.code : client.city,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: FtTheme.slate700),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: FtTheme.slate700),
                  ],
                ),
                const Divider(height: 22),
                if (client.mobile.isNotEmpty)
                  _ClientInfoLine(
                    icon: Icons.phone_outlined,
                    text: client.mobile,
                  ),
                if (client.address.isNotEmpty)
                  _ClientInfoLine(
                    icon: Icons.place_outlined,
                    text: client.address,
                  ),
                if (client.latitude != null && client.longitude != null)
                  const _ClientInfoLine(
                    icon: Icons.my_location_outlined,
                    text: 'Location saved',
                  ),
              ],
            ),
          ),
        ),
      );
}

class _ClientInfoLine extends StatelessWidget {
  const _ClientInfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(
          children: [
            Icon(icon, size: 17, color: FtTheme.slate700),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: FtTheme.slate700),
              ),
            ),
          ],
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
                    _ClientDetailLine(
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
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: FtTheme.slate50,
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              FtCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Client details',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    _ClientField(
                      controller: _code,
                      label: 'Client code',
                      icon: Icons.tag_outlined,
                      required: true,
                    ),
                    const SizedBox(height: 10),
                    _ClientField(
                      controller: _name,
                      label: 'Client name',
                      icon: Icons.business_outlined,
                      required: true,
                    ),
                    const SizedBox(height: 10),
                    _ClientField(
                      controller: _mobile,
                      label: 'Phone',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 10),
                    _ClientField(
                      controller: _address,
                      label: 'Address',
                      icon: Icons.place_outlined,
                    ),
                    const SizedBox(height: 10),
                    _ClientField(
                      controller: _city,
                      label: 'City',
                      icon: Icons.location_city_outlined,
                      required: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              FtCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Client location',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _location == null
                          ? 'Location is required for customer visits.'
                          : '${_location!.latitude.toStringAsFixed(6)}, '
                              '${_location!.longitude.toStringAsFixed(6)}',
                      style: const TextStyle(color: FtTheme.slate700),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _useCurrentLocation,
                      icon: const Icon(Icons.my_location_rounded),
                      label: const Text('Use current location'),
                    ),
                    if (_location != null && _showMap) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 240,
                        child: VisitRouteMap(
                          center: _location!,
                          to: _location,
                          selectingDestination: true,
                          onDestinationSelected: (point) =>
                              setState(() => _location = point),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tap the map to adjust the saved location.',
                        style: TextStyle(
                          color: FtTheme.slate700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_busy ? 'Saving…' : 'Save client'),
              ),
            ],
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
              hasClients ? 'No clients match your search' : 'No clients yet',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              hasClients
                  ? 'Try another name, phone, address or city.'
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
