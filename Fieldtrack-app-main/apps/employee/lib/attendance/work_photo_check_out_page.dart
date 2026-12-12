import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../location/fieldtrack_gps.dart';
import '../modules/field_attachment_picker.dart';

class WorkPhotoCheckOutPage extends StatefulWidget {
  const WorkPhotoCheckOutPage({
    super.key,
    required this.attendanceId,
    required this.displayName,
  });

  final String attendanceId;
  final String displayName;

  @override
  State<WorkPhotoCheckOutPage> createState() => _WorkPhotoCheckOutPageState();
}

class _WorkPhotoCheckOutPageState extends State<WorkPhotoCheckOutPage> {
  XFile? _photo;
  Uint8List? _photoBytes;
  String? _uploadedPhotoPath;
  String? _error;
  bool _busy = false;

  Future<void> _capturePhoto() async {
    try {
      final photo = await captureFieldPhoto();
      if (!mounted || photo == null) return;
      final bytes = await photo.readAsBytes();
      if (bytes.isEmpty) throw StateError('The captured photo is empty.');
      setState(() {
        _photo = photo;
        _photoBytes = bytes;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not capture photo: $error');
      }
    }
  }

  Future<void> _submitPhoto() async {
    final photo = _photo;
    if (photo == null) {
      setState(() => _error = 'Capture a checkout photo first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final path = await uploadFieldPhoto(photo, folder: 'checkout');
      if (!mounted) return;
      setState(() => _uploadedPhotoPath = path);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not submit photo: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePhoto() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final path = _uploadedPhotoPath;
      if (path != null) {
        await FtSupabase.client.storage
            .from('fieldtrack-attachments')
            .remove([path]);
      }
      if (!mounted) return;
      setState(() {
        _photo = null;
        _photoBytes = null;
        _uploadedPhotoPath = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not delete photo: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkOut() async {
    final photoPath = _uploadedPhotoPath;
    if (photoPath == null) {
      setState(() => _error = 'Submit a checkout photo before checking out.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final position = await getFieldTrackPosition();
      final worksite = await WorkSitesRepository().assignedToCurrentEmployee();
      if (!mounted) return;
      String? worksiteError;
      worksite.when(
        ok: (site) {
          if (site == null) return;
          final withinFence = FtGeo.isWithinRadius(
            fromLat: position.latitude,
            fromLng: position.longitude,
            toLat: site.latitude,
            toLng: site.longitude,
            radiusMeters: FtConstants.geofenceRadiusMeters,
          );
          if (!withinFence) {
            final distance = FtGeo.distanceMeters(
              position.latitude,
              position.longitude,
              site.latitude,
              site.longitude,
            );
            worksiteError =
                'You are ${distance.round()} metres from the worksite. '
                'Check-out is allowed only within 50 metres.';
          }
        },
        err: (message) => worksiteError = message,
      );
      if (worksiteError != null) throw StateError(worksiteError!);
      final result = await AttendanceRepository().checkOut(
        attendanceId: widget.attendanceId,
        lat: position.latitude,
        lng: position.longitude,
        checkoutPhotoPath: photoPath,
      );
      if (!mounted) return;
      result.when(
        ok: (_) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${widget.displayName} checked out.')),
          );
          Navigator.of(context).pop(true);
        },
        err: (message) => setState(() {
          _busy = false;
          _error = message;
        }),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(title: const Text('Check out')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Checkout photo',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Capture and submit one work photo. Face verification is not required for checkout.',
                  ),
                  const SizedBox(height: 16),
                  if (_photoBytes case final bytes?)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        bytes,
                        height: 220,
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Container(
                      height: 180,
                      decoration: BoxDecoration(
                        color: FtTheme.slate100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: FtAppIcon(
                          Icons.camera_alt_outlined,
                          size: 44,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (_uploadedPhotoPath == null) ...[
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _capturePhoto,
                      icon: const FtAppIcon(Icons.camera_alt_outlined),
                      label: Text(
                          _photo == null ? 'Capture photo' : 'Retake photo'),
                    ),
                    FilledButton.icon(
                      onPressed: _busy || _photo == null ? null : _submitPhoto,
                      icon: const FtAppIcon(Icons.cloud_upload_outlined),
                      label: const Text('Submit photo'),
                    ),
                  ] else ...[
                    const Row(
                      children: [
                        FtAppIcon(Icons.verified, color: Color(0xFF15803D)),
                        SizedBox(width: 8),
                        Text(
                          'Photo submitted',
                          style: TextStyle(
                            color: Color(0xFF15803D),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : _deletePhoto,
                      icon: const FtAppIcon(Icons.delete_outline),
                      label: const Text('Delete photo and upload again'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy || _uploadedPhotoPath == null ? null : _checkOut,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Check out'),
          ),
        ],
      ),
    );
  }
}
