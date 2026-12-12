import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:latlong2/latlong.dart';

class ManagerLiveMapPage extends StatefulWidget {
  const ManagerLiveMapPage({super.key});

  @override
  State<ManagerLiveMapPage> createState() => _ManagerLiveMapPageState();
}

class _ManagerLiveMapPageState extends State<ManagerLiveMapPage> {
  static const _refreshInterval = Duration(seconds: 10);
  static const _emptyMapCenter = LatLng(20.5937, 78.9629);

  final _mapController = MapController();
  List<LiveEmployeeLocation> _employees = [];
  Timer? _refreshTimer;
  String? _error;
  bool _loading = true;
  bool _requestInFlight = false;
  bool _mapReady = false;
  bool _hasCentered = false;

  @override
  void initState() {
    super.initState();
    _loadLocations();
    _refreshTimer = Timer.periodic(_refreshInterval, (_) => _loadLocations());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadLocations() async {
    if (_requestInFlight) return;
    _requestInFlight = true;
    final result = await LocationsRepository().listLiveEmployees();
    if (!mounted) {
      _requestInFlight = false;
      return;
    }

    result.when(
      ok: (employees) {
        setState(() {
          _employees = employees;
          _loading = false;
          _error = null;
        });
        if (!_hasCentered && employees.isNotEmpty && _mapReady) {
          _centerOnEmployees(employees);
        }
      },
      err: (message) => setState(() {
        _loading = false;
        _error = message;
      }),
    );
    _requestInFlight = false;
  }

  void _onMapReady() {
    _mapReady = true;
    if (!_hasCentered && _employees.isNotEmpty) {
      _centerOnEmployees(_employees);
    }
  }

  void _centerOnEmployees(List<LiveEmployeeLocation> employees) {
    final points = employees.map((e) => LatLng(e.lat, e.lng)).toList();
    if (points.length == 1) {
      _mapController.move(points.single, 15);
    } else {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(48),
        ),
      );
    }
    _hasCentered = true;
  }

  void _showEmployee(LiveEmployeeLocation employee) {
    _mapController.move(LatLng(employee.lat, employee.lng), 16);
  }

  String _updatedAgo(DateTime value) {
    final seconds = DateTime.now().difference(value).inSeconds.clamp(0, 999999);
    if (seconds < 60) return '$seconds sec ago';
    final minutes = seconds ~/ 60;
    return '$minutes min ago';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: const Text('Live employees'),
        actions: [
          IconButton(
            tooltip: 'Refresh locations',
            onPressed: _loadLocations,
            icon: const FtAppIcon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadLocations,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FtCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const FtAppIcon(
                        Icons.groups_rounded,
                        color: FtTheme.emeraldDark,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_employees.length} active employee${_employees.length == 1 ? '' : 's'}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const FtStatusChip(label: '10s refresh', ok: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Only checked-in employees sharing a recent location are shown.',
                    style: TextStyle(color: FtTheme.slate700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FtCard(
              padding: EdgeInsets.zero,
              child: SizedBox(
                height: 380,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(FtTheme.cardRadius),
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _employees.isNotEmpty
                          ? LatLng(_employees.first.lat, _employees.first.lng)
                          : _emptyMapCenter,
                      initialZoom: _employees.isNotEmpty ? 12 : 5,
                      onMapReady: _onMapReady,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'app.fieldtrack.employee',
                      ),
                      MarkerLayer(
                        markers: _employees
                            .map(
                              (employee) => Marker(
                                point: LatLng(employee.lat, employee.lng),
                                width: 138,
                                height: 64,
                                alignment: Alignment.bottomCenter,
                                child: GestureDetector(
                                  onTap: () => _showEmployee(employee),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        constraints: const BoxConstraints(
                                          maxWidth: 132,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .surface,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Color(0x33000000),
                                              blurRadius: 5,
                                            ),
                                          ],
                                        ),
                                        child: Text(
                                          employee.employeeName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const FtAppIcon(
                                        Icons.location_on,
                                        color: FtTheme.emerald,
                                        size: 34,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                '© OpenStreetMap contributors',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12),
              ),
            ),
            if (_loading) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            if (!_loading && _error == null && _employees.isEmpty) ...[
              const SizedBox(height: 24),
              const Center(
                child: Text(
                  'No employees are sharing a recent location during an active shift.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: FtTheme.slate700),
                ),
              ),
            ],
            if (_employees.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Employees',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              ..._employees.map(
                (employee) => Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: FtCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      onTap: () => _showEmployee(employee),
                      leading: const CircleAvatar(
                        backgroundColor: FtTheme.emeraldSoft,
                        child: FtAppIcon(
                          Icons.person_pin_circle,
                          color: FtTheme.emeraldDark,
                        ),
                      ),
                      title: Text(employee.employeeName),
                      subtitle: Text(
                        '${employee.employeeCode} · ${employee.lat.toStringAsFixed(5)}, '
                        '${employee.lng.toStringAsFixed(5)} · '
                        '${_updatedAgo(employee.sharedAt)}',
                      ),
                      trailing: const FtAppIcon(Icons.chevron_right),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
