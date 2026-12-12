import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

import '../location/fieldtrack_gps.dart';

class ManageWorkSitesPage extends StatefulWidget {
  const ManageWorkSitesPage({super.key});

  @override
  State<ManageWorkSitesPage> createState() => _ManageWorkSitesPageState();
}

class _ManageWorkSitesPageState extends State<ManageWorkSitesPage> {
  final _repository = WorkSitesRepository();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  List<WorkSiteItem> _sites = [];
  List<EmployeeWorkSiteAssignment> _employees = [];
  String? _editingId;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _capturingLocation = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final sitesResult = await _repository.list();
    final employeesResult = await _repository.listEmployees();
    if (!mounted) return;

    String? error;
    sitesResult.when(
      ok: (sites) {
        _sites = sites;
      },
      err: (message) {
        error = message;
      },
    );
    employeesResult.when(
      ok: (employees) {
        _employees = employees;
      },
      err: (message) {
        error = error == null ? message : '$error\n$message';
      },
    );
    setState(() {
      _loading = false;
      _error = error;
    });
  }

  Future<void> _captureCurrentLocation() async {
    setState(() => _capturingLocation = true);
    try {
      final position = await getFieldTrackPosition();
      if (!mounted) return;
      setState(() {
        _latitude.text = position.latitude.toStringAsFixed(7);
        _longitude.text = position.longitude.toStringAsFixed(7);
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not capture site location: $e');
      }
    } finally {
      if (mounted) setState(() => _capturingLocation = false);
    }
  }

  Future<void> _saveSite() async {
    final name = _name.text.trim();
    final latitude = double.tryParse(_latitude.text.trim());
    final longitude = double.tryParse(_longitude.text.trim());
    if (name.isEmpty ||
        latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      setState(
          () => _error = 'Enter a site name and valid latitude/longitude.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await _repository.save(
      id: _editingId,
      name: name,
      address: _address.text,
      latitude: latitude,
      longitude: longitude,
    );
    if (!mounted) return;
    result.when(
      ok: (site) {
        setState(() {
          final index = _sites.indexWhere((item) => item.id == site.id);
          if (index == -1) {
            _sites = [..._sites, site]
              ..sort((a, b) => a.name.compareTo(b.name));
          } else {
            _sites[index] = site;
          }
          _editingId = null;
          _name.clear();
          _address.clear();
          _latitude.clear();
          _longitude.clear();
          _saving = false;
        });
      },
      err: (message) => setState(() {
        _saving = false;
        _error = message;
      }),
    );
  }

  void _editSite(WorkSiteItem site) {
    setState(() {
      _editingId = site.id;
      _name.text = site.name;
      _address.text = site.address;
      _latitude.text = site.latitude.toString();
      _longitude.text = site.longitude.toString();
      _error = null;
    });
  }

  Future<void> _assign(
    EmployeeWorkSiteAssignment employee,
    String? siteId,
  ) async {
    final result = await _repository.assignEmployee(
      employeeId: employee.id,
      workSiteId: siteId == null || siteId.isEmpty ? null : siteId,
    );
    if (!mounted) return;
    result.when(
      ok: (_) {
        setState(() {
          final index = _employees.indexWhere((item) => item.id == employee.id);
          if (index != -1) {
            _employees[index] = EmployeeWorkSiteAssignment(
              id: employee.id,
              name: employee.name,
              employeeCode: employee.employeeCode,
              workSiteId: siteId?.isEmpty == true ? null : siteId,
            );
          }
        });
      },
      err: (message) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(title: const Text('Worksites & assignments')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  FtCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _editingId == null ? 'Add worksite' : 'Edit worksite',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _name,
                          enabled: !_saving,
                          decoration:
                              const InputDecoration(labelText: 'Site name'),
                        ),
                        TextField(
                          controller: _address,
                          enabled: !_saving,
                          decoration:
                              const InputDecoration(labelText: 'Address'),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _latitude,
                                enabled: !_saving,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'^-?\d*\.?\d*$'),
                                  ),
                                ],
                                decoration: const InputDecoration(
                                    labelText: 'Latitude'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _longitude,
                                enabled: !_saving,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'^-?\d*\.?\d*$'),
                                  ),
                                ],
                                decoration: const InputDecoration(
                                    labelText: 'Longitude'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _capturingLocation
                              ? null
                              : _captureCurrentLocation,
                          icon: _capturingLocation
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const FtAppIcon(Icons.my_location),
                          label: const Text('Use current GPS location'),
                        ),
                        FilledButton(
                          onPressed: _saving ? null : _saveSite,
                          child: Text(
                            _saving
                                ? 'Saving…'
                                : _editingId == null
                                    ? 'Create worksite'
                                    : 'Save changes',
                          ),
                        ),
                        if (_editingId != null)
                          TextButton(
                            onPressed: _saving
                                ? null
                                : () => setState(() {
                                      _editingId = null;
                                      _name.clear();
                                      _address.clear();
                                      _latitude.clear();
                                      _longitude.clear();
                                    }),
                            child: const Text('Cancel edit'),
                          ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'Employee assignments',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (_sites.isEmpty)
                    const ListTile(
                      title:
                          Text('Create a worksite before assigning employees.'),
                    ),
                  ..._employees.map(
                    (employee) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FtCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              employee.name.isEmpty
                                  ? 'Employee'
                                  : employee.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              employee.employeeCode,
                              style: const TextStyle(color: FtTheme.slate700),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: employee.workSiteId ?? '',
                              decoration: const InputDecoration(
                                labelText: 'Worksite',
                                isDense: true,
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: '',
                                  child: Text('Unassigned'),
                                ),
                                ..._sites
                                    .where(
                                      (site) =>
                                          site.active ||
                                          site.id == employee.workSiteId,
                                    )
                                    .map(
                                      (site) => DropdownMenuItem(
                                        value: site.id,
                                        child: Text(
                                          site.active
                                              ? site.name
                                              : '${site.name} (inactive)',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                              ],
                              onChanged: (siteId) => _assign(employee, siteId),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Worksites',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (_sites.isEmpty)
                    const ListTile(title: Text('No worksites configured yet.')),
                  ..._sites.map(
                    (site) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FtCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          title: Text(
                            site.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${site.address.isEmpty ? 'No address' : site.address}\n'
                            '${site.latitude.toStringAsFixed(6)}, '
                            '${site.longitude.toStringAsFixed(6)} · 50 m radius',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            tooltip: 'Edit worksite',
                            onPressed: () => _editSite(site),
                            icon: const FtAppIcon(Icons.edit_outlined),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
