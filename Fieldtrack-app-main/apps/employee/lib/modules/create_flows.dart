import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../location/fieldtrack_gps.dart';
import 'field_attachment_picker.dart';
import 'place_geocoding_service.dart';
import 'place_route_service.dart';
import 'premium_form_ui.dart';
import 'visit_route_map.dart';

/// Start a client visit against today's Present attendance (max 5).
class StartVisitPage extends StatefulWidget {
  const StartVisitPage({
    super.key,
    required this.attendanceId,
    this.onOpenProfile,
  });

  final String attendanceId;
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
      dist.when(ok: (d) => _distributors = d, err: (m) => _error = m);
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

  LatLng? get _customerLocation {
    final latitude =
        _showAdd ? double.tryParse(_latitude.text) : _selected?.latitude;
    final longitude =
        _showAdd ? double.tryParse(_longitude.text) : _selected?.longitude;
    return _pointFromCoordinates(latitude, longitude);
  }

  double? get _directDistanceMeters {
    final from = _fromPlaceLocation ?? _employeeLocation;
    final to = _toPlaceLocation;
    if (from == null || to == null) return null;
    return FtGeo.distanceMeters(
      from.latitude,
      from.longitude,
      to.latitude,
      to.longitude,
    );
  }

  String _formatDistance(double distanceMeters) => distanceMeters < 1000
      ? '${distanceMeters.round()} m'
      : '${(distanceMeters / 1000).toStringAsFixed(2)} km';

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
    if (fromPlace == null || _fromPlaceAddress.text.trim().isEmpty) {
      setState(() {
        _error = 'Search for a From place or choose one on the map.';
      });
      return;
    }
    final toPlace = _toPlaceLocation;
    if (toPlace == null || _toPlaceAddress.text.trim().isEmpty) {
      setState(() {
        _error = 'Search for a To place or choose one on the map.';
      });
      return;
    }
    if (_fromPlaceName.text.trim().isEmpty ||
        _toPlaceName.text.trim().isEmpty) {
      setState(() {
        _error = 'Enter both the From place and To place names.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pos = await getFieldTrackPosition();
      final photoPath = _visitPhoto == null
          ? null
          : await uploadFieldPhoto(_visitPhoto!, folder: 'visits');
      final r = await VisitsRepository().startVisit(
        attendanceId: widget.attendanceId,
        distributorId: d.id,
        distributorName: d.name,
        fromPlaceName: _fromPlaceName.text.trim(),
        fromPlaceAddress: _fromPlaceAddress.text.trim(),
        fromPlaceLatitude: fromPlace.latitude,
        fromPlaceLongitude: fromPlace.longitude,
        toPlaceName: _toPlaceName.text.trim(),
        toPlaceAddress: _toPlaceAddress.text.trim(),
        toPlaceLatitude: toPlace.latitude,
        toPlaceLongitude: toPlace.longitude,
        lat: pos.latitude,
        lng: pos.longitude,
        remarks: _remarks.text.trim(),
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

  @override
  Widget build(BuildContext context) {
    final customerLocation = _customerLocation;
    final routeOrigin = _fromPlaceLocation ?? _employeeLocation;
    final routeDestination = _toPlaceLocation;
    final mapCenter = routeOrigin ??
        routeDestination ??
        _employeeLocation ??
        customerLocation;
    final directDistance = _directDistanceMeters;
    return PremiumFormTheme(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Start visit'),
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
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  const PremiumFormHeader(
                    title: 'Start a visit',
                    subtitle: 'Plan your client route and record the visit.',
                    icon: Icons.route_rounded,
                    badge: 'FIELD',
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    PremiumFormError(message: _error!),
                    const SizedBox(height: 12),
                  ],
                  PremiumSectionCard(
                    title: 'Visit setup',
                    subtitle: 'Select a client and plan your route.',
                    icon: Icons.edit_location_alt_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.event_available_outlined,
                              color: FtTheme.emerald,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Today · $_visitCount/${FtConstants.maxVisitsPerDay}',
                              style: const TextStyle(
                                color: FtTheme.slate700,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<DistributorItem>(
                          initialValue: _selected,
                          items: _distributors
                              .map(
                                (d) => DropdownMenuItem(
                                  value: d,
                                  child: Text('${d.name} (${d.code})'),
                                ),
                              )
                              .toList(),
                          onChanged: _busy
                              ? null
                              : (v) {
                                  setState(() {
                                    _selected = v;
                                    _setToPlaceFromDistributor(v);
                                  });
                                  _refreshRoadRoute();
                                },
                          decoration: const InputDecoration(
                            labelText: 'Client',
                            prefixIcon: Icon(Icons.storefront_outlined),
                          ),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() => _showAdd = !_showAdd),
                          child:
                              Text(_showAdd ? 'Hide add form' : 'Add client'),
                        ),
                        const Divider(height: 24),
                        const Row(
                          children: [
                            Icon(Icons.alt_route_rounded,
                                color: premiumFormBlue, size: 19),
                            SizedBox(width: 8),
                            Text(
                              'Journey details',
                              style: TextStyle(
                                color: premiumFormInk,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _fromPlaceName,
                          onChanged: _onFromPlaceQueryChanged,
                          onTap: () {
                            _fromPlaceName.selection = TextSelection(
                              baseOffset: 0,
                              extentOffset: _fromPlaceName.text.length,
                            );
                          },
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'From place',
                            hintText: 'Search a place or address',
                            prefixIcon: Icon(Icons.trip_origin),
                          ),
                        ),
                        if (_placeSearching)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Center(
                              child: SizedBox.square(
                                dimension: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          ),
                        if (_placeSuggestions.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 4, bottom: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: FtTheme.border),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: _placeSuggestions
                                  .map(
                                    (place) => ListTile(
                                      dense: true,
                                      leading: const Icon(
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
                                      onTap: () => _selectFromPlace(place),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        if (_placeSearchError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _placeSearchError!,
                              style: const TextStyle(
                                color: Colors.deepOrange,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        if (_fromPlaceAddress.text.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              _fromPlaceAddress.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: FtTheme.slate700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () {
                                  FocusScope.of(context).unfocus();
                                  setState(() {
                                    _selectingOrigin = true;
                                    _selectingDestination = false;
                                  });
                                },
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('Choose From on map'),
                        ),
                        if (_resolvingMapPlace)
                          const LinearProgressIndicator(minHeight: 2),
                        ...[
                          TextField(
                            controller: _toPlaceName,
                            onChanged: _onToPlaceQueryChanged,
                            onTap: () {
                              _toPlaceName.selection = TextSelection(
                                baseOffset: 0,
                                extentOffset: _toPlaceName.text.length,
                              );
                            },
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'To place',
                              hintText: 'Search a place or address',
                              prefixIcon: Icon(Icons.place_outlined),
                            ),
                          ),
                          if (_toPlaceSearching)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Center(
                                child: SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            ),
                          if (_toPlaceSuggestions.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(top: 4, bottom: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border.all(color: FtTheme.border),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: _toPlaceSuggestions
                                    .map(
                                      (place) => ListTile(
                                        dense: true,
                                        leading: const Icon(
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
                                        onTap: () => _selectToPlace(place),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          if (_toPlaceSearchError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _toPlaceSearchError!,
                                style: const TextStyle(
                                  color: Colors.deepOrange,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          if (_toPlaceAddress.text.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                _toPlaceAddress.text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: FtTheme.slate700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () {
                                    FocusScope.of(context).unfocus();
                                    setState(() {
                                      _selectingDestination = true;
                                      _selectingOrigin = false;
                                    });
                                  },
                            icon: const Icon(Icons.place_outlined),
                            label: const Text('Choose To on map'),
                          ),
                        ],
                        if (_showAdd) ...[
                          const Divider(height: 24),
                          const Row(
                            children: [
                              Icon(Icons.person_add_alt_1_outlined,
                                  color: premiumFormBlue, size: 19),
                              SizedBox(width: 8),
                              Text(
                                'Add a client',
                                style: TextStyle(
                                  color: premiumFormInk,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _code,
                            decoration: const InputDecoration(
                              labelText: 'Client code',
                              prefixIcon: Icon(Icons.tag_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _name,
                            decoration: const InputDecoration(
                              labelText: 'Client name',
                              prefixIcon: Icon(Icons.business_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _mobile,
                            decoration: const InputDecoration(
                              labelText: 'Mobile',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _address,
                            decoration: const InputDecoration(
                              labelText: 'Address',
                              prefixIcon: Icon(Icons.place_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _city,
                            decoration: const InputDecoration(
                              labelText: 'City',
                              prefixIcon: Icon(Icons.location_city_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _latitude,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Latitude',
                              prefixIcon: Icon(Icons.north_outlined),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _longitude,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Longitude',
                              prefixIcon: Icon(Icons.east_outlined),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => setState(
                                      () => _selectingDestination = true,
                                    ),
                            icon: const Icon(Icons.map_outlined),
                            label: const Text('Choose client pin on map'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _busy ? null : _addDistributor,
                            child: const Text('Save client'),
                          ),
                        ],
                        const Divider(height: 24),
                        const Row(
                          children: [
                            Icon(Icons.map_outlined,
                                color: premiumFormBlue, size: 19),
                            SizedBox(width: 8),
                            Text(
                              'Location & route',
                              style: TextStyle(
                                color: premiumFormInk,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(
                              Icons.my_location,
                              color: FtTheme.emerald,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _employeeLocation == null
                                    ? 'Check-in GPS · unavailable'
                                    : 'Check-in GPS · '
                                        '${_employeeLocation!.latitude.toStringAsFixed(5)}, '
                                        '${_employeeLocation!.longitude.toStringAsFixed(5)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Refresh live GPS',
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
                                  : const Icon(Icons.refresh_rounded),
                            ),
                          ],
                        ),
                        if (_locationError != null)
                          Text(
                            _locationError!,
                            style: const TextStyle(
                              color: Colors.deepOrange,
                              fontSize: 12,
                            ),
                          ),
                        if (_selectingOrigin || _selectingDestination) ...[
                          const SizedBox(height: 6),
                          Text(
                            _selectingOrigin
                                ? 'Tap the map to choose the From location.'
                                : 'Tap the map to choose the To location.',
                            style: const TextStyle(
                              color: FtTheme.emerald,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        if (mapCenter != null) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 250,
                            child: VisitRouteMap(
                              center: mapCenter,
                              from: routeOrigin,
                              to: routeDestination,
                              routePoints: _roadRoute?.points,
                              selectingDestination:
                                  _selectingDestination || _selectingOrigin,
                              showDirectLineWhenRouteMissing: false,
                              onDestinationSelected: _onMapPointSelected,
                            ),
                          ),
                        ] else
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'Search for a place to open the map, then select a From or client pin.',
                              style: TextStyle(color: FtTheme.slate700),
                            ),
                          ),
                        if (_roadRouteLoading)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: LinearProgressIndicator(minHeight: 2),
                          ),
                        if (_roadRoute case final route?)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Road distance · ${_formatDistance(route.distanceMeters)}',
                              style: const TextStyle(
                                color: FtTheme.slate900,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        if (_roadRouteError != null) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Road route unavailable: $_roadRouteError',
                              style: const TextStyle(
                                color: Colors.deepOrange,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (_directDistanceMeters case final distance?)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Straight-line distance only · '
                                '${_formatDistance(distance)}',
                                style: const TextStyle(
                                  color: FtTheme.slate900,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                        if (_roadRoute == null &&
                            _roadRouteError == null &&
                            !_roadRouteLoading &&
                            directDistance != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Straight-line distance · '
                              '${_formatDistance(directDistance)}',
                              style: const TextStyle(
                                color: FtTheme.slate900,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const Divider(height: 24),
                        const Row(
                          children: [
                            Icon(Icons.camera_alt_outlined,
                                color: premiumFormBlue, size: 19),
                            SizedBox(width: 8),
                            Text(
                              'Visit evidence',
                              style: TextStyle(
                                color: premiumFormInk,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_visitPhotoBytes case final bytes?) ...[
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              bytes,
                              height: 180,
                              fit: BoxFit.cover,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                      _visitPhoto = null;
                                      _visitPhotoBytes = null;
                                    }),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Remove visit photo'),
                          ),
                        ] else
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _captureVisitPhoto,
                            icon: const Icon(Icons.add_a_photo_outlined),
                            label: const Text('Add a visit photo (optional)'),
                          ),
                        TextField(
                          controller: _remarks,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Visit notes (optional)',
                            alignLabelWithHint: true,
                            prefixIcon: Icon(Icons.notes_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: PremiumStickyAction(
          label: 'Start visit',
          icon: Icons.play_arrow_rounded,
          onPressed:
              _loading || _busy || _visitCount >= FtConstants.maxVisitsPerDay
                  ? null
                  : _start,
          isLoading: _busy,
        ),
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
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: Text('Check out · ${widget.visit.distributorName}'),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FtCard(
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: FtTheme.emeraldSoft,
                  foregroundColor: FtTheme.emeraldDark,
                  child: Icon(Icons.fact_check_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Complete customer visit',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Started ${widget.visit.checkIn} · GPS location recorded.',
                        style: const TextStyle(
                            color: FtTheme.slate700, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FtCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _feedback,
                  items: const [
                    DropdownMenuItem(value: 'good', child: Text('Good')),
                    DropdownMenuItem(value: 'average', child: Text('Average')),
                    DropdownMenuItem(value: 'poor', child: Text('Poor')),
                  ],
                  onChanged:
                      _busy ? null : (v) => setState(() => _feedback = v),
                  decoration: const InputDecoration(
                    labelText: 'Customer feedback (optional)',
                    prefixIcon: Icon(Icons.star_outline),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _remarks,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Visit notes',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.notes_outlined),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _submit,
                  icon: _busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.logout),
                  label: Text(
                    _busy ? 'Saving…' : 'Verify GPS and check out',
                  ),
                ),
              ],
            ),
          ),
        ],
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
    ('travel', 'Travel', Icons.directions_car_outlined),
    ('food', 'Food', Icons.restaurant_outlined),
    ('fuel', 'Fuel', Icons.local_gas_station_outlined),
    ('parking', 'Parking', Icons.local_parking_outlined),
    ('toll', 'Toll', Icons.toll_outlined),
    ('other', 'Other', Icons.receipt_long_outlined),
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
      setState(() {
        _receipt = receipt;
        _receiptBytes = bytes;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not add the receipt image: $error');
    }
  }

  Future<void> _submit() async {
    final description = _desc.text.trim();
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final kilometers = double.tryParse(_km.text.trim()) ?? 0;
    final rate = double.tryParse(_rate.text.trim()) ?? 0;
    if (description.isEmpty) {
      setState(() => _error = 'Add a description for this expense.');
      return;
    }
    if (_isTravel &&
        (!kilometers.isFinite ||
            kilometers <= 0 ||
            !rate.isFinite ||
            rate <= 0)) {
      setState(() => _error = 'Enter valid kilometres and a rate above zero.');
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
    if (_receipt != null) {
      try {
        receiptPath = await uploadFieldPhoto(_receipt!, folder: 'expenses');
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
    return PremiumFormTheme(
      child: Scaffold(
        appBar: AppBar(title: const Text('Add expense')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            PremiumFormHeader(
              title: 'New expense claim',
              subtitle: 'Linked to Present attendance · ${widget.expenseDate}',
              icon: Icons.receipt_long_rounded,
              badge: 'EXPENSE',
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              PremiumFormError(message: _error!),
              const SizedBox(height: 12),
            ],
            PremiumSectionCard(
              title: 'Choose a category',
              subtitle: 'Select the type of expense you are submitting.',
              icon: Icons.grid_view_rounded,
              child: GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.08,
                children: [
                  for (final category in _categories)
                    _ExpenseCategoryCard(
                      label: category.$2,
                      icon: category.$3,
                      selected: _category == category.$1,
                      onTap: _busy
                          ? null
                          : () => setState(() => _category = category.$1),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PremiumSectionCard(
              title: 'Expense details',
              subtitle: 'Add a clear description and amount breakdown.',
              icon: Icons.edit_note_rounded,
              child: Column(
                children: [
                  TextField(
                    controller: _desc,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      prefixIcon: Icon(Icons.notes_outlined),
                    ),
                  ),
                  if (_isTravel) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _travelMode,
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
                      decoration: const InputDecoration(
                        labelText: 'Travel mode',
                        prefixIcon: Icon(Icons.commute_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _start,
                      decoration: const InputDecoration(
                        labelText: 'Start location',
                        prefixIcon: Icon(Icons.trip_origin),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _dest,
                      decoration: const InputDecoration(
                        labelText: 'Destination',
                        prefixIcon: Icon(Icons.place_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _km,
                      onChanged: (_) => setState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Kilometres',
                        prefixIcon: Icon(Icons.straighten_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _rate,
                      onChanged: (_) => setState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Rate per km (₹)',
                        prefixIcon: Icon(Icons.currency_rupee_rounded),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amount,
                      onChanged: (_) => setState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Amount (₹)',
                        prefixIcon: Icon(Icons.currency_rupee_rounded),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFEAF1FF), Color(0xFFF0ECFF)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFDCE5FF)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.account_balance_wallet_outlined,
                    color: premiumFormBlue,
                    size: 25,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Expense summary',
                          style: TextStyle(
                            color: premiumFormInk,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _isTravel
                              ? '${_km.text.isEmpty ? '0' : _km.text} km × ₹${_rate.text}'
                              : _category[0].toUpperCase() +
                                  _category.substring(1),
                          style: const TextStyle(
                            color: premiumFormMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '₹${_estimatedAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: premiumFormBlue,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PremiumSectionCard(
              title: 'Receipt attachment',
              subtitle: 'Add a receipt photo to support your claim (optional).',
              icon: Icons.attach_file_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_receiptBytes case final bytes?) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        bytes,
                        height: 190,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _receipt!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: premiumFormMuted,
                              fontSize: 12,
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
                                  }),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ],
                    ),
                  ] else
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _pickReceipt(ImageSource.gallery),
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('Choose receipt image'),
                    ),
                  if (_receiptBytes == null) ...[
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed:
                          _busy ? null : () => _pickReceipt(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Take a photo instead'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: PremiumStickyAction(
          label: 'Save expense',
          icon: Icons.save_rounded,
          onPressed: _busy ? null : _submit,
          isLoading: _busy,
        ),
      ),
    );
  }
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
        color: selected ? const Color(0xFFEAF0FF) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? premiumFormBlue : const Color(0xFFE2E9F3),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: selected ? premiumFormBlue : premiumFormMuted,
                  size: 22,
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? premiumFormBlue : premiumFormInk,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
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
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B4DB3),
        foregroundColor: Colors.white,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_on_rounded, size: 28),
            SizedBox(width: 7),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fildo',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                ),
                Text('by OnTym', style: TextStyle(fontSize: 9)),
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFDCE6FB)),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.beach_access_rounded,
                  color: Color(0xFF1454D1),
                  size: 36,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Apply for Leave',
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Send your request to your HR team for approval.',
                        style: TextStyle(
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
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFDCE6FB)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Request details',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: const Color(0xFF10214A),
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  items: const [
                    DropdownMenuItem(
                      value: 'casual',
                      child: Text('Casual Leave'),
                    ),
                    DropdownMenuItem(value: 'sick', child: Text('Sick Leave')),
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
                    labelText: 'Leave type',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pickStart,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text('From · ${_fmt(_start)}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1454D1),
                    side: const BorderSide(color: Color(0xFFB8CCF7)),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pickEnd,
                  icon: const Icon(Icons.event_outlined),
                  label: Text('To · ${_fmt(_end)}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1454D1),
                    side: const BorderSide(color: Color(0xFFB8CCF7)),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reason,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Reason for leave',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.notes_outlined),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(_busy ? 'Submitting…' : 'Submit leave request'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0B4DB3),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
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
                  child: Icon(Icons.summarize_outlined),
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
                    prefixIcon: Icon(Icons.title),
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
                    prefixIcon: Icon(Icons.notes_outlined),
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
