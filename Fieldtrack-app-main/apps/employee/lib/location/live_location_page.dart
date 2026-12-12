import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:latlong2/latlong.dart';
import 'package:ft_ui/ft_ui.dart' show FtAppIcon;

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
  bool _humanitarianLayer = false;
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

  Future<void> _showTrackingDetails() async {
    final point =
        widget.tracker.latest ?? (_history.isNotEmpty ? _history.first : null);
    final nearestClient = _nearestClient(point);
    final address = point?.address.trim();
    final currentLocation = point == null
        ? 'Waiting for GPS fix'
        : address != null &&
                address.isNotEmpty &&
                address.toLowerCase() != 'live location'
            ? address
            : '${point.lat.toFixed(5)}, ${point.lng.toFixed(5)}';
    final sharedAt = DateTime.tryParse(point?.sharedAt ?? '')?.toLocal();
    final lastUpdate = sharedAt == null
        ? '--'
        : TimeOfDay.fromDateTime(sharedAt).format(context);
    final gpsStatus = widget.tracker.isLive
        ? 'Live'
        : widget.tracker.state == LiveTrackingState.waitingForFix
            ? 'Waiting'
            : point == null
                ? 'Offline'
                : 'Last seen';

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .78,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Tracking details',
                  style: TextStyle(
                    color: Color(0xFF10214A),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _LiveTrackingMetricsCard(
                currentLocation: currentLocation,
                lastUpdate: lastUpdate,
                gpsStatus: gpsStatus,
                onTap: point == null
                    ? null
                    : () => _centerMap(point.lat, point.lng),
              ),
              if (widget.tracker.error != null) ...[
                const SizedBox(height: 10),
                _LiveNotice(
                  icon: Icons.error_outline_rounded,
                  message: widget.tracker.error!,
                  color: const Color(0xFFB42318),
                  background: const Color(0xFFFFECEC),
                ),
              ],
              const SizedBox(height: 10),
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFE0E9FA)),
                ),
                child: ExpansionTile(
                  leading: const FtAppIcon(
                    Icons.my_location_rounded,
                    color: Color(0xFF1768F2),
                  ),
                  title: const Text(
                    'Tracking controls',
                    style: TextStyle(
                      color: Color(0xFF10214A),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    _sharing
                        ? 'Location sharing is on'
                        : 'Location sharing is off',
                    style: const TextStyle(fontSize: 12),
                  ),
                  children: [
                    SwitchListTile(
                      title: const Text('Map style'),
                      subtitle: Text(
                        _humanitarianLayer
                            ? 'Humanitarian map'
                            : 'Standard map',
                      ),
                      value: _humanitarianLayer,
                      onChanged: (value) =>
                          setState(() => _humanitarianLayer = value),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                      child: _LiveSharingCard(
                        sharing: _sharing,
                        updating: _updatingSharing,
                        sharingNow: _sharingNow,
                        onChanged: _setSharingEnabled,
                        onShareNow: !widget.onShift || !_sharing || _sharingNow
                            ? null
                            : _shareCurrentLocation,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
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
                    icon:
                        const FtAppIcon(Icons.arrow_forward_rounded, size: 15),
                    label: const Text('View Map'),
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
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final point =
        widget.tracker.latest ?? (_history.isNotEmpty ? _history.first : null);
    final live = widget.tracker.isLive && point != null;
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: 60,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: const Color(0xFF10214A),
        elevation: 0,
        surfaceTintColor: Colors.white,
        titleSpacing: 4,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(
            Icons.arrow_back_rounded,
            color: Color(0xFF1768F2),
            size: 27,
          ),
        ),
        title: const Text(
          'Live GPS',
          style: TextStyle(
            color: Color(0xFF10214A),
            fontWeight: FontWeight.w900,
            fontSize: 20,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        child: Column(
          children: [
            Expanded(child: _buildMap(point, live, name)),
            const SizedBox(height: 12),
            _LiveDutyCard(
              name: name,
              role: role,
              initial: initial,
              onDuty: widget.onShift,
              onTap: _showTrackingDetails,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(
    LocationPing? point,
    bool live,
    String employeeName,
  ) {
    final latitude = point?.lat;
    final longitude = point?.lng;
    final time = DateTime.tryParse(point?.sharedAt ?? '');
    final liveLabel = live
        ? 'LIVE • ${time == null ? 'now' : TimeOfDay.fromDateTime(time.toLocal()).format(context)}'
        : widget.tracker.state == LiveTrackingState.waitingForFix
            ? 'Waiting for GPS fix'
            : time == null
                ? 'Last location'
                : 'LAST LOCATION • ${TimeOfDay.fromDateTime(time.toLocal()).format(context)}';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFE5ECF8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x161C3B70),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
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
                  urlTemplate: _humanitarianLayer
                      ? 'https://tile.openstreetmap.fr/hot/{z}/{x}/{y}.png'
                      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
                          _LiveMapCallout(text: employeeName.toUpperCase()),
                          const SizedBox(height: 2),
                          _LiveLocationMarker(
                            animation: _pulse,
                            live: live,
                          ),
                        ],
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
                  FtAppIcon(
                    Icons.location_searching_rounded,
                    color: Color(0xFF1768F2),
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
            top: 14,
            left: 14,
            child: _LiveMapStatus(label: liveLabel, live: live),
          ),
          if (latitude != null && longitude != null)
            Positioned(
              right: 12,
              bottom: 20,
              child: _MapControlButton(
                tooltip: 'Center on my location',
                icon: Icons.my_location_rounded,
                onPressed: () => _centerMap(latitude, longitude),
                size: 58,
              ),
            ),
          const Positioned(
            left: 12,
            bottom: 8,
            child: Text(
              '© OpenStreetMap contributors',
              style: TextStyle(
                color: Color(0xFF344A77),
                fontSize: 9,
                fontWeight: FontWeight.w600,
                backgroundColor: Color(0xCCFFFFFF),
              ),
            ),
          ),
        ],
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
          leading: const FtAppIcon(
            Icons.history_rounded,
            color: Color(0xFF1768F2),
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
                leading: const FtAppIcon(
                  Icons.place_outlined,
                  color: Color(0xFF1768F2),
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
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.size = 46,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 3,
        borderRadius: BorderRadius.circular(size / 2),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon:
              FtAppIcon(icon, color: const Color(0xFF1768F2), size: size * .48),
          constraints: BoxConstraints.tightFor(width: size, height: size),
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
          color: Theme.of(context).colorScheme.surface,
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
              child: FtAppIcon(
                Icons.person_rounded,
                color: Color(0xFF1768F2),
                size: 19,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF10214A),
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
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
    required this.onTap,
  });

  final String name;
  final String role;
  final String initial;
  final bool onDuty;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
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
                  radius: 30,
                  backgroundColor: const Color(0xFFEAF2FF),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Color(0xFF1768F2),
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        role,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF53658C),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: onDuty
                        ? const Color(0xFFE0F8E3)
                        : const Color(0xFFF0F2F7),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FtAppIcon(
                        Icons.circle,
                        size: 10,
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
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _LiveTrackingMetricsCard extends StatelessWidget {
  const _LiveTrackingMetricsCard({
    required this.currentLocation,
    required this.lastUpdate,
    required this.gpsStatus,
    required this.onTap,
  });

  final String currentLocation;
  final String lastUpdate;
  final String gpsStatus;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE0E9FA)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0B173DB5),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: _TrackingMetric(
                    icon: Icons.location_on_rounded,
                    label: 'Current Location',
                    value: currentLocation,
                  ),
                ),
                const _MetricDivider(),
                Expanded(
                  child: _TrackingMetric(
                    icon: Icons.access_time_rounded,
                    label: 'Last Update',
                    value: lastUpdate,
                  ),
                ),
                const _MetricDivider(),
                Expanded(
                  child: _TrackingMetric(
                    icon: Icons.signal_cellular_alt_rounded,
                    label: 'GPS Status',
                    value: gpsStatus,
                    valueColor: gpsStatus == 'Live'
                        ? const Color(0xFF16834F)
                        : const Color(0xFF53658C),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _TrackingMetric extends StatelessWidget {
  const _TrackingMetric({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor = const Color(0xFF10214A),
  });

  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FtAppIcon(icon, color: const Color(0xFF53658C), size: 17),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF53658C),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: valueColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) => Container(
        height: 48,
        width: 1,
        color: const Color(0xFFCBD6E8),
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
                const FtAppIcon(
                  Icons.navigation_rounded,
                  color: Color(0xFF1768F2),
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
                    : const FtAppIcon(Icons.my_location_rounded, size: 16),
                label: Text(
                    sharingNow ? 'Getting GPS fix…' : 'Share Current Location'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1768F2),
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
          color: Theme.of(context).colorScheme.surface,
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
              child: const FtAppIcon(
                Icons.apartment_rounded,
                color: Color(0xFF1768F2),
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
            FtAppIcon(icon, color: color, size: 18),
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
                        color: const Color(0xFF1768F2).withValues(
                          alpha: 0.28 * (1 - animation.value * 0.6),
                        ),
                      ),
                    ),
                  ),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: live
                        ? const Color(0xFF1768F2)
                        : const Color(0xFF8994AA),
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
