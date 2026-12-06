import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

import '../location/fieldtrack_gps.dart';
import 'place_geocoding_service.dart';

class AddVisitPage extends StatefulWidget {
  const AddVisitPage({
    super.key,
    required this.attendanceId,
    this.onOpenProfile,
  });

  final String attendanceId;
  final VoidCallback? onOpenProfile;

  @override
  State<AddVisitPage> createState() => _AddVisitPageState();
}

class _AddVisitPageState extends State<AddVisitPage> {
  final VisitsRepository _visits = VisitsRepository();
  final PlaceGeocodingService _geocoder = PlaceGeocodingService();
  final TextEditingController _fromQuery = TextEditingController();
  final TextEditingController _toQuery = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  List<DistributorItem> _customers = [];
  List<PlaceSuggestion> _fromSuggestions = [];
  List<PlaceSuggestion> _toSuggestions = [];
  DistributorItem? _customer;
  PlaceSuggestion? _fromPlace;
  PlaceSuggestion? _toPlace;
  String? _error;
  String? _fromSearchError;
  String? _toSearchError;
  bool _loading = true;
  bool _saving = false;
  bool _fromSearching = false;
  bool _toSearching = false;
  VisitItem? _visitToContinue;
  Timer? _fromDebounce;
  Timer? _toDebounce;
  int _fromRequest = 0;
  int _toRequest = 0;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  @override
  void dispose() {
    _fromDebounce?.cancel();
    _toDebounce?.cancel();
    _geocoder.close();
    _fromQuery.dispose();
    _toQuery.dispose();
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

  void _searchFrom(String query) {
    _fromDebounce?.cancel();
    final request = ++_fromRequest;
    final trimmed = query.trim();
    setState(() {
      _fromSuggestions = [];
      _fromSearchError = null;
      _fromSearching = trimmed.length >= 2;
      if (_fromPlace?.name != trimmed) _fromPlace = null;
    });
    if (trimmed.length < 2) return;
    _fromDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final suggestions = await _geocoder.search(trimmed);
        if (!mounted || request != _fromRequest) return;
        setState(() {
          _fromSuggestions = suggestions;
          _fromSearching = false;
        });
      } catch (error) {
        if (!mounted || request != _fromRequest) return;
        setState(() {
          _fromSearching = false;
          _fromSearchError = 'Place search failed: $error';
        });
      }
    });
  }

  void _searchTo(String query) {
    _toDebounce?.cancel();
    final request = ++_toRequest;
    final trimmed = query.trim();
    setState(() {
      _toSuggestions = [];
      _toSearchError = null;
      _toSearching = trimmed.length >= 2;
      if (_toPlace?.name != trimmed) _toPlace = null;
    });
    if (trimmed.length < 2) return;
    _toDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final suggestions = await _geocoder.search(trimmed);
        if (!mounted || request != _toRequest) return;
        setState(() {
          _toSuggestions = suggestions;
          _toSearching = false;
        });
      } catch (error) {
        if (!mounted || request != _toRequest) return;
        setState(() {
          _toSearching = false;
          _toSearchError = 'Place search failed: $error';
        });
      }
    });
  }

  void _selectFrom(PlaceSuggestion place) {
    _fromDebounce?.cancel();
    _fromRequest++;
    setState(() {
      _fromPlace = place;
      _fromQuery.text = place.name;
      _fromSuggestions = [];
      _fromSearching = false;
      _fromSearchError = null;
    });
  }

  void _selectTo(PlaceSuggestion place) {
    _toDebounce?.cancel();
    _toRequest++;
    setState(() {
      _toPlace = place;
      _toQuery.text = place.name;
      _toSuggestions = [];
      _toSearching = false;
      _toSearchError = null;
    });
  }

  Future<void> _save() async {
    final customer = _customer;
    final from = _fromPlace;
    final to = _toPlace;
    if (customer == null || from == null || to == null) {
      setState(() => _error = 'Choose a customer and select both places.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _visitToContinue = null;
    });

    try {
      final position = await getFieldTrackPosition();
      if (!mounted) return;
      final result = await _visits.startVisit(
        attendanceId: widget.attendanceId,
        distributorId: customer.id,
        distributorName: customer.name,
        lat: position.latitude,
        lng: position.longitude,
        fromPlaceName: from.name,
        fromPlaceAddress: from.address,
        fromPlaceLatitude: from.latitude,
        fromPlaceLongitude: from.longitude,
        toPlaceName: to.name,
        toPlaceAddress: to.address,
        toPlaceLatitude: to.latitude,
        toPlaceLongitude: to.longitude,
        remarks: _notes.text.trim(),
      );

      VisitItem? startedVisit;
      String? startError;
      result.when(
        ok: (visit) => startedVisit = visit,
        err: (message) => startError = message,
      );
      if (startError != null) throw StateError(startError!);
      if (startedVisit == null) {
        throw StateError('The visit was not returned after saving.');
      }

      final endResult = await _visits.checkOutVisit(
        visitId: startedVisit!.id,
        attendanceId: widget.attendanceId,
        lat: position.latitude,
        lng: position.longitude,
      );
      if (!mounted) return;

      VisitItem? completedVisit;
      String? endError;
      endResult.when(
        ok: (visit) => completedVisit = visit,
        err: (message) => endError = message,
      );
      if (endError != null) {
        setState(() {
          _visitToContinue = startedVisit;
          _error = 'Visit was saved but could not be completed: $endError';
        });
        return;
      }
      if (completedVisit == null) {
        throw StateError('The completed visit was not returned after saving.');
      }
      if (mounted) Navigator.of(context).pop(completedVisit);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _placeField({
    required String label,
    required TextEditingController controller,
    required List<PlaceSuggestion> suggestions,
    required bool searching,
    required String? searchError,
    required ValueChanged<String> onChanged,
    required ValueChanged<PlaceSuggestion> onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          enabled: !_saving,
          onChanged: onChanged,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.location_on_outlined),
          ),
        ),
        if (searching)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        if (suggestions.isNotEmpty)
          ...suggestions.map(
            (place) => ListTile(
              dense: true,
              title: Text(place.name),
              subtitle: Text(
                place.address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: _saving ? null : () => onSelected(place),
            ),
          ),
        if (searchError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              searchError,
              style: const TextStyle(color: Colors.deepOrange, fontSize: 12),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: const Text('Add Visit'),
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
              padding: const EdgeInsets.all(16),
              children: [
                FtCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<DistributorItem>(
                        initialValue: _customer,
                        items: _customers
                            .map(
                              (customer) => DropdownMenuItem(
                                value: customer,
                                child: Text(customer.name),
                              ),
                            )
                            .toList(),
                        onChanged: _saving
                            ? null
                            : (customer) =>
                                setState(() => _customer = customer),
                        decoration: const InputDecoration(
                          labelText: 'Customer',
                          prefixIcon: Icon(Icons.storefront_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _placeField(
                        label: 'From place',
                        controller: _fromQuery,
                        suggestions: _fromSuggestions,
                        searching: _fromSearching,
                        searchError: _fromSearchError,
                        onChanged: _searchFrom,
                        onSelected: _selectFrom,
                      ),
                      const SizedBox(height: 12),
                      _placeField(
                        label: 'To place',
                        controller: _toQuery,
                        suggestions: _toSuggestions,
                        searching: _toSearching,
                        searchError: _toSearchError,
                        onChanged: _searchTo,
                        onSelected: _selectTo,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _notes,
                        enabled: !_saving,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  FtCard(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.deepOrange),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Saving…' : 'Save visit'),
                ),
                if (_visitToContinue != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pop(_visitToContinue),
                    child: const Text('Continue active visit'),
                  ),
                ],
              ],
            ),
    );
  }
}
