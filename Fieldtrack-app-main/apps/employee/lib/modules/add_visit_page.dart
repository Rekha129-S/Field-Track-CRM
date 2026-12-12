import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

import '../location/fieldtrack_gps.dart';
import 'place_geocoding_service.dart';
import 'premium_form_ui.dart';

class AddVisitPage extends StatefulWidget {
  const AddVisitPage({
    super.key,
    this.onOpenProfile,
  });

  final VoidCallback? onOpenProfile;

  @override
  State<AddVisitPage> createState() => _AddVisitPageState();
}

class _AddVisitPageState extends State<AddVisitPage> {
  final ScheduledVisitsRepository _schedules = ScheduledVisitsRepository();
  final DistributorsRepository _distributors = DistributorsRepository();
  final PlaceGeocodingService _geocoder = PlaceGeocodingService();
  final TextEditingController _locationQuery = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  List<DistributorItem> _customers = [];
  List<PlaceSuggestion> _locationSuggestions = [];
  DistributorItem? _customer;
  PlaceSuggestion? _location;
  DateTime _visitDate = DateTime.now().add(const Duration(hours: 1));
  TimeOfDay _visitTime = TimeOfDay.fromDateTime(
    DateTime.now().add(const Duration(hours: 1)),
  );
  String _purpose = 'Product Demo';
  String? _error;
  String? _locationSearchError;
  bool _loading = true;
  bool _saving = false;
  bool _locationSearching = false;
  bool _addingCustomer = false;
  Timer? _locationDebounce;
  int _locationRequest = 0;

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
    _loadCustomers();
  }

  @override
  void dispose() {
    _locationDebounce?.cancel();
    _geocoder.close();
    _locationQuery.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    final result = await DistributorsRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (customers) => setState(() {
        _customers = customers;
        _loading = false;
      }),
      err: (message) => setState(() {
        _loading = false;
        _error = message;
      }),
    );
  }

  void _searchLocation(String query) {
    _locationDebounce?.cancel();
    final request = ++_locationRequest;
    final trimmed = query.trim();
    setState(() {
      _locationSuggestions = [];
      _locationSearchError = null;
      _locationSearching = trimmed.length >= 2;
      if (_location?.name != trimmed) _location = null;
    });
    if (trimmed.length < 2) return;
    _locationDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final suggestions = await _geocoder.search(trimmed);
        if (!mounted || request != _locationRequest) return;
        setState(() {
          _locationSuggestions = suggestions;
          _locationSearching = false;
        });
      } catch (error) {
        if (!mounted || request != _locationRequest) return;
        setState(() {
          _locationSearching = false;
          _locationSearchError = 'Place search failed: $error';
        });
      }
    });
  }

  void _selectLocation(PlaceSuggestion place) {
    _locationDebounce?.cancel();
    _locationRequest++;
    setState(() {
      _location = place;
      _locationQuery.text = place.name;
      _locationSuggestions = [];
      _locationSearching = false;
      _locationSearchError = null;
    });
  }

  Future<void> _selectCurrentLocation() async {
    setState(() {
      _locationSearching = true;
      _locationSearchError = null;
      _error = null;
    });
    try {
      final position = await getFieldTrackPosition();
      if (!mounted) return;
      final place = await _geocoder.reverse(
        position.latitude,
        position.longitude,
      );
      if (!mounted) return;
      final selected = place ??
          PlaceSuggestion(
            name: 'Current Location',
            address: '${position.latitude.toStringAsFixed(6)}, '
                '${position.longitude.toStringAsFixed(6)}',
            latitude: position.latitude,
            longitude: position.longitude,
          );
      _selectLocation(selected);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationSearching = false;
        _error = 'Could not use current location: $error';
      });
    }
  }

  Future<void> _selectDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _visitDate.isBefore(today) ? today : _visitDate,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
    );
    if (selected == null || !mounted) return;
    setState(() => _visitDate = selected);
  }

  Future<void> _selectTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _visitTime,
    );
    if (selected == null || !mounted) return;
    setState(() => _visitTime = selected);
  }

  Future<void> _addCustomer() async {
    setState(() => _addingCustomer = true);
    final code = TextEditingController();
    final name = TextEditingController();
    final mobile = TextEditingController();
    final address = TextEditingController();
    final city = TextEditingController();
    var saving = false;
    String? dialogError;
    final createdCustomer = await showDialog<DistributorItem>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Add Customer'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: code,
                    decoration:
                        const InputDecoration(labelText: 'Customer code *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: name,
                    decoration:
                        const InputDecoration(labelText: 'Company name *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: mobile,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Mobile'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: address,
                    decoration: const InputDecoration(labelText: 'Address'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: city,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        dialogError!,
                        style: const TextStyle(
                          color: Color(0xFFB91C1C),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (code.text.trim().isEmpty ||
                          name.text.trim().isEmpty) {
                        updateDialog(
                          () => dialogError =
                              'Customer code and company name are required.',
                        );
                        return;
                      }
                      updateDialog(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        final position = await getFieldTrackPosition();
                        final result = await _distributors.create(
                          code: code.text,
                          name: name.text,
                          mobile: mobile.text,
                          address: address.text,
                          city: city.text,
                          latitude: position.latitude,
                          longitude: position.longitude,
                        );
                        if (!dialogContext.mounted) return;
                        result.when(
                          ok: (customer) =>
                              Navigator.pop(dialogContext, customer),
                          err: (message) => updateDialog(() {
                            saving = false;
                            dialogError = message;
                          }),
                        );
                      } catch (error) {
                        if (!dialogContext.mounted) return;
                        updateDialog(() {
                          saving = false;
                          dialogError =
                              'Could not get GPS for the new customer: $error';
                        });
                      }
                    },
              child: saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save Customer'),
            ),
          ],
        ),
      ),
    );
    code.dispose();
    name.dispose();
    mobile.dispose();
    address.dispose();
    city.dispose();
    if (!mounted) return;
    setState(() => _addingCustomer = false);
    if (createdCustomer == null) return;
    setState(() {
      _customers = [..._customers, createdCustomer]
        ..sort((first, second) => first.name.compareTo(second.name));
      _customer = createdCustomer;
    });
  }

  Future<void> _save() async {
    final customer = _customer;
    final location = _location;
    final scheduledAt = DateTime(
      _visitDate.year,
      _visitDate.month,
      _visitDate.day,
      _visitTime.hour,
      _visitTime.minute,
    );
    if (customer == null || location == null || _purpose.isEmpty) {
      setState(() => _error = 'Complete all required visit details.');
      return;
    }
    if (!scheduledAt.isAfter(DateTime.now())) {
      setState(() => _error = 'Choose a future visit date and time.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final result = await _schedules.create(
        distributorId: customer.id,
        distributorName: customer.name,
        scheduledAt: scheduledAt,
        locationName: location.name,
        locationAddress: location.address,
        locationLatitude: location.latitude,
        locationLongitude: location.longitude,
        purpose: _purpose,
        remarks: _notes.text.trim(),
      );
      if (!mounted) return;
      ScheduledVisitItem? schedule;
      String? saveError;
      result.when(
        ok: (visitSchedule) => schedule = visitSchedule,
        err: (message) => saveError = message,
      );
      if (saveError != null) {
        setState(() => _error = saveError);
        return;
      }
      if (schedule == null) {
        setState(() => _error = 'The saved visit schedule was not returned.');
        return;
      }
      Navigator.of(context).pop(schedule);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _locationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _locationQuery,
          enabled: !_saving,
          onChanged: _searchLocation,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Visit Location *',
            hintText: 'Search for a place',
            prefixIcon: const FtAppIcon(Icons.location_on_outlined),
            suffixIcon: IconButton(
              tooltip: 'Use current location',
              onPressed: _saving ? null : _selectCurrentLocation,
              icon: const FtAppIcon(Icons.my_location_rounded),
            ),
          ),
        ),
        if (_locationSearching)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        if (_locationSuggestions.isNotEmpty)
          ..._locationSuggestions.map(
            (place) => ListTile(
              dense: true,
              title: Text(place.name),
              subtitle: Text(
                place.address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: _saving ? null : () => _selectLocation(place),
            ),
          ),
        if (_locationSearchError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _locationSearchError!,
              style: const TextStyle(
                color: Color(0xFFB91C1C),
                fontSize: 12,
              ),
            ),
          ),
        if (_location != null)
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 3),
            child: Row(
              children: [
                const FtAppIcon(
                  Icons.check_circle_rounded,
                  size: 15,
                  color: Color(0xFF15803D),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    _location!.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PremiumFormTheme(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: premiumFormInk,
          iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
          actionsIconTheme: const IconThemeData(color: FtTheme.emeraldDark),
          title: const Text(
            'Add Visit',
            style: TextStyle(
              color: premiumFormInk,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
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
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                children: [
                  const VisitFlowHero(
                    title: 'Add Visit',
                    subtitle:
                        'Plan and schedule a customer visit with location and details.',
                    icon: Icons.event_available_rounded,
                  ),
                  const SizedBox(height: 12),
                  if (_error != null) ...[
                    PremiumFormError(message: _error!),
                    const SizedBox(height: 10),
                  ],
                  PremiumSectionCard(
                    title: 'Customer Details',
                    subtitle: 'Select or add the customer.',
                    icon: Icons.groups_2_rounded,
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<DistributorItem>(
                            initialValue: _customer,
                            isExpanded: true,
                            items: _customers
                                .map(
                                  (customer) => DropdownMenuItem(
                                    value: customer,
                                    child: Text(
                                      customer.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: _saving
                                ? null
                                : (customer) =>
                                    setState(() => _customer = customer),
                            decoration: const InputDecoration(
                              labelText: 'Select Customer *',
                              prefixIcon: FtAppIcon(Icons.storefront_rounded),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 48,
                          height: 52,
                          child: OutlinedButton(
                            onPressed: _saving || _addingCustomer
                                ? null
                                : _addCustomer,
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              side: const BorderSide(
                                color: Color(0xFFBCD2F4),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: _addingCustomer
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const FtAppIcon(
                                    Icons.add_rounded,
                                    color: premiumFormBlue,
                                    size: 25,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  PremiumSectionCard(
                    title: 'Visit Schedule',
                    subtitle: 'Choose the date and time for the visit.',
                    icon: Icons.event_available_rounded,
                    child: Row(
                      children: [
                        Expanded(
                          child: _ScheduleValueButton(
                            icon: Icons.calendar_month_outlined,
                            label: 'Visit Date *',
                            value: _formatVisitDate(_visitDate),
                            onPressed: _saving ? null : _selectDate,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ScheduleValueButton(
                            icon: Icons.access_time_rounded,
                            label: 'Visit Time *',
                            value: _visitTime.format(context),
                            onPressed: _saving ? null : _selectTime,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  PremiumSectionCard(
                    title: 'Visit Location',
                    subtitle:
                        'Choose the visit location (customer/site/place).',
                    icon: Icons.location_on_rounded,
                    badge: 'New',
                    child: _locationField(),
                  ),
                  const SizedBox(height: 10),
                  PremiumSectionCard(
                    title: 'Visit Information',
                    subtitle: 'Add purpose and notes.',
                    icon: Icons.track_changes_rounded,
                    child: Column(
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: _purpose,
                          isExpanded: true,
                          items: _purposes
                              .map(
                                (purpose) => DropdownMenuItem(
                                  value: purpose,
                                  child: Text(purpose),
                                ),
                              )
                              .toList(),
                          onChanged: _saving
                              ? null
                              : (purpose) => setState(
                                    () => _purpose = purpose ?? _purpose,
                                  ),
                          decoration: const InputDecoration(
                            labelText: 'Visit Purpose *',
                            prefixIcon:
                                FtAppIcon(Icons.assignment_turned_in_outlined),
                          ),
                        ),
                        const SizedBox(height: 9),
                        TextField(
                          controller: _notes,
                          enabled: !_saving,
                          minLines: 2,
                          maxLines: 3,
                          maxLength: 500,
                          decoration: const InputDecoration(
                            hintText: 'Enter visit notes (optional)...',
                            alignLabelWithHint: true,
                            prefixIcon: FtAppIcon(Icons.note_alt_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: _loading
            ? null
            : PremiumStickyAction(
                label: 'Save Visit',
                icon: Icons.save_rounded,
                onPressed: _saving ? null : _save,
                isLoading: _saving,
              ),
      ),
    );
  }
}

class _ScheduleValueButton extends StatelessWidget {
  const _ScheduleValueButton({
    required this.icon,
    required this.label,
    required this.value,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          side: const BorderSide(color: Color(0xFFD8E0EB)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        child: Row(
          children: [
            FtAppIcon(icon, size: 21, color: premiumFormBlue),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: premiumFormMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: premiumFormInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

String _formatVisitDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day.toString().padLeft(2, '0')} '
      '${months[date.month - 1]} ${date.year}';
}
