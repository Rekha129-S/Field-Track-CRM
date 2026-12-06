import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:latlong2/latlong.dart';

import 'live_location_tracker.dart';

class LiveLocationPage extends StatefulWidget {
  const LiveLocationPage({
    super.key,
    required this.tracker,
    required this.onShift,
    required this.profile,
  });

  final LiveLocationTracker tracker;
  final bool onShift;
  final EmployeeProfile? profile;

  @override
  State<LiveLocationPage> createState() => _LiveLocationPageState();
}

class _LiveLocationPageState extends State<LiveLocationPage>
    with SingleTickerProviderStateMixin {
  List<LocationPing> _history = [];
  List<DistributorItem> _clients = [];
  String? _listError;
  String? _clientsError;
  bool _loadingHistory = true;
  bool _loadingClients = true;
  bool _updatingSharing = false;
  bool _sharingNow = false;
  late bool _sharingEnabled;
  final _mapController = MapController();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  bool get _sharing => _sharingEnabled;

  @override
  void initState() {
    super.initState();
    _sharingEnabled = widget.profile?.locationSharing ?? true;
    _pulse.repeat(reverse: true);
    widget.tracker.addListener(_onTracker);
    _loadHistory();
    _loadClients();
    // Ensure tracker is aligned when page opens.
    widget.tracker.syncShiftAndSharing(
      onShift: widget.onShift,
      locationSharing: _sharing,
    );
  }

  Future<void> _setSharingEnabled(bool enabled) async {
    setState(() => _updatingSharing = true);
    final result = await ProfileRepository().setLocationSharing(enabled);
    if (!mounted) return;
    result.when(
      ok: (profile) {
        setState(() {
          _sharingEnabled = profile.locationSharing;
          _updatingSharing = false;
        });
        widget.tracker.syncShiftAndSharing(
          onShift: widget.onShift,
          locationSharing: profile.locationSharing,
        );
      },
      err: (message) {
        setState(() => _updatingSharing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not update location sharing: $message')),
        );
      },
    );
  }

  Future<void> _shareCurrentLocation() async {
    setState(() => _sharingNow = true);
    try {
      await widget.tracker.shareOnceManual();
      widget.tracker.syncShiftAndSharing(
        onShift: widget.onShift,
        locationSharing: _sharing,
      );
    } finally {
      if (mounted) setState(() => _sharingNow = false);
    }
  }

  @override
  void dispose() {
    widget.tracker.removeListener(_onTracker);
    _pulse.dispose();
    super.dispose();
  }

  void _onTracker() {
    if (!mounted) return;
    final latest = widget.tracker.latest;
    if (latest != null) {
      setState(() {
        _history = [latest, ..._history.where((p) => p.id != latest.id)]
            .take(50)
            .toList();
      });
      try {
        _mapController.move(LatLng(latest.lat, latest.lng), 16);
      } catch (_) {}
    } else {
      setState(() {});
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _loadingHistory = true);
    final r = await LocationsRepository().listMine();
    if (!mounted) return;
    r.when(
      ok: (list) => setState(() {
        _history = list;
        _loadingHistory = false;
        _listError = null;
      }),
      err: (m) => setState(() {
        _listError = m;
        _loadingHistory = false;
      }),
    );
  }

  Future<void> _loadClients() async {
    setState(() => _loadingClients = true);
    final result = await DistributorsRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (items) => setState(() {
        _clients = items;
        _loadingClients = false;
        _clientsError = null;
      }),
      err: (message) => setState(() {
        _loadingClients = false;
        _clientsError = message;
      }),
    );
  }

  DistributorItem? _nearestClient(LocationPing? point) {
    if (point == null) return null;
    DistributorItem? nearest;
    var nearestDistance = double.infinity;
    for (final client in _clients) {
      final latitude = client.latitude;
      final longitude = client.longitude;
      if (latitude == null || longitude == null) continue;
      final distance = FtGeo.distanceMeters(
        point.lat,
        point.lng,
        latitude,
        longitude,
      );
      if (distance < nearestDistance) {
        nearest = client;
        nearestDistance = distance;
      }
    }
    return nearestDistance <= 5000 ? nearest : null;
  }

  double _distanceTo(LocationPing point, DistributorItem client) =>
      FtGeo.distanceMeters(
        point.lat,
        point.lng,
        client.latitude!,
        client.longitude!,
      );

  String _formatDistance(double distance) => distance < 1000
      ? '~${distance.round()} m'
      : '~${(distance / 1000).toStringAsFixed(1)} km';

  void _centerMap(double latitude, double longitude) {
    try {
      _mapController.move(LatLng(latitude, longitude), 16);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final point =
        widget.tracker.latest ?? (_history.isNotEmpty ? _history.first : null);
    final live = widget.tracker.isLive && point != null;
    final nearestClient = _nearestClient(point);
    final user = FtSupabase.user;
    final name = widget.profile?.fullName?.trim().isNotEmpty == true
        ? widget.profile!.fullName!.trim()
        : (widget.profile?.email ?? user?.email ?? 'Employee');
    final role = user?.appMetadata['fieldtrack_role'] == 'manager'
        ? 'Field Manager'
        : user?.appMetadata['fieldtrack_role'] == 'admin'
            ? 'Administrator'
            : 'Field Employee';
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        toolbarHeight: 52,
        backgroundColor: const Color(0xFF1454D1),
        foregroundColor: Colors.white,
        title: const Text(
          'Live GPS',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh location',
            onPressed: () {
              _loadHistory();
              _loadClients();
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
        children: [
          _buildMap(point, live, nearestClient),
          const SizedBox(height: 8),
          _LiveDutyCard(
            name: name,
            role: role,
            initial: initial,
            onDuty: widget.onShift,
          ),
          const SizedBox(height: 8),
          _LiveCurrentLocationCard(
            text: point == null
                ? 'Waiting for GPS fix'
                : '${point.lat.toFixed(5)}, ${point.lng.toFixed(5)}',
            onTap:
                point == null ? null : () => _centerMap(point.lat, point.lng),
          ),
          const SizedBox(height: 8),
          _LiveSharingCard(
            sharing: _sharing,
            updating: _updatingSharing,
            sharingNow: _sharingNow,
            onChanged: _setSharingEnabled,
            onShareNow: !widget.onShift || !_sharing || _sharingNow
                ? null
                : _shareCurrentLocation,
          ),
          if (widget.tracker.error != null) ...[
            const SizedBox(height: 8),
            _LiveNotice(
              icon: Icons.error_outline_rounded,
              message: widget.tracker.error!,
              color: const Color(0xFFB42318),
              background: const Color(0xFFFFECEC),
            ),
          ],
          if (widget.tracker.backgroundTrackingLimited) ...[
            const SizedBox(height: 8),
            const _LiveNotice(
              icon: Icons.info_outline_rounded,
              message:
                  'Live GPS works while this screen is open. Allow location '
                  'all the time to continue tracking in the background.',
              color: Color(0xFF9A5A00),
              background: Color(0xFFFFF5E5),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Nearby Area',
                  style: TextStyle(
                    color: Color(0xFF10214A),
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: nearestClient == null || point == null
                    ? null
                    : () => _centerMap(
                          nearestClient.latitude!,
                          nearestClient.longitude!,
                        ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                label: const Text('View Map'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1454D1),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          if (_loadingClients)
            const LinearProgressIndicator(minHeight: 2)
          else if (_clientsError != null)
            _LiveNotice(
              icon: Icons.error_outline_rounded,
              message: 'Nearby clients unavailable: $_clientsError',
              color: const Color(0xFFB42318),
              background: const Color(0xFFFFECEC),
            )
          else if (nearestClient == null || point == null)
            const _NearbyClientCard(
              name: 'No saved client locations nearby',
              distance: 'Client locations within 5 km will appear here.',
            )
          else
            _NearbyClientCard(
              name: nearestClient.name,
              distance: _formatDistance(_distanceTo(point, nearestClient)),
            ),
          const SizedBox(height: 8),
          _buildLocationHistory(),
        ],
      ),
    );
  }

  Widget _buildMap(
    LocationPing? point,
    bool live,
    DistributorItem? nearestClient,
  ) {
    final latitude = point?.lat;
    final longitude = point?.lng;
    final time = DateTime.tryParse(point?.sharedAt ?? '');
    final liveLabel = live
        ? 'Live · ${time == null ? 'now' : TimeOfDay.fromDateTime(time.toLocal()).format(context)}'
        : widget.tracker.state == LiveTrackingState.waitingForFix
            ? 'Waiting for GPS fix'
            : 'Last location';

    return SizedBox(
      height: 290,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(18),
        ),
        child: Stack(
          children: [
            if (latitude != null && longitude != null)
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: LatLng(latitude, longitude),
                  initialZoom: 15,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'app.fieldtrack.employee',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(latitude, longitude),
                        width: 190,
                        height: 110,
                        alignment: Alignment.bottomCenter,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _LiveMapCallout(
                              text:
                                  '${latitude.toFixed(5)}, ${longitude.toFixed(5)}',
                            ),
                            const SizedBox(height: 2),
                            _LiveLocationMarker(
                              animation: _pulse,
                              live: live,
                            ),
                          ],
                        ),
                      ),
                      if (nearestClient?.latitude != null &&
                          nearestClient?.longitude != null)
                        Marker(
                          point: LatLng(
                            nearestClient!.latitude!,
                            nearestClient.longitude!,
                          ),
                          width: 42,
                          height: 48,
                          child: const Icon(
                            Icons.apartment_rounded,
                            color: Color(0xFF1454D1),
                            size: 31,
                          ),
                        ),
                    ],
                  ),
                ],
              )
            else
              Container(
                color: const Color(0xFFE7EFF8),
                alignment: Alignment.center,
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_searching_rounded,
                      color: Color(0xFF1454D1),
                      size: 36,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Waiting for your current location',
                      style: TextStyle(
                        color: Color(0xFF344A77),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              top: 10,
              left: 10,
              child: _LiveMapStatus(label: liveLabel, live: live),
            ),
            if (latitude != null && longitude != null)
              Positioned(
                right: 12,
                bottom: 12,
                child: Material(
                  color: Colors.white,
                  elevation: 3,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Center on my location',
                    onPressed: () => _centerMap(latitude, longitude),
                    icon: const Icon(
                      Icons.my_location_rounded,
                      color: Color(0xFF10214A),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationHistory() => Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE0E9FA)),
        ),
        child: ExpansionTile(
          leading: const Icon(
            Icons.history_rounded,
            color: Color(0xFF1454D1),
          ),
          title: const Text(
            'Location History',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text('${_history.length} saved location updates'),
          children: [
            if (_loadingHistory) const LinearProgressIndicator(minHeight: 2),
            if (_listError != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Could not load history: $_listError',
                  style: const TextStyle(color: Color(0xFFB42318)),
                ),
              ),
            if (!_loadingHistory && _history.isEmpty && _listError == null)
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 14),
                child: Text('No locations shared yet.'),
              ),
            ..._history.map(
              (item) => ListTile(
                dense: true,
                leading: const Icon(
                  Icons.place_outlined,
                  color: Color(0xFF1454D1),
                ),
                title: Text(
                  item.address.isNotEmpty ? item.address : item.label,
                ),
                subtitle: Text(
                  '${item.sharedAt} · ${item.lat.toFixed(5)}, '
                  '${item.lng.toFixed(5)}',
                ),
              ),
            ),
          ],
        ),
      );
}

class _LiveMapStatus extends StatelessWidget {
  const _LiveMapStatus({required this.label, required this.live});

  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .96),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A10214A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: live ? const Color(0xFF16A765) : const Color(0xFFE6A123),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF10214A),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class _LiveMapCallout extends StatelessWidget {
  const _LiveMapCallout({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 178),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2610214A),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 15,
              backgroundColor: Color(0xFFEAF1FF),
              child: Icon(
                Icons.person_rounded,
                color: Color(0xFF1454D1),
                size: 19,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'You are here',
                    style: TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF53658C),
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _LiveDutyCard extends StatelessWidget {
  const _LiveDutyCard({
    required this.name,
    required this.role,
    required this.initial,
    required this.onDuty,
  });

  final String name;
  final String role;
  final String initial;
  final bool onDuty;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E9FA)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B173DB5),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 27,
              backgroundColor: const Color(0xFFE7F0FF),
              child: Text(
                initial,
                style: const TextStyle(
                  color: Color(0xFF1454D1),
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    role,
                    style: const TextStyle(
                      color: Color(0xFF53658C),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color:
                    onDuty ? const Color(0xFFE7F8EF) : const Color(0xFFF0F2F7),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.circle,
                    size: 8,
                    color: onDuty
                        ? const Color(0xFF16A765)
                        : const Color(0xFF8994AA),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    onDuty ? 'On Duty' : 'Off Duty',
                    style: TextStyle(
                      color: onDuty
                          ? const Color(0xFF16834F)
                          : const Color(0xFF64708A),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _LiveCurrentLocationCard extends StatelessWidget {
  const _LiveCurrentLocationCard({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFF2F5FF),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  color: Color(0xFF1454D1),
                  size: 22,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Current Location',
                        style: TextStyle(
                          color: Color(0xFF53658C),
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF53658C),
                ),
              ],
            ),
          ),
        ),
      );
}

class _LiveSharingCard extends StatelessWidget {
  const _LiveSharingCard({
    required this.sharing,
    required this.updating,
    required this.sharingNow,
    required this.onChanged,
    required this.onShareNow,
  });

  final bool sharing;
  final bool updating;
  final bool sharingNow;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onShareNow;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(11, 6, 8, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE9F0FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFDCE6FB)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(
                  Icons.navigation_rounded,
                  color: Color(0xFF1454D1),
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Live Location Sharing',
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        sharing ? 'Active' : 'Off',
                        style: TextStyle(
                          color: sharing
                              ? const Color(0xFF16834F)
                              : const Color(0xFF64708A),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (updating)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Switch(
                    value: sharing,
                    onChanged: onChanged,
                    activeThumbColor: const Color(0xFF16A765),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onShareNow,
                icon: sharingNow
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 16),
                label: Text(
                    sharingNow ? 'Getting GPS fix…' : 'Share Current Location'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1454D1),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
        ),
      );
}

class _NearbyClientCard extends StatelessWidget {
  const _NearbyClientCard({required this.name, required this.distance});

  final String name;
  final String distance;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE0E9FA)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B173DB5),
              blurRadius: 7,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1FF),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.apartment_rounded,
                color: Color(0xFF1454D1),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    distance,
                    style: const TextStyle(
                      color: Color(0xFF53658C),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _LiveNotice extends StatelessWidget {
  const _LiveNotice({
    required this.icon,
    required this.message,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String message;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: color, fontSize: 11),
              ),
            ),
          ],
        ),
      );
}

class _LiveLocationMarker extends StatelessWidget {
  const _LiveLocationMarker({
    required this.animation,
    required this.live,
  });

  final Animation<double> animation;
  final bool live;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final scale = live ? 0.75 + animation.value * 0.55 : 0.0;
          return SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (live)
                  Transform.scale(
                    scale: scale,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: FtTheme.emerald.withValues(
                          alpha: 0.28 * (1 - animation.value * 0.6),
                        ),
                      ),
                    ),
                  ),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: live ? FtTheme.emerald : Colors.redAccent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 5,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
}

extension on double {
  String toFixed(int n) => toStringAsFixed(n);
}
