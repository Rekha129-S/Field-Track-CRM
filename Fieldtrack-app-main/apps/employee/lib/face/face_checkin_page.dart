import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:ft_face/ft_face.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../home/app_shell.dart';
import '../location/fieldtrack_gps.dart';

/// Exact wording shown to the employee.
class _Msg {
  static const verifying = 'Verifying identity';
  static const notRecognized = 'Face verification failed';
}

enum _Phase {
  preflight, // checking session / duplicate / permissions
  scanning, // camera open, face engine running
  verifying, // descriptor sent to the server
  saving, // face verified, writing attendance
  done,
  alreadyCheckedIn,
  notRecognized,
  problem, // permission / models / network / GPS: nothing was recorded
}

class FaceCheckInPage extends StatefulWidget {
  const FaceCheckInPage({
    super.key,
    required this.faceApi,
    this.displayName,
    this.employeeCode,
    this.requireBlink = true,
  });

  final FaceApiClient faceApi;
  final String? displayName;
  final String? employeeCode;
  final bool requireBlink;

  @override
  State<FaceCheckInPage> createState() => _FaceCheckInPageState();
}

class _FaceCheckInPageState extends State<FaceCheckInPage> {
  static const _maxFailedAttempts = 5;
  static const _cooldown = Duration(seconds: 30);

  _Phase _phase = _Phase.preflight;
  String _status = 'Getting ready…';
  String? _detail;
  bool _canOpenSettings = false;
  int _scanGeneration = 0;
  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  Timer? _lockTicker;
  bool _submitting = false; // hard guard against double submission
  double? _distance;
  double? _threshold;

  // GPS is requested in parallel with the camera/engine start so it is ready when the
  // face is verified (instead of adding seconds after the scan).
  Future<_GpsOutcome>? _gps;

  String get _name => (widget.displayName ?? '').trim();

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _lockTicker?.cancel();
    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      setState(fn);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(fn);
    });
  }

  void _problem(String status, String detail, {bool settings = false}) {
    _safeSetState(() {
      _phase = _Phase.problem;
      _status = status;
      _detail = detail;
      _canOpenSettings = settings;
      _submitting = false;
    });
  }

  // ---------------------------------------------------------------- start-up

  Future<void> _start() async {
    if (_lockedUntil != null && DateTime.now().isBefore(_lockedUntil!)) {
      _showLockout();
      return;
    }
    _safeSetState(() {
      _phase = _Phase.preflight;
      _status = 'Getting ready…';
      _detail = null;
      _canOpenSettings = false;
      _submitting = false;
    });

    // 1. Must be signed in.
    if (FtSupabase.client.auth.currentUser == null) {
      _problem('Please sign in again',
          'Your session has ended, so attendance cannot be recorded.');
      return;
    }

    // 2. Duplicate attendance: stop before touching the camera.
    final today = await AttendanceRepository().fetchToday();
    if (!mounted) return;
    var blocked = false;
    today.when(
      ok: (row) {
        if (row != null && row.checkIn != null) {
          blocked = true;
          _safeSetState(() {
            _phase = _Phase.alreadyCheckedIn;
            _status = 'Already checked in today';
            _detail = 'Your attendance for today is already recorded.';
          });
        }
      },
      err: (m) {
        blocked = true;
        _problem(
          'Could not check today’s attendance',
          'Check your internet connection and try again.\n($m)',
        );
      },
    );
    if (blocked) return;

    // 3. Camera permission (Android runtime permission - the WebView cannot ask for it).
    if (!kIsWeb) {
      var permission = await Permission.camera.status;
      if (!permission.isGranted) permission = await Permission.camera.request();
      if (!mounted) return;
      if (!permission.isGranted) {
        _problem(
          'Camera permission needed',
          permission.isPermanentlyDenied
              ? 'Camera access is turned off for FieldTrack. Open Settings, '
                  'allow Camera, then come back and retry.'
              : 'FieldTrack needs the camera to verify your face. Tap Retry and '
                  'choose Allow.',
          settings: permission.isPermanentlyDenied,
        );
        return;
      }
    }

    // 4. GPS in parallel (also surfaces "location off" early, before the scan).
    _gps = _fetchGps();

    _safeSetState(() {
      _phase = _Phase.scanning;
      _status = 'Starting camera…';
      _detail = null;
      _scanGeneration++;
    });
  }

  Future<_GpsOutcome> _fetchGps() async {
    try {
      final p = await getFieldTrackPosition().timeout(
        const Duration(seconds: 25),
        onTimeout: () => throw StateError(
            'Could not get your location in time. Move to an open area and retry.'),
      );
      return _GpsOutcome.ok(p);
    } catch (e) {
      return _GpsOutcome.failed(e is StateError ? e.message.toString() : '$e');
    }
  }

  void _showLockout() {
    _lockTicker?.cancel();
    void tick() {
      final left = _lockedUntil?.difference(DateTime.now()).inSeconds ?? 0;
      if (left <= 0) {
        _lockTicker?.cancel();
        _lockedUntil = null;
        _failedAttempts = 0;
        _safeSetState(() {
          _phase = _Phase.problem;
          _status = 'You can try again now';
          _detail = null;
        });
        return;
      }
      _safeSetState(() {
        _phase = _Phase.notRecognized;
        _status = _Msg.notRecognized;
        _detail = 'Too many unsuccessful attempts. Try again in $left s.';
      });
    }

    tick();
    _lockTicker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  // ----------------------------------------------------------------- capture

  Future<void> _onCapture(FaceCaptureResult capture) async {
    if (!mounted || _submitting || capture.descriptors.isEmpty) return;
    _submitting = true;
    _safeSetState(() {
      _phase = _Phase.verifying;
      _status = _Msg.verifying;
      _detail = null;
    });

    try {
      // Location first: if it is unavailable nothing is verified or recorded.
      final gps = await (_gps ?? _fetchGps());
      if (!mounted) return;
      if (gps.position == null) {
        _problem('Location needed', gps.error ?? 'Turn on location and retry.');
        return;
      }
      final position = gps.position!;
      final verify = await widget.faceApi.verify(
        descriptor: capture.descriptors.first,
        purpose: 'check_in',
        captureImageBase64: capture.photoBase64,
        liveness: capture.liveness ?? const {},
      );
      if (!mounted) return;

      await verify.when(
        ok: (r) async {
          if (r.status == 'already_checked_in') {
            _safeSetState(() {
              _phase = _Phase.alreadyCheckedIn;
              _status = 'Already checked in today';
              _detail = r.message;
              _submitting = false;
            });
            return;
          }
          if (r.status == 'not_enrolled' || r.status == 'revoked') {
            _problem('Face not registered', r.message);
            return;
          }
          if (r.status == 'liveness_failed') {
            _problem('Liveness check failed',
                '${r.message} Blink once while facing the camera, then retry.');
            return;
          }
          if (!r.matched) {
            _onNotRecognized(r.distance, r.threshold);
            return;
          }
          if (r.eventId == null || r.distance == null) {
            _problem('Verification failed',
                'The verification receipt is missing. Please retry.');
            return;
          }

          final currentUserId = FtSupabase.client.auth.currentUser?.id;
          if (currentUserId == null || r.employeeId != currentUserId) {
            _problem(
              'Please sign in again',
              'The verified face does not belong to the current signed-in '
                  'account. Sign out and sign in before retrying.',
            );
            return;
          }

          final registered =
              _name.isNotEmpty ? _name : (r.employeeName ?? '').trim();
          final displayName = registered.isEmpty ? 'Employee' : registered;

          // Assigned-site geofencing is enforced by the database trigger. Do not
          // make the optional assignment lookup a prerequisite for check-in.
          _safeSetState(() {
            _phase = _Phase.saving;
            _status = displayName;
            _detail = null;
            _distance = r.distance;
            _threshold = r.threshold;
          });

          final attendance = await AttendanceRepository().checkInPresent(
            lat: position.latitude,
            lng: position.longitude,
            faceVerifiedAtIso: DateTime.now().toUtc().toIso8601String(),
            faceMatchDistance: r.distance!,
            faceVerifyEventId: r.eventId!,
          );
          if (!mounted) return;
          attendance.when(
            ok: (_) {
              _safeSetState(() {
                _phase = _Phase.done;
                _status = displayName;
                _detail = null;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(displayName)),
              );
              Future<void>.delayed(const Duration(milliseconds: 900), () {
                if (mounted) Navigator.of(context).pop(true);
              });
            },
            err: (m) {
              final dup = m.contains('23505') ||
                  m.toLowerCase().contains('duplicate key') ||
                  m.contains('attendance_daily_employee_date');
              if (dup) {
                _safeSetState(() {
                  _phase = _Phase.alreadyCheckedIn;
                  _status = 'Already checked in today';
                  _detail = 'Your attendance for today is already recorded.';
                  _submitting = false;
                });
              } else {
                _problem('Attendance was not saved', m);
              }
            },
          );
        },
        err: (m) async {
          _problem('Could not verify', m);
        },
      );
    } catch (e) {
      _problem('Could not complete check-in',
          e is StateError ? e.message.toString() : e.toString());
    }
  }

  void _onNotRecognized(double? distance, double threshold) {
    _failedAttempts++;
    _safeSetState(() {
      _distance = distance;
      _threshold = threshold;
      _submitting = false;
    });
    if (_failedAttempts >= _maxFailedAttempts) {
      _lockedUntil = DateTime.now().add(_cooldown);
      _showLockout();
      return;
    }
    _safeSetState(() {
      _phase = _Phase.notRecognized;
      _status = _Msg.notRecognized;
      final employee = _name.isEmpty ? 'your account' : _name;
      _detail =
          'This face did not match the registration for $employee. Check your '
          'lighting and camera position. If needed, replace your face '
          'registration from Profile.';
    });
  }

  // --------------------------------------------------------------------- UI

  Color get _tone {
    switch (_phase) {
      case _Phase.done:
      case _Phase.saving:
        return Colors.green.shade700;
      case _Phase.notRecognized:
      case _Phase.problem:
        return Colors.red.shade700;
      case _Phase.alreadyCheckedIn:
        return Colors.blueGrey.shade700;
      default:
        return Colors.black87;
    }
  }

  IconData get _icon {
    switch (_phase) {
      case _Phase.done:
      case _Phase.saving:
        return Icons.verified_rounded;
      case _Phase.notRecognized:
        return Icons.no_accounts_rounded;
      case _Phase.problem:
        return Icons.error_outline_rounded;
      case _Phase.alreadyCheckedIn:
        return Icons.event_available_rounded;
      case _Phase.verifying:
        return Icons.fingerprint_rounded;
      default:
        return Icons.face_retouching_natural_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final showCamera = _phase == _Phase.scanning;
    final showSpinner = _phase == _Phase.preflight ||
        _phase == _Phase.verifying ||
        _phase == _Phase.saving;
    final canRetry = _phase == _Phase.problem ||
        (_phase == _Phase.notRecognized && _lockedUntil == null);

    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(title: const Text('Check in')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          FtCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_name.isNotEmpty &&
                    _phase != _Phase.saving &&
                    _phase != _Phase.done)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Checking in as “$_name”',
                      style: const TextStyle(color: FtTheme.slate700),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _tone.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: FtAppIcon(_icon, color: _tone, size: 25),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _status,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: _tone,
                                ),
                      ),
                    ),
                    if (showSpinner)
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
                  ],
                ),
                if (_detail != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _detail!,
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.4),
                  ),
                ],
                if (_distance != null &&
                    _threshold != null &&
                    kDebugMode &&
                    (_phase == _Phase.done || _phase == _Phase.saving)) ...[
                  const SizedBox(height: 6),
                  Text(
                    'distance ${_distance!.toStringAsFixed(3)} '
                    '(limit ${_threshold!.toStringAsFixed(3)})',
                    style: const TextStyle(color: Colors.black45, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          if (showCamera) ...[
            const SizedBox(height: 12),
            FacePreviewFrame(
              height: 320,
              child: FaceCaptureWebView(
                key: ValueKey('face-scan-$_scanGeneration'),
                mode: FaceCaptureMode.verify,
                requireBlink: widget.requireBlink,
                onCapture: _onCapture,
                onStatus: (m) {
                  if (_phase == _Phase.scanning) {
                    _safeSetState(() => _status = m);
                  }
                },
                onError: (m) => _problem(
                  'Face scan stopped',
                  m,
                  settings: m.toLowerCase().contains('permission'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.requireBlink
                  ? 'Look at the front camera and blink once when asked. You are '
                      'checked in automatically once your face and liveness are verified.'
                  : 'Center your face and tap Capture photo. Face matching remains '
                      'enabled; blink liveness is off for this demo.',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13),
            ),
          ],
          if (canRetry) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _start,
              icon: const FtAppIcon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
          if (_canOpenSettings) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: openAppSettings,
              icon: const FtAppIcon(Icons.settings),
              label: const Text('Open app settings'),
            ),
          ],
          if (_phase == _Phase.alreadyCheckedIn) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Back to dashboard'),
            ),
          ],
          if (_phase == _Phase.done)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child:
                  FtAppIcon(Icons.check_circle, size: 72, color: Colors.green),
            ),
        ],
      ),
    );
  }
}

class _GpsOutcome {
  const _GpsOutcome._(this.position, this.error);
  factory _GpsOutcome.ok(Position p) => _GpsOutcome._(p, null);
  factory _GpsOutcome.failed(String e) => _GpsOutcome._(null, e);

  final Position? position;
  final String? error;
}
