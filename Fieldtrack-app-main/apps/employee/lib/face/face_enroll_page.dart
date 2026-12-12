import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_face/ft_face.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../home/app_shell.dart';

class FaceEnrollPage extends StatefulWidget {
  const FaceEnrollPage({
    super.key,
    required this.faceApi,
    this.addSamples = false,
    this.displayName,
  });

  final FaceApiClient faceApi;
  final bool addSamples;
  final String? displayName;

  @override
  State<FaceEnrollPage> createState() => _FaceEnrollPageState();
}

class _FaceEnrollPageState extends State<FaceEnrollPage> {
  static const _duplicateFaceMessage =
      'This face is already linked to another employee account. Each employee '
      'must register their own face. If this is a different person, retry with '
      'one person centered in good lighting. If it is the same person, sign in '
      'to the account that already enrolled this face.';

  late final TextEditingController _name;
  bool _consent = false;
  bool _capturing = false;
  bool _busy = false;
  bool _canOpenSettings = false;
  String _status = 'Confirm your name, consent, then open the camera.';
  String? _error;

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

  String _friendlyEnrollError(String message) {
    if (message
        .toLowerCase()
        .contains('duplicate face is already registered')) {
      return _duplicateFaceMessage;
    }
    return message;
  }

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.displayName ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _onCapture(FaceCaptureResult capture) async {
    final descriptors = capture.descriptors;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() {
        _error = 'Enter your name before registering this face.';
        _capturing = false;
      });
      return;
    }
    if (!hasCompleteEnrollmentSamples(
      expectedCount: FtConstants.enrollSampleTarget,
      descriptors: descriptors,
      images: capture.sampleImagesBase64,
      poses: capture.samplePoses,
    )) {
      setState(() {
        _error = 'All four face angles must be captured before registration.';
        _capturing = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _status =
          'Verifying ${capture.sampleImagesBase64.length} face samples for $name…';
    });
    final result = await widget.faceApi.enroll(
      descriptors: descriptors,
      consent: widget.addSamples ? true : _consent,
      addSamples: widget.addSamples,
      captureImagesBase64: capture.sampleImagesBase64,
      capturePoses: capture.samplePoses,
    );
    if (!mounted) return;
    result.when(
      ok: (data) {
        setState(() {
          _busy = false;
          _status = data['message']?.toString() ?? 'Registered';
        });
        Navigator.of(context).pop(true);
      },
      err: (m) {
        setState(() {
          _busy = false;
          _error = _friendlyEnrollError(m);
          _capturing = false;
        });
      },
    );
  }

  Future<void> _openCamera() async {
    if (_capturing || _busy) return;
    if (!kIsWeb) {
      var permission = await Permission.camera.status;
      if (!permission.isGranted) {
        permission = await Permission.camera.request();
      }
      if (!mounted) return;
      if (!permission.isGranted) {
        setState(() {
          _error = permission.isPermanentlyDenied
              ? 'Camera access is blocked for FieldTrack. Open app settings, '
                  'allow Camera, then try again.'
              : 'FieldTrack needs camera permission to register your face. '
                  'Allow access and try again.';
          _canOpenSettings = permission.isPermanentlyDenied;
        });
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _capturing = true;
      _error = null;
      _canOpenSettings = false;
      _status =
          'Camera preview opening… then start the guided four-angle scan.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: Text(widget.addSamples ? 'Add face samples' : 'Register face'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          FtCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: FtTheme.emeraldSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const FtAppIcon(
                        Icons.face_retouching_natural,
                        color: FtTheme.emeraldDark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Register your face',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Frame your forehead to shoulders inside the guide, then follow the '
                  'front, left, right and up pose prompts. All four angles are '
                  'required; blinking is not required for registration.',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.45),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _name,
                  enabled: !_capturing && !_busy,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Employee',
                    helperText: 'Face registration is linked to this account.',
                  ),
                ),
                if (!widget.addSamples)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _consent,
                    onChanged: _capturing || _busy
                        ? null
                        : (v) => setState(() => _consent = v ?? false),
                    title: const Text('I consent to face template enrollment'),
                    subtitle:
                        const Text('Version ${FtConstants.consentVersion}'),
                  ),
                const SizedBox(height: 8),
                Text(
                  _error ?? _status,
                  style: TextStyle(
                    color: _error == null ? null : Colors.red,
                  ),
                ),
                if (_busy) ...[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(),
                ],
                if (_canOpenSettings) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: openAppSettings,
                    icon: const FtAppIcon(Icons.settings),
                    label: const Text('Open app settings'),
                  ),
                ],
                if (!_capturing) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: (_consent || widget.addSamples) &&
                            !_busy &&
                            _name.text.trim().isNotEmpty
                        ? _openCamera
                        : null,
                    icon: const FtAppIcon(Icons.videocam_rounded),
                    label: const Text('Open camera'),
                  ),
                ],
              ],
            ),
          ),
          if (_capturing) ...[
            const SizedBox(height: 12),
            FacePreviewFrame(
              height: 280,
              child: FaceCaptureWebView(
                mode: FaceCaptureMode.enroll,
                requireBlink: false,
                sampleCount: FtConstants.enrollSampleTarget,
                onCapture: _onCapture,
                onStatus: (m) => _safeSetState(() => _status = m),
                onError: (m) => _safeSetState(() {
                  _error = m;
                  _capturing = false;
                }),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
