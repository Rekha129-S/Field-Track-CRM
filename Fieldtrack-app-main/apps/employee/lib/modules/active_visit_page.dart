import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../location/fieldtrack_gps.dart';
import 'field_attachment_picker.dart';
import 'visit_route_map.dart';
import 'visit_completion_page.dart';

class ActiveVisitPage extends StatefulWidget {
  const ActiveVisitPage({
    super.key,
    required this.visit,
    this.onOpenProfile,
    this.onNavigate,
  });

  final VisitItem visit;
  final VoidCallback? onOpenProfile;
  final ValueChanged<int>? onNavigate;

  @override
  State<ActiveVisitPage> createState() => _ActiveVisitPageState();
}

class _ActiveVisitPageState extends State<ActiveVisitPage> {
  final VisitsRepository _visits = VisitsRepository();
  final LeadsRepository _leadsRepository = LeadsRepository();
  final TextEditingController _notes = TextEditingController();
  late VisitItem _visit = widget.visit;
  List<LeadItem> _leads = [];
  DistributorItem? _customer;
  LatLng? _currentLocation;
  String _visitType = 'Demo';
  String _purpose = 'Product Demo';
  String? _leadId;
  String? _error;
  String? _locationError;
  String? _leadError;
  String? _photoPath;
  List<String> _documentPaths = [];
  DateTime _now = DateTime.now();
  Timer? _clock;
  Timer? _noteSaveDebounce;
  Future<void>? _saveOperation;
  bool _loading = true;
  bool _saving = false;
  bool _busyAction = false;

  static const _visitTypes = [
    'Demo',
    'Sales',
    'Service',
    'Follow-up',
    'Collection',
    'Other',
  ];
  static const _purposes = [
    'Product Demo',
    'New Business',
    'Customer Support',
    'Payment Collection',
    'Follow-up Meeting',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _noteSaveDebounce?.cancel();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final visitResult = await _visits.getActiveVisit(widget.visit.id);
    final customersResult = await DistributorsRepository().listMine();
    final leadsResult = await _leadsRepository.list();
    if (!mounted) return;

    VisitItem? activeVisit;
    String? visitError;
    visitResult.when(
      ok: (visit) => activeVisit = visit,
      err: (message) => visitError = message,
    );

    List<DistributorItem> customers = [];
    String? customerError;
    customersResult.when(
      ok: (items) => customers = items,
      err: (message) => customerError = message,
    );

    List<LeadItem> leads = [];
    String? leadError;
    leadsResult.when(
      ok: (items) => leads = items,
      err: (message) => leadError = message,
    );

    setState(() {
      _loading = false;
      _leads = leads;
      _leadError = leadError;
      if (activeVisit != null) {
        _visit = activeVisit!;
        _visitType = _visit.visitType;
        _purpose = _visit.purpose.isEmpty ? 'Product Demo' : _visit.purpose;
        _leadId = _visit.leadId;
        _photoPath = _visit.sitePhotoPath;
        _documentPaths = List.of(_visit.documentPaths);
        _notes.text = _visit.remarks;
        for (final customer in customers) {
          if (customer.id == _visit.distributorId) {
            _customer = customer;
            break;
          }
        }
        if (customerError != null) {
          _error = 'Could not load customer details: $customerError';
        } else if (_customer == null) {
          _error = 'The customer linked to this visit is unavailable.';
        } else {
          _error = null;
        }
      } else {
        _error = visitError;
      }
    });
    unawaited(_refreshLocation());
  }

  Future<void> _refreshLocation({bool showMessage = false}) async {
    try {
      final position = await getFieldTrackPosition();
      if (!mounted) return;
      setState(() {
        _currentLocation = LatLng(position.latitude, position.longitude);
        _locationError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _locationError = '$error');
      if (showMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not refresh GPS location: $error')),
        );
      }
    }
  }

  Future<bool> _saveDetails() async {
    _noteSaveDebounce?.cancel();
    final pendingSave = _saveOperation;
    if (pendingSave != null) {
      await pendingSave;
      return _saveDetails();
    }

    final finished = Completer<void>();
    _saveOperation = finished.future;
    if (mounted) setState(() => _saving = true);
    var saved = false;
    try {
      final result = await _visits.updateActiveVisit(
        visitId: _visit.id,
        visitType: _visitType,
        purpose: _purpose,
        remarks: _notes.text,
        sitePhotoPath: _photoPath,
        leadId: _leadId,
        documentPaths: _documentPaths,
      );
      if (!mounted) return false;
      result.when(
        ok: (visit) {
          _visit = visit;
          _error = null;
          saved = true;
        },
        err: (message) => _error = message,
      );
      setState(() {});
      return saved;
    } finally {
      _saveOperation = null;
      finished.complete();
      if (mounted) setState(() => _saving = false);
    }
  }

  void _scheduleNotesSave() {
    _noteSaveDebounce?.cancel();
    _noteSaveDebounce = Timer(
      const Duration(milliseconds: 650),
      () => unawaited(_saveDetails()),
    );
  }

  LatLng? _validPoint(double? latitude, double? longitude) {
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

  LatLng? get _destinationPoint =>
      _validPoint(_visit.toPlaceLatitude, _visit.toPlaceLongitude) ??
      _validPoint(_customer?.latitude, _customer?.longitude);

  LatLng? get _visitPoint =>
      _currentLocation ??
      (_visit.checkInLat != null && _visit.checkInLng != null
          ? LatLng(_visit.checkInLat!, _visit.checkInLng!)
          : null);

  double? get _distanceMeters {
    final current = _currentLocation;
    final destination = _destinationPoint;
    if (current == null || destination == null) return null;
    return FtGeo.distanceMeters(
      current.latitude,
      current.longitude,
      destination.latitude,
      destination.longitude,
    );
  }

  String get _elapsedLabel {
    final startedAt = DateTime.tryParse(_visit.checkIn)?.toLocal();
    if (startedAt == null) return '--:--:--';
    final elapsed = _now.difference(startedAt);
    final safeElapsed = elapsed.isNegative ? Duration.zero : elapsed;
    final hours = safeElapsed.inHours.toString().padLeft(2, '0');
    final minutes = (safeElapsed.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (safeElapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  String get _startTimeLabel {
    final startedAt = DateTime.tryParse(_visit.checkIn)?.toLocal();
    if (startedAt == null) return 'Start time unavailable';
    final hour = startedAt.hour % 12 == 0 ? 12 : startedAt.hour % 12;
    final minute = startedAt.minute.toString().padLeft(2, '0');
    return 'Since $hour:$minute ${startedAt.hour < 12 ? 'AM' : 'PM'}';
  }

  String get _distanceLabel {
    final distance = _distanceMeters;
    if (distance == null) return 'GPS unavailable';
    if (distance < 1000) return '${distance.round()} m to destination';
    return '${(distance / 1000).toStringAsFixed(2)} km to destination';
  }

  Future<void> _capturePhoto() async {
    if (!await _saveDetails()) return;
    try {
      final photo = await captureFieldPhoto();
      if (!mounted || photo == null) return;
      final path = await uploadFieldPhoto(
        photo,
        folder: 'visits/${_visit.id}/photos',
      );
      if (!mounted) {
        await FtSupabase.client.storage
            .from('fieldtrack-attachments')
            .remove([path]);
        return;
      }
      final previousPath = _photoPath;
      setState(() => _photoPath = path);
      if (!await _saveDetails()) {
        setState(() => _photoPath = previousPath);
        await FtSupabase.client.storage
            .from('fieldtrack-attachments')
            .remove([path]);
        return;
      }
      if (previousPath != null && previousPath != path) {
        await FtSupabase.client.storage
            .from('fieldtrack-attachments')
            .remove([previousPath]);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Visit photo saved.')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not add visit photo: $error');
      }
    }
  }

  Future<void> _uploadDocuments() async {
    if (!await _saveDetails()) return;
    try {
      final selection = await FilePicker.pickFiles(
        type: FileType.any,
      );
      if (selection.isEmpty || !mounted) return;
      final userId = FtSupabase.user?.id;
      if (userId == null) throw StateError('Sign in before uploading files.');

      final uploadedPaths = <String>[];
      try {
        for (final file in selection) {
          final bytes = await file.readAsBytes();
          if (bytes.isEmpty) {
            throw StateError('Could not read ${file.name}. Select it again.');
          }
          if (bytes.length > 20 * 1024 * 1024) {
            throw StateError('${file.name} is larger than the 20 MB limit.');
          }
          final safeName = file.name.replaceAll(
            RegExp(r'[^A-Za-z0-9._-]'),
            '_',
          );
          final path = '$userId/visits/${_visit.id}/documents/'
              '${DateTime.now().microsecondsSinceEpoch}_$safeName';
          await FtSupabase.client.storage
              .from('fieldtrack-attachments')
              .uploadBinary(
                path,
                bytes,
                fileOptions: FileOptions(
                  contentType: _contentType(file.extension),
                  upsert: false,
                ),
              );
          uploadedPaths.add(path);
        }

        if (!mounted) {
          for (final path in uploadedPaths) {
            await FtSupabase.client.storage
                .from('fieldtrack-attachments')
                .remove([path]);
          }
          return;
        }
        setState(() => _documentPaths = [..._documentPaths, ...uploadedPaths]);
        if (!await _saveDetails()) {
          throw StateError(_error ?? 'Could not save uploaded document paths.');
        }
      } catch (error) {
        final cleanupErrors = <String>[];
        for (final path in uploadedPaths) {
          try {
            await FtSupabase.client.storage
                .from('fieldtrack-attachments')
                .remove([path]);
          } catch (cleanupError) {
            cleanupErrors.add('$cleanupError');
          }
        }
        if (mounted) {
          setState(() {
            _documentPaths.removeWhere(uploadedPaths.contains);
            _error = cleanupErrors.isEmpty
                ? 'Could not upload documents: $error'
                : 'Could not upload documents: $error. '
                    'Some uploaded files could not be cleaned up: '
                    '${cleanupErrors.join('; ')}';
          });
        }
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${uploadedPaths.length} document'
              '${uploadedPaths.length == 1 ? '' : 's'} saved to this visit.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not upload documents: $error');
      }
    }
  }

  String _contentType(String? extension) => switch (extension?.toLowerCase()) {
        'pdf' => 'application/pdf',
        'doc' => 'application/msword',
        'docx' =>
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'xls' => 'application/vnd.ms-excel',
        'xlsx' =>
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        _ => 'application/octet-stream',
      };

  Future<void> _updateLead() async {
    if (_leadError != null || _leads.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_leadError ?? 'No leads are available to update.'),
        ),
      );
      return;
    }
    var selectedLeadId =
        _leads.any((lead) => lead.id == _leadId) ? _leadId! : _leads.first.id;
    var selectedStatus = _leadStatusValue(
      _leads.firstWhere((lead) => lead.id == selectedLeadId).status,
    );
    final change = await showDialog<_LeadStatusChange>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Update lead'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedLeadId,
                decoration: const InputDecoration(labelText: 'Lead'),
                items: _leads
                    .map(
                      (lead) => DropdownMenuItem(
                        value: lead.id,
                        child: Text(
                          lead.companyName,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  updateDialog(() {
                    selectedLeadId = value;
                    selectedStatus = _leadStatusValue(
                      _leads.firstWhere((lead) => lead.id == value).status,
                    );
                  });
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedStatus,
                decoration: const InputDecoration(labelText: 'New status'),
                items: const [
                  DropdownMenuItem(value: 'new', child: Text('New')),
                  DropdownMenuItem(
                      value: 'contacted', child: Text('Contacted')),
                  DropdownMenuItem(
                      value: 'qualified', child: Text('Qualified')),
                  DropdownMenuItem(value: 'won', child: Text('Converted')),
                  DropdownMenuItem(value: 'lost', child: Text('Lost')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    updateDialog(() => selectedStatus = value);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(
                _LeadStatusChange(
                  leadId: selectedLeadId,
                  status: selectedStatus,
                ),
              ),
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
    if (change == null || !mounted) return;

    final previousLeadId = _leadId;
    setState(() => _leadId = change.leadId);
    if (!await _saveDetails()) {
      if (mounted) setState(() => _leadId = previousLeadId);
      return;
    }

    final result = await _leadsRepository.updateStatus(
      id: change.leadId,
      status: change.status,
    );
    LeadItem? updatedLead;
    String? updateError;
    result.when(
      ok: (lead) => updatedLead = lead,
      err: (message) => updateError = message,
    );
    if (!mounted) return;
    if (updateError != null) {
      setState(() => _error = updateError);
      return;
    }
    setState(() {
      _leads = _leads
          .map((lead) => lead.id == updatedLead!.id ? updatedLead! : lead)
          .toList();
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lead status and visit link saved.')),
      );
    }
  }

  Future<void> _addFollowUp() async {
    if (_leadError != null || _leads.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_leadError ?? 'No leads are available for follow-up.'),
        ),
      );
      return;
    }
    final draft = await showModalBottomSheet<_VisitFollowUpDraft>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _VisitFollowUpSheet(
        leads: _leads,
        initialLeadId: _leadId,
      ),
    );
    if (draft == null || !mounted) return;

    if (_leadId != draft.leadId) {
      setState(() => _leadId = draft.leadId);
      if (!await _saveDetails()) return;
    }
    final result = await _leadsRepository.addFollowUp(
      leadId: draft.leadId,
      activityType: draft.activityType,
      notes: draft.notes,
      nextFollowUpAt: draft.nextFollowUpAt,
    );
    String? error;
    result.when(ok: (_) {}, err: (message) => error = message);
    if (error != null) {
      if (mounted) setState(() => _error = error);
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Follow-up saved to the selected lead.')),
      );
    }
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _endVisit() async {
    if (_busyAction) return;
    _noteSaveDebounce?.cancel();
    setState(() => _busyAction = true);
    try {
      if (!await _saveDetails()) return;
      final position = await getFieldTrackPosition();
      if (!mounted) return;
      final current = LatLng(position.latitude, position.longitude);
      setState(() {
        _currentLocation = current;
        _locationError = null;
      });
      final result = await _visits.checkOutVisit(
        visitId: _visit.id,
        attendanceId: _visit.attendanceId,
        lat: position.latitude,
        lng: position.longitude,
        remarks: _notes.text.trim(),
      );
      if (!mounted) return;
      result.when(
        ok: (completedVisit) async {
          if (!mounted) return;
          await Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => VisitCompletionPage(
                visit: completedVisit,
                customer: _customer,
                onOpenProfile: widget.onOpenProfile,
                onNavigate: widget.onNavigate,
              ),
            ),
          );
          if (mounted) Navigator.of(context).pop(true);
        },
        err: (message) => setState(() => _error = message),
      );
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = _customer;
    final distance = _distanceMeters;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1768F2),
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'Back to visits',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(Icons.arrow_back_rounded),
        ),
        title: const Row(
          children: [
            FtAppIcon(Icons.location_on_rounded, size: 31),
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
                  children: [
                    _activeHeading(context),
                    const SizedBox(height: 14),
                    _customerCard(customer, distance),
                    const SizedBox(height: 12),
                    _mapCard(),
                    const SizedBox(height: 12),
                    _visitDetailsCard(),
                    const SizedBox(height: 12),
                    _notesCard(),
                    const SizedBox(height: 12),
                    _actionGrid(),
                    if (_photoPath != null || _documentPaths.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _attachmentsCard(),
                    ],
                    if (_locationError != null || _leadError != null) ...[
                      const SizedBox(height: 10),
                      _messageCard(
                        [
                          if (_locationError != null) 'GPS: $_locationError',
                          if (_leadError != null) 'Lead actions: $_leadError',
                        ].join('\n'),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      _messageCard(_error!),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 58,
                      child: OutlinedButton.icon(
                        onPressed: _busyAction || _saving ? null : _endVisit,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFCF123C),
                          side: const BorderSide(
                            color: Color(0xFFCF123C),
                            width: 1.6,
                          ),
                          backgroundColor:
                              Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFF3B202B)
                                  : const Color(0xFFFFF0F2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: _busyAction
                            ? const SizedBox.square(
                                dimension: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const FtAppIcon(Icons.stop_rounded),
                        label: Text(
                          _busyAction ? 'Ending visit…' : 'End Visit',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 600
          ? NavigationBar(
              selectedIndex: 2,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (index) {
                if (index == 2) return;
                final onNavigate = widget.onNavigate;
                if (onNavigate != null) {
                  onNavigate(index);
                } else if (index == 0) {
                  Navigator.of(context).maybePop();
                }
              },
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
                  icon: FtAppIcon(Icons.place_outlined),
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
            )
          : null,
    );
  }

  Widget _activeHeading(BuildContext context) {
    final startedAt = DateTime.tryParse(_visit.checkIn)?.toLocal();
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                color: Color(0x140B3278),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: const FtAppIcon(
            Icons.storefront_rounded,
            color: Color(0xFF123C91),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Active Visit',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: const Color(0xFF0D1D48),
                      fontWeight: FontWeight.w900,
                    ),
              ),
              Text(
                '${_visitType.isEmpty ? 'Client meeting' : _visitType} in progress',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF52658F),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFFDCE7FF),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            children: [
              const FtAppIcon(
                Icons.timer_outlined,
                color: Color(0xFF1646A1),
                size: 21,
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _elapsedLabel,
                    style: const TextStyle(
                      color: Color(0xFF102E77),
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    startedAt == null ? 'Active' : _startTimeLabel,
                    style: const TextStyle(
                      color: Color(0xFF263B67),
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _customerCard(DistributorItem? customer, double? distance) {
    final address = [
      customer?.address.trim() ?? '',
      customer?.city.trim() ?? '',
    ].where((part) => part.isNotEmpty).join(', ');
    return _panel(
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const FtAppIcon(
              Icons.apartment_rounded,
              size: 32,
              color: Color(0xFF168BC4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer?.name ?? _visit.distributorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF10204D),
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const FtAppIcon(
                      Icons.location_on_rounded,
                      size: 15,
                      color: Color(0xFF54709E),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        address.isEmpty
                            ? 'Customer address not recorded'
                            : address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF263750),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                if (customer?.mobile.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 3),
                  Text(
                    customer!.mobile,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F0FF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    child: Text(
                      distance == null
                          ? 'Distance unavailable'
                          : _distanceLabel,
                      style: const TextStyle(
                        color: Color(0xFF1350AE),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const FtAppIcon(Icons.chevron_right_rounded,
              color: Color(0xFF0D1D48)),
        ],
      ),
    );
  }

  Widget _mapCard() {
    final mapPoint = _visitPoint;
    final destinationPoint = _destinationPoint;
    final mapCenter = destinationPoint ?? mapPoint;
    if (mapCenter == null) {
      return _panel(
        child: const SizedBox(
          height: 180,
          child: Center(
            child: Text('GPS location is not available.'),
          ),
        ),
      );
    }
    final distance = _distanceMeters;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 205,
        child: Stack(
          children: [
            Positioned.fill(
              child: VisitRouteMap(
                center: mapCenter,
                from: mapPoint,
                to: destinationPoint,
                showDirectLineWhenRouteMissing: true,
              ),
            ),
            Positioned(
              left: 10,
              top: 10,
              child: _mapBadge(
                icon: Icons.my_location_rounded,
                label: distance == null ? 'GPS unavailable' : _distanceLabel,
                color: distance == null
                    ? const Color(0xFF64748B)
                    : const Color(0xFF1646A1),
              ),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: _mapBadge(
                icon: Icons.apartment_rounded,
                label: _visit.toPlaceName.isEmpty
                    ? 'Customer location'
                    : _visit.toPlaceName,
                color: const Color(0xFF1646A1),
              ),
            ),
            Positioned(
              right: 9,
              bottom: 9,
              child: IconButton.filled(
                tooltip: 'Refresh GPS',
                onPressed: () => _refreshLocation(showMessage: true),
                style: IconButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  foregroundColor: const Color(0xFF122D70),
                ),
                icon: const FtAppIcon(Icons.my_location_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(color: Color(0x170B3278), blurRadius: 8),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FtAppIcon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (label.startsWith('Within')) ...[
                const SizedBox(width: 4),
                FtAppIcon(Icons.check_circle_rounded, size: 15, color: color),
              ],
            ],
          ),
        ),
      );

  Widget _visitDetailsCard() => _panel(
        color: const Color(0xFFEAF1FF),
        child: Row(
          children: [
            Expanded(
              child: _visitDropdown(
                icon: Icons.business_center_rounded,
                label: 'Visit Type',
                value: _visitTypes.contains(_visitType) ? _visitType : 'Other',
                values: _visitTypes,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _visitType = value);
                  unawaited(_saveDetails());
                },
              ),
            ),
            Container(
              width: 1,
              height: 58,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: const Color(0xFFB7C7E4),
            ),
            Expanded(
              child: _visitDropdown(
                icon: Icons.subject_rounded,
                label: 'Purpose',
                value: _purposes.contains(_purpose) ? _purpose : 'Other',
                values: _purposes,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _purpose = value);
                  unawaited(_saveDetails());
                },
              ),
            ),
          ],
        ),
      );

  Widget _visitDropdown({
    required IconData icon,
    required String label,
    required String value,
    required List<String> values,
    required ValueChanged<String?> onChanged,
  }) =>
      Row(
        children: [
          FtAppIcon(icon, color: const Color(0xFF123E9C), size: 25),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF1E3971),
                    fontSize: 11,
                  ),
                ),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: value,
                    isExpanded: true,
                    isDense: true,
                    style: const TextStyle(
                      color: Color(0xFF1247A6),
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                    items: values
                        .map(
                          (option) => DropdownMenuItem(
                            value: option,
                            child: Text(
                              option,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: onChanged,
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _notesCard() => _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const FtAppIcon(
                  Icons.edit_note_rounded,
                  color: Color(0xFF1450B4),
                  size: 25,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Visit Notes',
                    style: TextStyle(
                      color: Color(0xFF10204D),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _saving ? 'Saving notes' : 'Save visit notes',
                  onPressed: _saving
                      ? null
                      : () async {
                          _noteSaveDebounce?.cancel();
                          if (await _saveDetails() && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Visit details saved.'),
                              ),
                            );
                          }
                        },
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const FtAppIcon(Icons.save_outlined),
                ),
              ],
            ),
            TextField(
              controller: _notes,
              enabled: !_loading,
              minLines: 2,
              maxLines: 4,
              onChanged: (_) => _scheduleNotesSave(),
              decoration: const InputDecoration(
                hintText: 'Add notes about this visit...',
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      );

  Widget _actionGrid() {
    final actions = [
      _VisitAction(
        label: 'Add Photo',
        icon: Icons.photo_camera_rounded,
        color: const Color(0xFF1768F2),
        onTap: () => _runAction(_capturePhoto),
      ),
      _VisitAction(
        label: 'Upload Docs',
        icon: Icons.description_rounded,
        color: const Color(0xFF7C22D7),
        onTap: () => _runAction(_uploadDocuments),
      ),
      _VisitAction(
        label: 'Add Follow-up',
        icon: Icons.person_add_alt_1_rounded,
        color: const Color(0xFF12A478),
        onTap: () => _runAction(_addFollowUp),
      ),
      _VisitAction(
        label: 'Update Lead',
        icon: Icons.check_circle_rounded,
        color: const Color(0xFFF19500),
        onTap: () => _runAction(_updateLead),
      ),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisExtent: 92,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final action = actions[index];
        return _VisitActionTile(
            action: action, enabled: !_busyAction && !_saving);
      },
    );
  }

  Widget _attachmentsCard() => _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Saved attachments',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            if (_photoPath != null)
              _attachmentLine(Icons.photo_outlined, 'Visit photo'),
            ..._documentPaths.map(
              (path) => _attachmentLine(
                Icons.description_outlined,
                Uri.decodeComponent(path.split('/').last),
              ),
            ),
          ],
        ),
      );

  Widget _attachmentLine(IconData icon, String name) => Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Row(
          children: [
            FtAppIcon(icon, size: 17, color: const Color(0xFF31568E)),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      );

  Widget _panel({
    required Widget child,
    Color color = Colors.white,
  }) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: const Color(0xFFDDE7F7)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C173C78),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: child,
      );

  Widget _messageCard(String message) => _panel(
        color: const Color(0xFFFFF1F2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FtAppIcon(
              Icons.error_outline_rounded,
              color: Color(0xFFBE123C),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Color(0xFF9F1239)),
              ),
            ),
          ],
        ),
      );
}

class _VisitAction {
  const _VisitAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Future<void> Function() onTap;
}

class _VisitActionTile extends StatelessWidget {
  const _VisitActionTile({required this.action, required this.enabled});

  final _VisitAction action;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: enabled ? action.onTap : null,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFDDE7F7)),
              boxShadow: const [
                BoxShadow(color: Color(0x0A173C78), blurRadius: 6),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FtAppIcon(action.icon, color: action.color, size: 24),
                const SizedBox(height: 5),
                Text(
                  action.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF122044),
                    fontSize: 9,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _LeadStatusChange {
  const _LeadStatusChange({required this.leadId, required this.status});

  final String leadId;
  final String status;
}

String _leadStatusValue(String status) =>
    status == 'converted' ? 'won' : status;

class _VisitFollowUpDraft {
  const _VisitFollowUpDraft({
    required this.leadId,
    required this.activityType,
    required this.notes,
    this.nextFollowUpAt,
  });

  final String leadId;
  final String activityType;
  final String notes;
  final DateTime? nextFollowUpAt;
}

class _VisitFollowUpSheet extends StatefulWidget {
  const _VisitFollowUpSheet({
    required this.leads,
    this.initialLeadId,
  });

  final List<LeadItem> leads;
  final String? initialLeadId;

  @override
  State<_VisitFollowUpSheet> createState() => _VisitFollowUpSheetState();
}

class _VisitFollowUpSheetState extends State<_VisitFollowUpSheet> {
  final _formKey = GlobalKey<FormState>();
  final _notes = TextEditingController();
  late String _leadId =
      widget.leads.any((lead) => lead.id == widget.initialLeadId)
          ? widget.initialLeadId!
          : widget.leads.first.id;
  String _activityType = 'meeting';
  DateTime? _nextFollowUpAt;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickNextFollowUp() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(DateTime.now()),
    );
    if (time == null || !mounted) return;
    setState(
      () => _nextFollowUpAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Add follow-up',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _leadId,
                  decoration: const InputDecoration(labelText: 'Lead'),
                  items: widget.leads
                      .map(
                        (lead) => DropdownMenuItem(
                          value: lead.id,
                          child: Text(
                            lead.companyName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _leadId = value);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _activityType,
                  decoration: const InputDecoration(labelText: 'Activity'),
                  items: const [
                    DropdownMenuItem(value: 'meeting', child: Text('Meeting')),
                    DropdownMenuItem(value: 'call', child: Text('Call')),
                    DropdownMenuItem(value: 'email', child: Text('Email')),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _activityType = value);
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _notes,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Follow-up notes',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter follow-up notes.'
                      : null,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickNextFollowUp,
                  icon: const FtAppIcon(Icons.event_available_outlined),
                  label: Text(
                    _nextFollowUpAt == null
                        ? 'Schedule next follow-up'
                        : 'Next: ${_nextFollowUpAt!.toLocal()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () {
                    if (!_formKey.currentState!.validate()) return;
                    Navigator.of(context).pop(
                      _VisitFollowUpDraft(
                        leadId: _leadId,
                        activityType: _activityType,
                        notes: _notes.text.trim(),
                        nextFollowUpAt: _nextFollowUpAt,
                      ),
                    );
                  },
                  child: const Text('Save follow-up'),
                ),
              ],
            ),
          ),
        ),
      );
}
