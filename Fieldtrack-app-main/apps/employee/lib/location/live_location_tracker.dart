import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

enum LiveTrackingState {
  off,
  waitingForFix,
  live,
  blocked,
  uploadFailed,
  needShift,
  sharingOff
}

class _PendingPing {
  _PendingPing(this.lat, this.lng, this.at);
  final double lat;
  final double lng;
  final DateTime at;
}

/// Live GPS -> `public.locations`.
///
/// Rules: active Present shift and location_sharing on.
///
/// On Android the position stream runs inside a location **foreground service** (visible
/// notification), so tracking continues with the screen off or the app in the background
/// instead of being killed by Samsung One UI battery management. Pings that cannot be
/// uploaded (no network) are queued in memory with their real timestamp and flushed in
/// order when the connection returns. No simulated or fake locations are ever produced.
class LiveLocationTracker extends ChangeNotifier {
  static const _maxQueue = 300;
  static const _minInterval = Duration(seconds: 15);
  static const _gpsFixTimeout = Duration(seconds: 25);

  StreamSubscription<Position>? _sub;
  Timer? _flushTimer;
  bool _onShift = false;
  bool _sharing = true;
  LiveTrackingState _state = LiveTrackingState.off;
  String? _error;
  LocationPing? _latest;
  DateTime? _lastAt;
  bool _starting = false;
  bool _flushing = false;
  bool _backgroundTrackingLimited = false;
  final Queue<_PendingPing> _pending = Queue<_PendingPing>();

  LiveTrackingState get state => _state;
  String? get error => _error;
  LocationPing? get latest => _latest;
  bool get isLive => _state == LiveTrackingState.live;
  bool get backgroundTrackingLimited => _backgroundTrackingLimited;

  /// Pings waiting for a network connection.
  int get pendingCount => _pending.length;

  void syncShiftAndSharing({
    required bool onShift,
    required bool locationSharing,
  }) {
    _onShift = onShift;
    _sharing = locationSharing;
    unawaited(_reconcile());
  }

  Future<void> _reconcile() async {
    if (!_onShift) {
      await _stop(LiveTrackingState.needShift);
      return;
    }
    if (!_sharing) {
      await _stop(LiveTrackingState.sharingOff);
      return;
    }
    await _startWatch();
  }

  LocationSettings _settings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 20),
        // Foreground service: keeps GPS alive when the screen is off / app backgrounded.
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'FieldTrack is tracking your shift',
          notificationText:
              'Your location is shared with your manager while you are checked in.',
          notificationChannelName: 'Shift location tracking',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 15,
    );
  }

  Future<void> _startWatch() async {
    if (_starting) return;
    if (_sub != null) {
      return;
    }
    _starting = true;

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _block(
            'Location services are off. Turn on GPS to share live location.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _block(permission == LocationPermission.deniedForever
            ? 'Location is blocked for FieldTrack. Open Settings > Apps > FieldTrack > '
                'Permissions > Location and allow it.'
            : 'Location permission denied. Allow location to resume live tracking.');
        return;
      }

      _backgroundTrackingLimited =
          kIsWeb || defaultTargetPlatform != TargetPlatform.android;

      // Android 13+: without this the foreground-service notification is hidden.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        var backgroundLocation = await Permission.locationAlways.status;
        if (!backgroundLocation.isGranted) {
          backgroundLocation = await Permission.locationAlways.request();
        }
        _backgroundTrackingLimited = !backgroundLocation.isGranted;

        final n = await Permission.notification.status;
        if (!n.isGranted) await Permission.notification.request();
      }

      _error = null;
      _state = LiveTrackingState.waitingForFix;
      notifyListeners();

      _sub = Geolocator.getPositionStream(locationSettings: _settings()).listen(
        (pos) =>
            unawaited(_publish(pos.latitude, pos.longitude, pos.timestamp)),
        onError: (Object e) {
          _error = 'GPS stream error: $e';
          _state = LiveTrackingState.blocked;
          unawaited(_sub?.cancel());
          _sub = null;
          notifyListeners();
        },
      );

      try {
        final pos = await _getCurrentPosition();
        await _publish(pos.latitude, pos.longitude, pos.timestamp, force: true);
      } catch (e) {
        _error = e is TimeoutException
            ? 'No GPS fix arrived within 25 seconds. Turn on Android Location, '
                'allow Location for Chrome, and return to FieldTrack. Tracking '
                'will retry automatically.'
            : 'Could not get a GPS fix: $e';
        if (e is TimeoutException) _state = LiveTrackingState.blocked;
        notifyListeners();
      }
    } finally {
      _starting = false;
    }
  }

  void _block(String message) {
    _error = message;
    _state = LiveTrackingState.blocked;
    notifyListeners();
  }

  Future<Position> _getCurrentPosition() {
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    ).timeout(_gpsFixTimeout);
  }

  Future<void> _publish(
    double lat,
    double lng,
    DateTime? fixTime, {
    bool force = false,
  }) async {
    if (!_onShift || !_sharing) return;
    final now = DateTime.now();
    if (!force && _lastAt != null) {
      final elapsed = now.difference(_lastAt!);
      if (elapsed < _minInterval) return;
    }
    _lastAt = now;

    _pending.add(_PendingPing(lat, lng, fixTime ?? now));
    while (_pending.length > _maxQueue) {
      _pending.removeFirst();
    }
    await _flush();
  }

  /// Uploads queued pings oldest-first; stops at the first failure and retries later.
  Future<void> _flush() async {
    if (_flushing) return;
    _flushing = true;
    try {
      while (_pending.isNotEmpty) {
        final p = _pending.first;
        final result = await LocationsRepository()
            .share(lat: p.lat, lng: p.lng, live: true, sharedAt: p.at);
        var failed = false;
        result.when(
          ok: (ping) {
            _pending.removeFirst();
            _latest = ping;
            _state = LiveTrackingState.live;
            _error = null;
          },
          err: (m) {
            failed = true;
            _state = LiveTrackingState.uploadFailed;
            _error = 'Could not save location to Supabase; '
                '${_pending.length} update(s) queued for retry: $m';
          },
        );
        notifyListeners();
        if (failed) {
          _flushTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
            if (_pending.isEmpty) {
              _flushTimer?.cancel();
              _flushTimer = null;
            } else {
              unawaited(_flush());
            }
          });
          return;
        }
      }
      _flushTimer?.cancel();
      _flushTimer = null;
    } finally {
      _flushing = false;
    }
  }

  Future<void> shareOnceManual() async {
    if (!_onShift) {
      _error = 'Check in (Present) before sharing location.';
      notifyListeners();
      return;
    }
    if (!_sharing) {
      _error = 'Turn on location sharing first.';
      notifyListeners();
      return;
    }
    try {
      final pos = await _getCurrentPosition();
      await _publish(pos.latitude, pos.longitude, pos.timestamp, force: true);
    } catch (e) {
      _error = e is TimeoutException
          ? 'No GPS fix arrived within 25 seconds. Turn on Android Location, '
              'allow Location for Chrome, and return to FieldTrack. Tracking '
              'will retry automatically.'
          : 'Could not get your location: $e';
      if (e is TimeoutException) _state = LiveTrackingState.blocked;
      notifyListeners();
    }
  }

  Future<void> _stop(LiveTrackingState next) async {
    await _sub?.cancel(); // also stops the Android foreground service
    _sub = null;
    if (_state != next ||
        (_error != null && next != LiveTrackingState.blocked)) {
      _state = next;
      if (next != LiveTrackingState.blocked) _error = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _flushTimer?.cancel();
    super.dispose();
  }
}
