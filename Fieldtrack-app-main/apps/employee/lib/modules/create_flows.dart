import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../location/fieldtrack_gps.dart';
import 'field_attachment_picker.dart';
import 'place_geocoding_service.dart';
import 'place_route_service.dart';
import 'premium_form_ui.dart';
import 'visit_route_map.dart';

const _addCustomerOption = '__add_customer__';

// ---------------------------------------------------------------------------
// Shared presentation helpers for the create flows (layout / styling only).
// ---------------------------------------------------------------------------

/// Rounded inline error banner used across the create flows.
Widget _formErrorBanner(String message) => FtCard(
      accentColor: FtTheme.danger,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FtIconSurface(
            icon: Icons.error_outline_rounded,
            size: 36,
            iconSize: 18,
            color: FtTheme.danger,
            background: FtTheme.dangerSoft,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: FtTheme.slate900,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );

/// Full-width primary submit bar pinned to the bottom of a form.
Widget _formStickyBar({
  required BuildContext context,
  required String label,
  required IconData icon,
  required VoidCallback? onPressed,
  bool loading = false,
}) =>
    SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Color(0x1415233A),
              blurRadius: 12,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: FilledButton.icon(
          onPressed: loading ? null : onPressed,
          icon: loading
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : FtAppIcon(icon),
          label: Text(label),
        ),
      ),
    );

/// Small uppercase label stacked above a form field.
Widget _formLabeledField({
  required String label,
  bool required = false,
  required Widget field,
}) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FtFieldLabel(text: label, required: required),
        field,
      ],
    );

/// Lays two form sections side-by-side on wide screens, stacked on mobile.
class _ResponsiveTwoColumn extends StatelessWidget {
  const _ResponsiveTwoColumn({
    required this.left,
    required this.right,
    this.breakpoint = 700,
    this.gap = 12,
  });

  final Widget left;
  final Widget right;
  final double breakpoint;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < breakpoint) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, SizedBox(height: gap), right],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              SizedBox(width: gap),
              Expanded(child: right),
            ],
          );
        },
      );
}

/// Start a client visit against today's Present attendance (max 5).
class StartVisitPage extends StatefulWidget {
  const StartVisitPage({
    super.key,
    required this.attendanceId,
    this.scheduledVisit,
    this.onOpenProfile,
  });

  final String attendanceId;
  final ScheduledVisitItem? scheduledVisit;
  final VoidCallback? onOpenProfile;

  @override
  State<StartVisitPage> createState() => _StartVisitPageState();
}

class _StartVisitPageState extends State<StartVisitPage> {
  List<DistributorItem> _distributors = [];
  DistributorItem? _selected;
  final _remarks = TextEditingController();
  final _fromPlaceName = TextEditingController();
  final _fromPlaceAddress = TextEditingController();
  final _toPlaceName = TextEditingController();
  final _toPlaceAddress = TextEditingController();
  final _placeGeocodingService = PlaceGeocodingService();
  final _placeRouteService = PlaceRouteService();
  final List<PlaceSuggestion> _placeSuggestions = [];
  final List<PlaceSuggestion> _toPlaceSuggestions = [];
  bool _loading = true;
  bool _busy = false;
  bool _locationLoading = false;
  bool _placeSearching = false;
  bool _toPlaceSearching = false;
  bool _resolvingMapPlace = false;
  bool _selectingDestination = false;
  bool _selectingOrigin = false;
  String? _error;
  String? _locationError;
  String? _placeSearchError;
  String? _toPlaceSearchError;
  String? _roadRouteError;
  LatLng? _employeeLocation;
  LatLng? _fromPlaceLocation;
  LatLng? _toPlaceLocation;
  PlaceRoute? _roadRoute;
  bool _roadRouteLoading = false;
  XFile? _visitPhoto;
  Uint8List? _visitPhotoBytes;
  int _visitCount = 0;
  Timer? _placeSearchDebounce;
  Timer? _toPlaceSearchDebounce;
  int _placeSearchRequest = 0;
  int _toPlaceSearchRequest = 0;
  int _mapPlaceRequest = 0;
  int _roadRouteRequest = 0;
  String? _selectedFromPlaceName;
  String? _selectedToPlaceName;
  String _purpose = 'Product Demo';

  void _onFromPlaceQueryChanged(String query) {
    _mapPlaceRequest++;
    _placeSearchDebounce?.cancel();
    final request = ++_placeSearchRequest;
    final trimmed = query.trim();
    setState(() {
      _placeSuggestions.clear();
      _placeSearchError = null;
      _placeSearching = trimmed.length >= 3;
      _resolvingMapPlace = false;
      _invalidateRoadRoute();
      if (trimmed != _selectedFromPlaceName) {
        _selectedFromPlaceName = null;
        _fromPlaceLocation = null;
        _fromPlaceAddress.clear();
      }
    });
    if (trimmed.length < 3) return;
    _placeSearchDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final suggestions = await _placeGeocodingService.search(trimmed);
        if (!mounted || request != _placeSearchRequest) return;
        setState(() {
          _placeSuggestions
            ..clear()
            ..addAll(suggestions);
          _placeSearching = false;
        });
      } catch (error) {
        if (!mounted || request != _placeSearchRequest) return;
        setState(() {
          _placeSearching = false;
          _placeSearchError = 'Place suggestions are unavailable: $error';
        });
      }
    });
  }

  void _selectFromPlace(PlaceSuggestion place) {
    _mapPlaceRequest++;
    _placeSearchDebounce?.cancel();
    _placeSearchRequest++;
    setState(() {
      _fromPlaceName.text = place.name;
      _fromPlaceAddress.text = place.address;
      _fromPlaceLocation = LatLng(place.latitude, place.longitude);
      _selectedFromPlaceName = place.name;
      _placeSuggestions.clear();
      _placeSearching = false;
      _placeSearchError = null;
      _selectingOrigin = false;
      _resolvingMapPlace = false;
    });
    _refreshRoadRoute();
  }

  void _onToPlaceQueryChanged(String query) {
    _mapPlaceRequest++;
    _toPlaceSearchDebounce?.cancel();
    final request = ++_toPlaceSearchRequest;
    final trimmed = query.trim();
    setState(() {
      _toPlaceSuggestions.clear();
      _toPlaceSearchError = null;
      _toPlaceSearching = trimmed.length >= 2;
      _resolvingMapPlace = false;
      _invalidateRoadRoute();
      if (trimmed != _selectedToPlaceName) {
        _selectedToPlaceName = null;
        _toPlaceLocation = null;
        _toPlaceAddress.clear();
      }
    });
    if (trimmed.length < 2) return;
    _toPlaceSearchDebounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final suggestions = await _placeGeocodingService.search(trimmed);
        if (!mounted || request != _toPlaceSearchRequest) return;
        setState(() {
          _toPlaceSuggestions
            ..clear()
            ..addAll(suggestions);
          _toPlaceSearching = false;
        });
      } catch (error) {
        if (!mounted || request != _toPlaceSearchRequest) return;
        setState(() {
          _toPlaceSearching = false;
          _toPlaceSearchError = 'Place suggestions are unavailable: $error';
        });
      }
    });
  }

  void _selectToPlace(PlaceSuggestion place) {
    _mapPlaceRequest++;
    _toPlaceSearchDebounce?.cancel();
    _toPlaceSearchRequest++;
    setState(() {
      _toPlaceName.text = place.name;
      _toPlaceAddress.text = place.address;
      _toPlaceLocation = LatLng(place.latitude, place.longitude);
      _selectedToPlaceName = place.name;
      _toPlaceSuggestions.clear();
      _toPlaceSearching = false;
      _toPlaceSearchError = null;
      _selectingDestination = false;
      _resolvingMapPlace = false;
      if (_showAdd) {
        _address.text = place.address;
        _latitude.text = place.latitude.toStringAsFixed(7);
        _longitude.text = place.longitude.toStringAsFixed(7);
      }
    });
    _refreshRoadRoute();
  }

  Future<void> _reverseGeocodeToPlace(
    LatLng point, {
    required int request,
  }) async {
    try {
      final place = await _placeGeocodingService.reverse(
        point.latitude,
        point.longitude,
      );
      if (!mounted || request != _mapPlaceRequest) return;
      setState(() {
        if (place != null) {
          _toPlaceName.text = place.name;
          _toPlaceAddress.text = place.address;
          _selectedToPlaceName = place.name;
          if (_showAdd) {
            _address.text = place.address;
          }
        } else {
          _toPlaceSearchError = 'No address was found for this map pin.';
        }
        _resolvingMapPlace = false;
      });
    } catch (error) {
      if (!mounted || request != _mapPlaceRequest) return;
      setState(() {
        _toPlaceSearchError = 'Could not look up this map pin: $error';
        _resolvingMapPlace = false;
      });
    }
  }

  Future<void> _selectFromMapPoint(LatLng point) async {
    final request = ++_mapPlaceRequest;
    _placeSearchDebounce?.cancel();
    _placeSearchRequest++;
    setState(() {
      _selectingOrigin = false;
      _resolvingMapPlace = true;
      _placeSuggestions.clear();
      _placeSearching = false;
      _placeSearchError = null;
      _fromPlaceLocation = point;
      _fromPlaceName.text = 'Map pin';
      _fromPlaceAddress.text = '${point.latitude.toStringAsFixed(7)}, '
          '${point.longitude.toStringAsFixed(7)}';
      _selectedFromPlaceName = 'Map pin';
    });
    _refreshRoadRoute();
    try {
      final place = await _placeGeocodingService.reverse(
        point.latitude,
        point.longitude,
      );
      if (!mounted || request != _mapPlaceRequest) return;
      setState(() {
        if (place != null) {
          _fromPlaceName.text = place.name;
          _fromPlaceAddress.text = place.address;
          _selectedFromPlaceName = place.name;
        } else {
          _placeSearchError = 'No address was found for this map pin.';
        }
        _resolvingMapPlace = false;
      });
    } catch (error) {
      if (!mounted || request != _mapPlaceRequest) return;
      setState(() {
        _placeSearchError = 'Could not look up this map pin: $error';
        _resolvingMapPlace = false;
      });
    }
  }

  Future<void> _onMapPointSelected(LatLng point) async {
    if (_selectingOrigin) {
      await _selectFromMapPoint(point);
    } else {
      await _onDestinationSelected(point);
    }
  }

  // Quick-add distributor fields
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  bool _showAdd = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final dist = await DistributorsRepository().listMine();
    final count =
        await VisitsRepository().countForAttendance(widget.attendanceId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      dist.when(
        ok: (d) {
          _distributors = d;
          final schedule = widget.scheduledVisit;
          if (schedule == null) return;
          for (final distributor in d) {
            if (distributor.id == schedule.distributorId) {
              _selected = distributor;
              break;
            }
          }
          _toPlaceName.text = schedule.locationName;
          _toPlaceAddress.text = schedule.locationAddress;
          _toPlaceLocation = LatLng(
            schedule.locationLatitude,
            schedule.locationLongitude,
          );
          _selectedToPlaceName = schedule.locationName;
          _purpose = schedule.purpose;
          _remarks.text = schedule.remarks;
        },
        err: (m) => _error = m,
      );
      count.when(ok: (c) => _visitCount = c, err: (_) {});
    });
    await _refreshEmployeeLocation(silent: true);
  }

  LatLng? _pointFromCoordinates(double? latitude, double? longitude) {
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

  void _invalidateRoadRoute() {
    _roadRouteRequest++;
    _roadRoute = null;
    _roadRouteError = null;
    _roadRouteLoading = false;
  }

  void _refreshRoadRoute() {
    final request = ++_roadRouteRequest;
    final from = _fromPlaceLocation ?? _employeeLocation;
    final to = _toPlaceLocation;
    if (from == null || to == null) {
      setState(() {
        _roadRoute = null;
        _roadRouteError = null;
        _roadRouteLoading = false;
      });
      return;
    }

    setState(() {
      _roadRoute = null;
      _roadRouteError = null;
      _roadRouteLoading = true;
    });
    unawaited(_loadRoadRoute(from, to, request));
  }

  Future<void> _loadRoadRoute(
    LatLng from,
    LatLng to,
    int request,
  ) async {
    try {
      final route = await _placeRouteService.route(from: from, to: to);
      if (!mounted || request != _roadRouteRequest) return;
      setState(() {
        _roadRoute = route;
        _roadRouteLoading = false;
      });
    } catch (error) {
      if (!mounted || request != _roadRouteRequest) return;
      setState(() {
        _roadRoute = null;
        _roadRouteError = error.toString();
        _roadRouteLoading = false;
      });
    }
  }

  Future<void> _refreshEmployeeLocation({bool silent = false}) async {
    setState(() {
      _locationLoading = true;
      _locationError = null;
    });
    try {
      final position = await getFieldTrackPosition();
      if (!mounted) return;
      setState(() {
        _employeeLocation = LatLng(position.latitude, position.longitude);
        _locationLoading = false;
      });
      _refreshRoadRoute();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationLoading = false;
        _locationError = error.toString();
      });
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not refresh live location: $error')),
        );
      }
    }
  }

  Future<void> _openRouteMap({
    bool chooseOrigin = false,
    bool chooseDestination = false,
  }) async {
    if (chooseOrigin || chooseDestination) {
      FocusScope.of(context).unfocus();
      setState(() {
        _selectingOrigin = chooseOrigin;
        _selectingDestination = chooseDestination;
      });
    }

    var center = _fromPlaceLocation ?? _employeeLocation ?? _toPlaceLocation;
    if (center == null) {
      await _refreshEmployeeLocation(silent: true);
      center = _employeeLocation ?? _toPlaceLocation;
    }
    if (!mounted) return;
    if (center == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A location is needed to open the map.')),
      );
      return;
    }
    final mapCenter = center;

    final selecting = _selectingOrigin || _selectingDestination;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .78,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        chooseOrigin
                            ? 'Choose From Place'
                            : chooseDestination
                                ? 'Choose Visit Location'
                                : 'Visit Route Map',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Visit photo and notes',
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        unawaited(_openVisitDetails());
                      },
                      icon: const FtAppIcon(Icons.edit_note_rounded),
                    ),
                    IconButton(
                      tooltip: 'Close map',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const FtAppIcon(Icons.close_rounded),
                    ),
                  ],
                ),
                if (selecting)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Tap the map to set this place.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: VisitRouteMap(
                      center: mapCenter,
                      from: _fromPlaceLocation ?? _employeeLocation,
                      to: _toPlaceLocation,
                      routePoints: _roadRoute?.points,
                      selectingDestination: selecting,
                      onDestinationSelected: (point) {
                        Navigator.of(sheetContext).pop();
                        unawaited(_onMapPointSelected(point));
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (_selectingOrigin || _selectingDestination) {
      setState(() {
        _selectingOrigin = false;
        _selectingDestination = false;
      });
    }
  }

  Future<void> _openVisitDetails() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            16,
            18,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 18,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                'Visit photo and notes',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              if (_visitPhotoBytes case final bytes?) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(bytes, height: 170, fit: BoxFit.cover),
                ),
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _visitPhoto = null;
                            _visitPhotoBytes = null;
                          }),
                  icon: const FtAppIcon(Icons.delete_outline_rounded),
                  label: const Text('Remove visit photo'),
                ),
              ] else
                OutlinedButton.icon(
                  onPressed: _busy ? null : _captureVisitPhoto,
                  icon: const FtAppIcon(Icons.add_a_photo_outlined),
                  label: const Text('Add a visit photo (optional)'),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _remarks,
                enabled: !_busy,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Visit notes (optional)',
                  alignLabelWithHint: true,
                  prefixIcon: FtAppIcon(Icons.notes_outlined),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onDestinationSelected(LatLng point) async {
    final request = ++_mapPlaceRequest;
    _toPlaceSearchDebounce?.cancel();
    _toPlaceSearchRequest++;
    setState(() {
      if (_showAdd) {
        _latitude.text = point.latitude.toStringAsFixed(7);
        _longitude.text = point.longitude.toStringAsFixed(7);
      }
      _toPlaceName.text = 'Map pin';
      _toPlaceAddress.text = '${point.latitude.toStringAsFixed(7)}, '
          '${point.longitude.toStringAsFixed(7)}';
      _toPlaceLocation = point;
      _selectedToPlaceName = 'Map pin';
      _toPlaceSuggestions.clear();
      _toPlaceSearchError = null;
      _toPlaceSearching = false;
      _resolvingMapPlace = true;
      _selectingDestination = false;
    });
    _refreshRoadRoute();
    await _reverseGeocodeToPlace(point, request: request);
  }

  String _placeLabelFor(DistributorItem distributor) {
    if (distributor.address.trim().isNotEmpty) {
      return distributor.address.trim();
    }
    if (distributor.city.trim().isNotEmpty) return distributor.city.trim();
    return distributor.name;
  }

  void _setToPlaceFromDistributor(DistributorItem? distributor) {
    _mapPlaceRequest++;
    _toPlaceSuggestions.clear();
    _toPlaceSearchError = null;
    _toPlaceSearching = false;
    _resolvingMapPlace = false;
    _toPlaceSearchDebounce?.cancel();
    _toPlaceSearchRequest++;
    if (distributor == null) {
      _toPlaceName.clear();
      _toPlaceAddress.clear();
      _toPlaceLocation = null;
      _selectedToPlaceName = null;
      return;
    }

    final label = _placeLabelFor(distributor);
    final address = [
      distributor.address.trim(),
      distributor.city.trim(),
    ].where((part) => part.isNotEmpty).join(', ');
    _toPlaceName.text = label;
    _toPlaceAddress.text = address.isNotEmpty
        ? address
        : (distributor.latitude != null && distributor.longitude != null
            ? '${distributor.latitude}, ${distributor.longitude}'
            : '');
    _toPlaceLocation = _pointFromCoordinates(
      distributor.latitude,
      distributor.longitude,
    );
    _selectedToPlaceName = label;
  }

  Future<void> _captureVisitPhoto() async {
    try {
      final photo = await captureFieldPhoto();
      if (!mounted || photo == null) return;
      final bytes = await photo.readAsBytes();
      if (bytes.isEmpty) throw StateError('The captured photo is empty.');
      setState(() {
        _visitPhoto = photo;
        _visitPhotoBytes = bytes;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not capture visit photo: $error');
      }
    }
  }

  Future<void> _addDistributor() async {
    final latitude = double.tryParse(_latitude.text.trim());
    final longitude = double.tryParse(_longitude.text.trim());
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      setState(() {
        _error = 'A valid client latitude and longitude are required.';
      });
      return;
    }
    setState(() => _busy = true);
    final r = await DistributorsRepository().create(
      code: _code.text,
      name: _name.text,
      mobile: _mobile.text,
      address: _address.text,
      city: _city.text,
      latitude: latitude,
      longitude: longitude,
    );
    if (!mounted) return;
    r.when(
      ok: (d) {
        setState(() {
          _distributors = [..._distributors, d]
            ..sort((a, b) => a.name.compareTo(b.name));
          _selected = d;
          _setToPlaceFromDistributor(d);
          _showAdd = false;
          _busy = false;
          _error = null;
        });
        _refreshRoadRoute();
      },
      err: (m) => setState(() {
        _busy = false;
        _error = m;
      }),
    );
  }

  Future<void> _start() async {
    final d = _selected;
    if (d == null) {
      setState(() => _error = 'Select a client');
      return;
    }
    if (_visitCount >= FtConstants.maxVisitsPerDay) {
      setState(() => _error = 'Daily visit limit reached (max 5).');
      return;
    }
    final fromPlace = _fromPlaceLocation;
    if (fromPlace != null &&
        (_fromPlaceAddress.text.trim().isEmpty ||
            _fromPlaceName.text.trim().isEmpty)) {
      setState(() {
        _error = 'Choose a valid From place or use the current GPS location.';
      });
      return;
    }
    final toPlace = _toPlaceLocation;
    if (toPlace == null) {
      setState(() {
        _error = 'Search for a To place or choose one on the map.';
      });
      return;
    }
    if (_toPlaceName.text.trim().isEmpty) {
      setState(() {
        _error = 'Enter a To place name.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pos = await getFieldTrackPosition();
      final origin = fromPlace ?? LatLng(pos.latitude, pos.longitude);
      final originName = _fromPlaceName.text.trim().isEmpty
          ? 'Current Location'
          : _fromPlaceName.text.trim();
      final originAddress = _fromPlaceAddress.text.trim().isEmpty
          ? '${pos.latitude.toStringAsFixed(7)}, '
              '${pos.longitude.toStringAsFixed(7)}'
          : _fromPlaceAddress.text.trim();
      final photoPath = _visitPhoto == null
          ? null
          : await uploadFieldPhoto(_visitPhoto!, folder: 'visits');
      final schedule = widget.scheduledVisit;
      final r = schedule == null
          ? await VisitsRepository().startVisit(
              attendanceId: widget.attendanceId,
              distributorId: d.id,
              distributorName: d.name,
              fromPlaceName: originName,
              fromPlaceAddress: originAddress,
              fromPlaceLatitude: origin.latitude,
              fromPlaceLongitude: origin.longitude,
              toPlaceName: _toPlaceName.text.trim(),
              toPlaceAddress: _toPlaceAddress.text.trim(),
              toPlaceLatitude: toPlace.latitude,
              toPlaceLongitude: toPlace.longitude,
              lat: pos.latitude,
              lng: pos.longitude,
              purpose: _purpose,
              remarks: _remarks.text.trim(),
              sitePhotoPath: photoPath,
            )
          : await ScheduledVisitsRepository().start(
              schedule: schedule,
              attendanceId: widget.attendanceId,
              checkInLatitude: pos.latitude,
              checkInLongitude: pos.longitude,
              fromPlaceName: originName,
              fromPlaceAddress: originAddress,
              fromPlaceLatitude: origin.latitude,
              fromPlaceLongitude: origin.longitude,
              sitePhotoPath: photoPath,
            );
      if (!mounted) {
        if (photoPath != null) {
          await FtSupabase.client.storage
              .from('fieldtrack-attachments')
              .remove([photoPath]);
        }
        return;
      }
      String? startError;
      VisitItem? startedVisit;
      r.when(
        ok: (visit) => startedVisit = visit,
        err: (message) => startError = message,
      );
      if (startError != null) {
        if (photoPath != null) {
          try {
            await FtSupabase.client.storage
                .from('fieldtrack-attachments')
                .remove([photoPath]);
          } catch (cleanupError) {
            throw StateError(
              '$startError. Visit photo cleanup also failed: $cleanupError',
            );
          }
        }
        throw StateError(startError!);
      }
      if (startedVisit == null) {
        throw StateError('The server did not return the saved visit record.');
      }
      if (mounted) Navigator.of(context).pop(startedVisit);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    _placeSearchDebounce?.cancel();
    _toPlaceSearchDebounce?.cancel();
    _placeGeocodingService.close();
    _placeRouteService.close();
    _remarks.dispose();
    _fromPlaceName.dispose();
    _fromPlaceAddress.dispose();
    _toPlaceName.dispose();
    _toPlaceAddress.dispose();
    _code.dispose();
    _name.dispose();
    _mobile.dispose();
    _address.dispose();
    _city.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  Widget _visitPlaceField({required bool origin}) {
    final controller = origin ? _fromPlaceName : _toPlaceName;
    final suggestions = origin ? _placeSuggestions : _toPlaceSuggestions;
    final searching = origin ? _placeSearching : _toPlaceSearching;
    final searchError = origin ? _placeSearchError : _toPlaceSearchError;
    final address = origin ? _fromPlaceAddress.text : _toPlaceAddress.text;
    final accent = origin ? FtTheme.success : FtTheme.danger;
    final tint = origin ? FtTheme.successSoft : FtTheme.dangerSoft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(FtTheme.controlRadius),
            border: Border.all(color: FtTheme.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                margin: const EdgeInsets.only(left: 6),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: FtAppIcon(Icons.location_on_rounded,
                    color: accent, size: 21),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !_busy,
                  onChanged: origin
                      ? _onFromPlaceQueryChanged
                      : _onToPlaceQueryChanged,
                  onTap: () {
                    controller.selection = TextSelection(
                      baseOffset: 0,
                      extentOffset: controller.text.length,
                    );
                  },
                  textCapitalization: TextCapitalization.words,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: origin
                        ? 'From Place (Current/Optional)'
                        : 'To Place (Visit Location) *',
                    hintStyle: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 26,
                color: FtTheme.border,
              ),
              IconButton(
                tooltip: origin
                    ? 'Choose starting place on map'
                    : 'Choose visit location on map',
                visualDensity: VisualDensity.compact,
                onPressed: _busy
                    ? null
                    : () => _openRouteMap(
                          chooseOrigin: origin,
                          chooseDestination: !origin,
                        ),
                icon: FtAppIcon(
                  origin ? Icons.my_location_rounded : Icons.map_outlined,
                  color: FtTheme.emerald,
                  size: 22,
                ),
              ),
              const SizedBox(width: 3),
            ],
          ),
        ),
        if (searching)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        if (suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4, bottom: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border.all(color: FtTheme.border),
              borderRadius: BorderRadius.circular(FtTheme.controlRadius),
            ),
            child: Column(
              children: suggestions
                  .map(
                    (place) => ListTile(
                      dense: true,
                      leading: const FtAppIcon(
                        Icons.location_on_outlined,
                        color: FtTheme.emerald,
                      ),
                      title: Text(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        place.address,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: origin
                          ? () => _selectFromPlace(place)
                          : () => _selectToPlace(place),
                    ),
                  )
                  .toList(),
            ),
          ),
        if (searchError != null)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              searchError,
              style: const TextStyle(
                color: FtTheme.danger,
                fontSize: 12,
              ),
            ),
          ),
        if (address.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ),
      ],
    );
  }

  Widget _addClientFields() {
    if (!_showAdd) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 24),
        const FtSectionHeading(
          title: 'New customer details',
          subtitle: 'Add a new client to your field list.',
        ),
        const SizedBox(height: 12),
        _formLabeledField(
          label: 'Customer code',
          field: TextField(
            controller: _code,
            decoration: const InputDecoration(
              hintText: 'Customer code',
              prefixIcon: FtAppIcon(Icons.tag_outlined),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _formLabeledField(
          label: 'Customer name',
          field: TextField(
            controller: _name,
            decoration: const InputDecoration(
              hintText: 'Customer name',
              prefixIcon: FtAppIcon(Icons.business_outlined),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _formLabeledField(
          label: 'Mobile',
          field: TextField(
            controller: _mobile,
            decoration: const InputDecoration(
              hintText: 'Mobile',
              prefixIcon: FtAppIcon(Icons.phone_outlined),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _formLabeledField(
          label: 'Address',
          field: TextField(
            controller: _address,
            decoration: const InputDecoration(
              hintText: 'Address',
              prefixIcon: FtAppIcon(Icons.place_outlined),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _formLabeledField(
          label: 'City',
          field: TextField(
            controller: _city,
            decoration: const InputDecoration(
              hintText: 'City',
              prefixIcon: FtAppIcon(Icons.location_city_outlined),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _formLabeledField(
                label: 'Latitude',
                field: TextField(
                  controller: _latitude,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(hintText: 'Latitude'),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _formLabeledField(
                label: 'Longitude',
                field: TextField(
                  controller: _longitude,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(hintText: 'Longitude'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed:
                _busy ? null : () => _openRouteMap(chooseDestination: true),
            icon: const FtAppIcon(Icons.map_outlined),
            label: const Text('Choose customer pin on map'),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _addDistributor,
            icon: const FtAppIcon(Icons.person_add_alt_1_rounded),
            label: const Text('Save customer'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final routeOrigin = _fromPlaceLocation ?? _employeeLocation;
    final routeDestination = _toPlaceLocation;
    final hasGps = _employeeLocation != null;

    return Scaffold(
      backgroundColor: FtTheme.page,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: FtTheme.navy,
        iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        actionsIconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        title: Text(
          'Start Visit',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w800,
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                const FtHeroCard(
                  eyebrow: 'Field visit',
                  title: 'Start Visit',
                  subtitle:
                      'Begin a customer visit now and record your journey.',
                  trailing: FtIconSurface(
                    icon: Icons.play_arrow_rounded,
                    size: 46,
                    iconSize: 26,
                    color: Colors.white,
                    background: Color(0x33FFFFFF),
                    radius: 14,
                  ),
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  _formErrorBanner(_error!),
                  const SizedBox(height: 12),
                ],
                _ResponsiveTwoColumn(
                  left: FtSectionCard(
                    title: 'Customer Details',
                    subtitle: 'Choose the customer you are visiting now.',
                    icon: Icons.storefront_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const FtFieldLabel(
                          text: 'Select Customer',
                          required: true,
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _selected?.id,
                          isExpanded: true,
                          items: [
                            ..._distributors.map(
                              (distributor) => DropdownMenuItem(
                                value: distributor.id,
                                child: Text(
                                  '${distributor.name} (${distributor.code})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const DropdownMenuItem(
                              value: _addCustomerOption,
                              child: Row(
                                children: [
                                  FtAppIcon(
                                    Icons.person_add_alt_1_rounded,
                                    size: 19,
                                  ),
                                  SizedBox(width: 8),
                                  Text('Add a customer'),
                                ],
                              ),
                            ),
                          ],
                          onChanged: _busy
                              ? null
                              : (id) {
                                  if (id == _addCustomerOption) {
                                    setState(() => _showAdd = true);
                                    return;
                                  }
                                  DistributorItem? distributor;
                                  for (final item in _distributors) {
                                    if (item.id == id) {
                                      distributor = item;
                                      break;
                                    }
                                  }
                                  setState(() {
                                    _selected = distributor;
                                    _setToPlaceFromDistributor(distributor);
                                  });
                                  _refreshRoadRoute();
                                },
                          decoration: const InputDecoration(
                            hintText: 'Select customer',
                            prefixIcon: FtAppIcon(Icons.storefront_outlined),
                          ),
                        ),
                        _addClientFields(),
                      ],
                    ),
                  ),
                  right: FtSectionCard(
                    title: 'Visit Route',
                    subtitle: 'Set your journey details.',
                    icon: Icons.alt_route_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _visitPlaceField(origin: true),
                        if (_placeSearching || _toPlaceSearching)
                          const Padding(
                            padding: EdgeInsets.only(top: 7),
                            child: LinearProgressIndicator(minHeight: 2),
                          ),
                        if (_resolvingMapPlace)
                          const Padding(
                            padding: EdgeInsets.only(top: 7),
                            child: LinearProgressIndicator(minHeight: 2),
                          ),
                        const SizedBox(height: 9),
                        _visitPlaceField(origin: false),
                        if (_roadRouteLoading)
                          const Padding(
                            padding: EdgeInsets.only(top: 7),
                            child: LinearProgressIndicator(minHeight: 2),
                          ),
                        if (_placeSearchError != null ||
                            _toPlaceSearchError != null ||
                            _roadRouteError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Text(
                              _placeSearchError ??
                                  _toPlaceSearchError ??
                                  'Road route unavailable: $_roadRouteError',
                              style: const TextStyle(
                                color: FtTheme.danger,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FtSectionCard(
                  title: 'Site / Location',
                  subtitle:
                      'Your live location will be tracked during the visit.',
                  icon: Icons.my_location_rounded,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          FtBadge(
                            label: hasGps ? 'GPS Active' : 'GPS unavailable',
                            tone: hasGps
                                ? FtBadgeTone.success
                                : FtBadgeTone.warning,
                            icon: hasGps
                                ? Icons.gps_fixed_rounded
                                : Icons.gps_off_rounded,
                          ),
                          const SizedBox(width: 10),
                          if (_employeeLocation case final location?)
                            Expanded(
                              child: Text(
                                '${location.latitude.toStringAsFixed(5)}, '
                                '${location.longitude.toStringAsFixed(5)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          else
                            const Spacer(),
                          IconButton(
                            tooltip: 'Refresh live GPS',
                            visualDensity: VisualDensity.compact,
                            onPressed: _locationLoading
                                ? null
                                : _refreshEmployeeLocation,
                            icon: _locationLoading
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const FtAppIcon(
                                    Icons.refresh_rounded,
                                    color: FtTheme.emeraldDark,
                                  ),
                          ),
                        ],
                      ),
                      if (_locationError != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _locationError!,
                          style: const TextStyle(
                            color: FtTheme.danger,
                            fontSize: 11,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(
                          children: [
                            VisitRoutePreview(
                              hasFromPlace: _fromPlaceLocation != null,
                              hasCurrentLocation: _employeeLocation != null,
                              hasDestination: routeDestination != null,
                              showRoute: routeOrigin != null &&
                                  routeDestination != null,
                            ),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: Material(
                                color: Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(
                                  FtTheme.pillRadius,
                                ),
                                elevation: 2,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(
                                    FtTheme.pillRadius,
                                  ),
                                  onTap: () => _openRouteMap(),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        FtAppIcon(
                                          Icons.map_outlined,
                                          color: FtTheme.emerald,
                                          size: 20,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'View Map',
                                          style: TextStyle(
                                            color: FtTheme.emerald,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _formStickyBar(
        context: context,
        label: 'Start Visit',
        icon: Icons.play_arrow_rounded,
        onPressed:
            _loading || _busy || _visitCount >= FtConstants.maxVisitsPerDay
                ? null
                : _start,
        loading: _busy,
      ),
    );
  }
}

class CheckOutVisitPage extends StatefulWidget {
  const CheckOutVisitPage({
    super.key,
    required this.visit,
    this.onOpenProfile,
  });

  final VisitItem visit;
  final VoidCallback? onOpenProfile;

  @override
  State<CheckOutVisitPage> createState() => _CheckOutVisitPageState();
}

class _CheckOutVisitPageState extends State<CheckOutVisitPage> {
  String? _feedback;
  final _remarks = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pos = await getFieldTrackPosition();
      if (!mounted) return;
      final r = await VisitsRepository().checkOutVisit(
        visitId: widget.visit.id,
        attendanceId: widget.visit.attendanceId,
        lat: pos.latitude,
        lng: pos.longitude,
        feedback: _feedback,
        remarks: _remarks.text.trim(),
      );
      if (!mounted) return;
      r.when(
        ok: (_) => Navigator.of(context).pop(true),
        err: (m) => setState(() {
          _busy = false;
          _error = m;
        }),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.page,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: FtTheme.navy,
        iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        actionsIconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        title: Text(
          'Check out · ${widget.visit.distributorName}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w800,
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          FtHeroCard(
            eyebrow: 'Check out',
            title: 'Complete customer visit',
            subtitle:
                'Started ${widget.visit.checkIn} · GPS location recorded.',
            trailing: const FtIconSurface(
              icon: Icons.fact_check_outlined,
              size: 46,
              iconSize: 24,
              color: Colors.white,
              background: Color(0x33FFFFFF),
              radius: 14,
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null) ...[
            _formErrorBanner(_error!),
            const SizedBox(height: 12),
          ],
          FtSectionCard(
            title: 'Visit Feedback',
            subtitle: 'Share how the customer visit went.',
            icon: Icons.rate_review_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FtFieldLabel(text: 'Customer feedback (optional)'),
                DropdownButtonFormField<String>(
                  initialValue: _feedback,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: 'good', child: Text('Good')),
                    DropdownMenuItem(value: 'average', child: Text('Average')),
                    DropdownMenuItem(value: 'poor', child: Text('Poor')),
                  ],
                  onChanged:
                      _busy ? null : (v) => setState(() => _feedback = v),
                  decoration: const InputDecoration(
                    hintText: 'Select feedback',
                    prefixIcon: FtAppIcon(Icons.star_outline_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                const FtFieldLabel(text: 'Visit notes'),
                TextField(
                  controller: _remarks,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Add notes about this visit',
                    prefixIcon: FtAppIcon(Icons.notes_rounded),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _formStickyBar(
        context: context,
        label: _busy ? 'Saving…' : 'Verify GPS and check out',
        icon: Icons.logout_rounded,
        onPressed: _busy ? null : _submit,
        loading: _busy,
      ),
    );
  }
}

class CreateExpensePage extends StatefulWidget {
  const CreateExpensePage({
    super.key,
    required this.attendanceId,
    required this.expenseDate,
  });

  final String attendanceId;
  final String expenseDate;

  @override
  State<CreateExpensePage> createState() => _CreateExpensePageState();
}

class _CreateExpensePageState extends State<CreateExpensePage> {
  static const _categories = [
    ('travel', 'Travel', Icons.flight_rounded),
    ('food', 'Food', Icons.restaurant_rounded),
    ('fuel', 'Fuel', Icons.local_gas_station_rounded),
    ('parking', 'Parking', Icons.local_parking_rounded),
    ('toll', 'Toll', Icons.toll_rounded),
    ('other', 'Other', Icons.more_horiz_rounded),
  ];

  String _category = 'travel';
  String _travelMode = 'private';
  final _desc = TextEditingController();
  final _amount = TextEditingController();
  final _km = TextEditingController();
  final _rate = TextEditingController(text: '2');
  final _start = TextEditingController();
  final _dest = TextEditingController();
  bool _busy = false;
  String? _error;
  XFile? _receipt;
  Uint8List? _receiptBytes;
  String? _receiptName;
  String? _receiptContentType;

  bool get _isTravel => _category == 'travel';

  double get _estimatedAmount {
    if (_isTravel) {
      return (double.tryParse(_km.text.trim()) ?? 0) *
          (double.tryParse(_rate.text.trim()) ?? 0);
    }
    return double.tryParse(_amount.text.trim()) ?? 0;
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final receipt = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
      );
      if (receipt == null || !mounted) return;
      final bytes = await receipt.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _error = 'Receipt images must be 5 MB or smaller.');
        return;
      }
      setState(() {
        _receipt = receipt;
        _receiptBytes = bytes;
        _receiptName = receipt.name;
        _receiptContentType = receipt.mimeType ?? 'image/jpeg';
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not add the receipt image: $error');
    }
  }

  Future<void> _pickReceiptFile() async {
    try {
      final selection = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
      );
      if (selection.isEmpty || !mounted) return;
      final file = selection.first;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() => _error = 'Could not read the selected receipt.');
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _error = 'Receipt files must be 5 MB or smaller.');
        return;
      }
      final extension = file.extension?.toLowerCase();
      setState(() {
        _receipt = null;
        _receiptBytes = bytes;
        _receiptName = file.name;
        _receiptContentType = switch (extension) {
          'pdf' => 'application/pdf',
          'png' => 'image/png',
          _ => 'image/jpeg',
        };
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not add the receipt file: $error');
    }
  }

  Future<String> _uploadReceipt() async {
    if (_receipt != null) {
      return uploadFieldPhoto(_receipt!, folder: 'expenses');
    }
    final bytes = _receiptBytes;
    final name = _receiptName;
    if (bytes == null || name == null) return '';
    final userId = FtSupabase.user?.id;
    if (userId == null) {
      throw StateError('Sign in before uploading a receipt.');
    }
    final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path =
        '$userId/expenses/${DateTime.now().microsecondsSinceEpoch}_$safeName';
    await FtSupabase.client.storage.from('fieldtrack-attachments').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: _receiptContentType ?? 'application/octet-stream',
            upsert: false,
          ),
        );
    return path;
  }

  Future<void> _submit() async {
    final description = _desc.text.trim();
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final kilometers = double.tryParse(_km.text.trim()) ?? 0;
    final rate = double.tryParse(_rate.text.trim()) ?? 0;
    if (_isTravel &&
        (!kilometers.isFinite ||
            kilometers <= 0 ||
            !rate.isFinite ||
            rate <= 0)) {
      setState(() => _error = 'Enter valid kilometres and a rate above zero.');
      return;
    }
    if (_isTravel &&
        (_start.text.trim().isEmpty || _dest.text.trim().isEmpty)) {
      setState(() => _error = 'Add a start location and destination.');
      return;
    }
    if (!_isTravel && (!amount.isFinite || amount <= 0)) {
      setState(() => _error = 'Enter an amount above zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    var receiptPath = '';
    if (_receipt != null || _receiptBytes != null) {
      try {
        receiptPath = await _uploadReceipt();
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = 'Could not upload the receipt: $error';
        });
        return;
      }
    }
    final r = await ExpensesRepository().create(
      attendanceId: widget.attendanceId,
      expenseDate: widget.expenseDate,
      category: _category,
      description: description,
      amount: amount,
      travelMode: _isTravel ? _travelMode : null,
      startLocation: _start.text,
      destination: _dest.text,
      kilometers: kilometers,
      ratePerKm: rate,
      receiptPath: receiptPath,
    );
    if (!mounted) return;
    r.when(
      ok: (_) => Navigator.of(context).pop(true),
      err: (m) => setState(() {
        _busy = false;
        _error = m;
      }),
    );
  }

  @override
  void dispose() {
    _desc.dispose();
    _amount.dispose();
    _km.dispose();
    _rate.dispose();
    _start.dispose();
    _dest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
    final parsedDate = DateTime.tryParse(widget.expenseDate);
    final expenseDateLabel = parsedDate == null
        ? widget.expenseDate
        : '${parsedDate.day.toString().padLeft(2, '0')} '
            '${months[parsedDate.month - 1]} ${parsedDate.year}';

    InputDecoration inputDecoration(String hint, IconData icon) {
      final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD8E0EF)),
      );
      return InputDecoration(
        hintText: hint,
        prefixIcon: FtAppIcon(icon, color: const Color(0xFF1768F2)),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: Color(0xFF1768F2), width: 1.5),
        ),
      );
    }

    Widget fieldLabel(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFF10214A),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Material(
                  color: Theme.of(context).colorScheme.surface,
                  shape: const CircleBorder(),
                  elevation: 1,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).maybePop(),
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: FtAppIcon(
                        Icons.arrow_back_rounded,
                        color: Color(0xFF1768F2),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Expense',
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Track your expenses easily',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE7EEFF), Color(0xFFC9D8FA)],
              ),
              borderRadius: BorderRadius.circular(19),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x140B4DB3),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD7E5FF),
                    shape: BoxShape.circle,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const FtAppIcon(
                        Icons.receipt_long_rounded,
                        color: Color(0xFF1768F2),
                        size: 29,
                      ),
                      Positioned(
                        right: 2,
                        bottom: 1,
                        child: Container(
                          width: 19,
                          height: 19,
                          decoration: const BoxDecoration(
                            color: Color(0xFF1768F2),
                            shape: BoxShape.circle,
                          ),
                          child: const FtAppIcon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'New expense claim',
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Link it to your attendance · $expenseDateLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF263B67),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Expense',
                    style: TextStyle(
                      color: Color(0xFF1768F2),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null) ...[
            _formErrorBanner(_error!),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFF0F3FA)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x100B4DB3),
                  blurRadius: 13,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                const Row(
                  children: [
                    _AddExpenseIconTile(
                      icon: Icons.grid_view_rounded,
                      size: 38,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Choose a Category',
                            style: TextStyle(
                              color: Color(0xFF10214A),
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Select the type of expense you are submitting.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFF26334D),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 7,
                  crossAxisSpacing: 7,
                  childAspectRatio: 1.35,
                  children: [
                    for (final category in _categories)
                      _ExpenseCategoryCard(
                        label: category.$2,
                        icon: category.$3,
                        selected: _category == category.$1,
                        onTap: _busy
                            ? null
                            : () => setState(() {
                                  if (_category != category.$1) {
                                    _category = category.$1;
                                    _amount.clear();
                                  }
                                }),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFF0F3FA)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x100B4DB3),
                  blurRadius: 13,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    _AddExpenseIconTile(
                      icon: Icons.edit_note_rounded,
                      size: 38,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Expense Details',
                            style: TextStyle(
                              color: Color(0xFF10214A),
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Add the amount and description',
                            style: TextStyle(
                              color: Color(0xFF53627A),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                fieldLabel('Amount (₹)'),
                TextField(
                  controller: _amount,
                  readOnly: _isTravel,
                  onChanged: (_) => setState(() {}),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(
                    color: Color(0xFF10214A),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: inputDecoration(
                    _isTravel ? 'Calculated from trip details' : 'Enter amount',
                    Icons.currency_rupee_rounded,
                  ),
                ),
                const SizedBox(height: 12),
                fieldLabel('Description (Optional)'),
                TextField(
                  controller: _desc,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 3,
                  maxLines: 3,
                  maxLength: 200,
                  decoration: inputDecoration(
                    'Enter description...',
                    Icons.edit_rounded,
                  ).copyWith(
                    alignLabelWithHint: true,
                    counterStyle: const TextStyle(
                      color: Color(0xFF53627A),
                      fontSize: 10,
                    ),
                  ),
                ),
                if (_isTravel) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const _AddExpenseIconTile(
                        icon: Icons.directions_car_rounded,
                        size: 38,
                      ),
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Text(
                          'Travel Mode',
                          style: TextStyle(
                            color: Color(0xFF10214A),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: DropdownButtonFormField<String>(
                          initialValue: _travelMode,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(
                              value: 'private',
                              child: Text('Private'),
                            ),
                            DropdownMenuItem(
                              value: 'public',
                              child: Text('Public'),
                            ),
                          ],
                          onChanged: _busy
                              ? null
                              : (value) => setState(
                                    () => _travelMode = value ?? 'private',
                                  ),
                          decoration: inputDecoration(
                            'Travel Mode',
                            Icons.directions_car_rounded,
                          ).copyWith(
                            prefixIcon: null,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            suffixIcon: const FtAppIcon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Color(0xFF10214A),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                      colorScheme: Theme.of(context).colorScheme.copyWith(
                            primary: const Color(0xFF1768F2),
                          ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 8),
                        title: const Text(
                          'Trip details (required)',
                          style: TextStyle(
                            color: Color(0xFF10214A),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: const Text(
                          'Route and mileage are required for travel claims.',
                          style: TextStyle(
                            color: Color(0xFF53627A),
                            fontSize: 10,
                          ),
                        ),
                        children: [
                          TextField(
                            controller: _start,
                            textCapitalization: TextCapitalization.words,
                            decoration: inputDecoration(
                              'Start location',
                              Icons.trip_origin_rounded,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _dest,
                            textCapitalization: TextCapitalization.words,
                            decoration: inputDecoration(
                              'Destination',
                              Icons.place_outlined,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _km,
                                  onChanged: (_) => setState(() {
                                    _amount.text = _estimatedAmount > 0
                                        ? _estimatedAmount.toStringAsFixed(2)
                                        : '';
                                  }),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: inputDecoration(
                                    'Kilometres',
                                    Icons.straighten_rounded,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _rate,
                                  onChanged: (_) => setState(() {
                                    _amount.text = _estimatedAmount > 0
                                        ? _estimatedAmount.toStringAsFixed(2)
                                        : '';
                                  }),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: inputDecoration(
                                    'Rate / km',
                                    Icons.currency_rupee_rounded,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 9),
                Row(
                  children: [
                    const _AddExpenseIconTile(
                      icon: Icons.calendar_month_rounded,
                      size: 38,
                    ),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        'Expense Date',
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      width: 160,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        border: Border.all(color: const Color(0xFFD8E0EF)),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const FtAppIcon(
                            Icons.calendar_month_rounded,
                            size: 16,
                            color: Color(0xFF1768F2),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              expenseDateLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF10214A),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const FtAppIcon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: Color(0xFF10214A),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const _AddExpenseIconTile(
                      icon: Icons.attach_file_rounded,
                      size: 30,
                    ),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        'Attach Receipt (Optional)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (_receiptBytes case final bytes?) ...[
                  if (_receiptContentType == 'application/pdf')
                    Container(
                      height: 90,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF1FF),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Center(
                        child: FtAppIcon(
                          Icons.picture_as_pdf_rounded,
                          color: Color(0xFF1768F2),
                          size: 38,
                        ),
                      ),
                    )
                  else
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        bytes,
                        height: 110,
                        fit: BoxFit.cover,
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _receiptName ?? 'Receipt file',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF53627A),
                            fontSize: 11,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove receipt',
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _receipt = null;
                                  _receiptBytes = null;
                                  _receiptName = null;
                                  _receiptContentType = null;
                                }),
                        icon: const FtAppIcon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFF1768F2),
                        ),
                      ),
                    ],
                  ),
                ] else
                  InkWell(
                    onTap: _busy ? null : _pickReceiptFile,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF1FF),
                        border: Border.all(
                          color: const Color(0xFF9BB9F2),
                          style: BorderStyle.solid,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: const BoxDecoration(
                              color: Color(0xFFD6E5FF),
                              shape: BoxShape.circle,
                            ),
                            child: const FtAppIcon(
                              Icons.cloud_upload_rounded,
                              size: 17,
                              color: Color(0xFF1768F2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tap to upload receipt',
                                style: TextStyle(
                                  color: Color(0xFF1768F2),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'JPG, PNG, PDF · Max 5 MB',
                                style: TextStyle(
                                  color: Color(0xFF53627A),
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_receiptBytes == null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed:
                          _busy ? null : () => _pickReceipt(ImageSource.camera),
                      icon: const FtAppIcon(
                        Icons.photo_camera_outlined,
                        size: 16,
                      ),
                      label: const Text('Take a photo instead'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF1768F2),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const FtAppIcon(Icons.save_rounded, size: 20),
              label: Text(_busy ? 'Saving…' : 'Save Expense'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF075BE0),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(17),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddExpenseIconTile extends StatelessWidget {
  const _AddExpenseIconTile({
    required this.icon,
    this.size = 38,
  });

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFE7EEFF),
          borderRadius: BorderRadius.circular(size * .32),
        ),
        child: FtAppIcon(
          icon,
          color: const Color(0xFF1768F2),
          size: size * .55,
        ),
      );
}

class _ExpenseCategoryCard extends StatelessWidget {
  const _ExpenseCategoryCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFFEAF1FF) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? const Color(0xFF1768F2)
                    : const Color(0xFFDCE3F0),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FtAppIcon(
                        icon,
                        color: const Color(0xFF1768F2),
                        size: 27,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected
                              ? const Color(0xFF1768F2)
                              : const Color(0xFF10214A),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Positioned(
                    top: 0,
                    right: 0,
                    child: CircleAvatar(
                      radius: 9,
                      backgroundColor: Color(0xFF1768F2),
                      child: FtAppIcon(
                        Icons.check_rounded,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class CreateLeavePage extends StatefulWidget {
  const CreateLeavePage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<CreateLeavePage> createState() => _CreateLeavePageState();
}

class _CreateLeavePageState extends State<CreateLeavePage> {
  String _type = 'casual';
  final _reason = TextEditingController();
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  bool _busy = false;
  String? _error;

  String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickStart() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _start = d);
  }

  Future<void> _pickEnd() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _end = d);
  }

  Future<void> _submit() async {
    if (_end.isBefore(_start)) {
      setState(() => _error = 'End date cannot be before the start date.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await LeaveRepository().create(
      leaveType: _type,
      startDate: _fmt(_start),
      endDate: _fmt(_end),
      reason: _reason.text.trim(),
    );
    if (!mounted) return;
    r.when(
      ok: (_) => Navigator.of(context).pop(true),
      err: (m) => setState(() {
        _busy = false;
        _error = m;
      }),
    );
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.page,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: FtTheme.navy,
        iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        actionsIconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        title: const FtBrandLockup(),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const FtHeroCard(
            eyebrow: 'Leave request',
            title: 'Apply for Leave',
            subtitle: 'Send your request to your HR team for approval.',
            trailing: FtIconSurface(
              icon: Icons.beach_access_rounded,
              size: 46,
              iconSize: 24,
              color: Colors.white,
              background: Color(0x33FFFFFF),
              radius: 14,
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null) ...[
            _formErrorBanner(_error!),
            const SizedBox(height: 12),
          ],
          _ResponsiveTwoColumn(
            left: FtSectionCard(
              title: 'Request Details',
              subtitle: 'Choose a leave type and the dates you need.',
              icon: Icons.event_available_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FtFieldLabel(text: 'Leave type'),
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(
                        value: 'casual',
                        child: Text('Casual Leave'),
                      ),
                      DropdownMenuItem(
                          value: 'sick', child: Text('Sick Leave')),
                      DropdownMenuItem(
                        value: 'earned',
                        child: Text('Earned Leave'),
                      ),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _type = v ?? 'casual'),
                    decoration: const InputDecoration(
                      hintText: 'Leave type',
                      prefixIcon: FtAppIcon(Icons.category_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickStart,
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                    ),
                    icon: const FtAppIcon(Icons.calendar_today_rounded),
                    label: Text('From · ${_fmt(_start)}'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickEnd,
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                    ),
                    icon: const FtAppIcon(Icons.event_rounded),
                    label: Text('To · ${_fmt(_end)}'),
                  ),
                ],
              ),
            ),
            right: FtSectionCard(
              title: 'Reason',
              subtitle: 'Tell your HR team why you need this leave.',
              icon: Icons.notes_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FtFieldLabel(text: 'Reason for leave'),
                  TextField(
                    controller: _reason,
                    minLines: 3,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Reason for leave',
                      alignLabelWithHint: true,
                      prefixIcon: FtAppIcon(Icons.notes_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _formStickyBar(
        context: context,
        label: _busy ? 'Submitting…' : 'Submit leave request',
        icon: Icons.send_rounded,
        onPressed: _busy ? null : _submit,
        loading: _busy,
      ),
    );
  }
}

class CreateReportPage extends StatefulWidget {
  const CreateReportPage({super.key});

  @override
  State<CreateReportPage> createState() => _CreateReportPageState();
}

class _CreateReportPageState extends State<CreateReportPage> {
  final _title = TextEditingController();
  final _summary = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty || _summary.text.trim().isEmpty) {
      setState(() => _error = 'Title and summary are required');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ReportsRepository().create(
      title: _title.text,
      summary: _summary.text,
    );
    if (!mounted) return;
    r.when(
      ok: (_) => Navigator.of(context).pop(true),
      err: (m) => setState(() {
        _busy = false;
        _error = m;
      }),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(title: const Text('Work report')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const FtCard(
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: FtTheme.emeraldSoft,
                  foregroundColor: FtTheme.emeraldDark,
                  child: FtAppIcon(Icons.summarize_outlined),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Record completed work, progress, and blockers for your manager.',
                    style: TextStyle(color: FtTheme.slate700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FtCard(
            child: Column(
              children: [
                TextField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Report title',
                    prefixIcon: FtAppIcon(Icons.title),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _summary,
                  minLines: 5,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Work summary',
                    alignLabelWithHint: true,
                    prefixIcon: FtAppIcon(Icons.notes_outlined),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Saving…' : 'Save report'),
          ),
        ],
      ),
    );
  }
}
