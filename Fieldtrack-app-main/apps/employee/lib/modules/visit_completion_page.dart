import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'field_attachment_picker.dart';

class VisitCompletionPage extends StatefulWidget {
  const VisitCompletionPage({
    super.key,
    required this.visit,
    required this.customer,
    this.onOpenProfile,
    this.onNavigate,
  });

  final VisitItem visit;
  final DistributorItem? customer;
  final VoidCallback? onOpenProfile;
  final ValueChanged<int>? onNavigate;

  @override
  State<VisitCompletionPage> createState() => _VisitCompletionPageState();
}

class _VisitCompletionPageState extends State<VisitCompletionPage> {
  final VisitsRepository _visits = VisitsRepository();
  final TextEditingController _remarks = TextEditingController();
  final List<String> _photoPaths = [];
  String _outcome = 'Successful';
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _remarks.text = widget.visit.remarks;
  }

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  String get _durationLabel {
    final start = DateTime.tryParse(widget.visit.checkIn)?.toLocal();
    final end = DateTime.tryParse(widget.visit.checkOut ?? '')?.toLocal();
    if (start == null || end == null) return '--:--';
    final duration = end.difference(start);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get _visitTimeLabel {
    final visitTime =
        DateTime.tryParse(widget.visit.checkIn)?.toLocal() ?? DateTime.now();
    final hour = visitTime.hour % 12 == 0 ? 12 : visitTime.hour % 12;
    final minute = visitTime.minute.toString().padLeft(2, '0');
    final period = visitTime.hour < 12 ? 'AM' : 'PM';
    return 'Today, $hour:$minute $period';
  }

  Future<void> _addPhoto() async {
    if (_submitting) return;
    try {
      final photo = await captureFieldPhoto();
      if (!mounted || photo == null) return;
      final path = await uploadFieldPhoto(
        photo,
        folder: 'visits/${widget.visit.id}/completion',
      );
      if (!mounted) {
        await FtSupabase.client.storage
            .from('fieldtrack-attachments')
            .remove([path]);
        return;
      }
      setState(() => _photoPaths.add(path));
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not add photo: $error');
    }
  }

  Future<void> _removePhoto(String path) async {
    setState(() => _photoPaths.remove(path));
    await FtSupabase.client.storage
        .from('fieldtrack-attachments')
        .remove([path]);
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await _visits.updateVisitCompletion(
        visitId: widget.visit.id,
        outcome: _outcome,
        remarks: _remarks.text.trim(),
        sitePhotoPath: _photoPaths.isEmpty
            ? widget.visit.sitePhotoPath
            : _photoPaths.first,
        completionPhotoPaths: _photoPaths,
      );
      if (!mounted) return;
      String? submitError;
      result.when(
        ok: (_) {},
        err: (message) => submitError = message,
      );
      if (submitError != null) throw StateError(submitError!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Visit submitted successfully.')),
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _navigate(int index) {
    Navigator.of(context).pop();
    widget.onNavigate?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1768F2),
        foregroundColor: Colors.white,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(Icons.arrow_back_rounded),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: 2,
        onDestinationSelected: _navigate,
        destinations: const [
          NavigationDestination(
              icon: FtAppIcon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
              icon: FtAppIcon(Icons.groups_outlined), label: 'Leads'),
          NavigationDestination(
              icon: FtAppIcon(Icons.location_on_outlined), label: 'Visits'),
          NavigationDestination(
              icon: FtAppIcon(Icons.handshake_outlined), label: 'Deals'),
          NavigationDestination(
              icon: FtAppIcon(Icons.menu_rounded), label: 'More'),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFDDE6F4)),
                ),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 23,
                      backgroundColor: Color(0xFF12A478),
                      foregroundColor: Colors.white,
                      child: FtAppIcon(Icons.check_rounded, size: 34),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Visit in Progress Completed!',
                      style: TextStyle(
                        color: Color(0xFF10214A),
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Your visit has been recorded successfully',
                      style: TextStyle(
                        color: Color(0xFF60708E),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        FtAppIcon(Icons.description_rounded,
                            color: Color(0xFF1768F2)),
                        SizedBox(width: 8),
                        Text(
                          'Visit Summary',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF10214A),
                            fontSize: 16,
                          ),
                        ),
                        Spacer(),
                        Text(
                          'View Details',
                          style: TextStyle(
                            color: Color(0xFF1768F2),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _SummaryGrid(
                      items: [
                        _SummaryItem(
                          icon: Icons.business_rounded,
                          title: 'Client',
                          value: customer?.name ?? widget.visit.distributorName,
                          color: const Color(0xFF1768F2),
                        ),
                        _SummaryItem(
                          icon: Icons.schedule_rounded,
                          title: 'Duration',
                          value: _durationLabel,
                          color: const Color(0xFF1768F2),
                        ),
                        const _SummaryItem(
                          icon: Icons.location_on_rounded,
                          title: 'Location Verified',
                          value: 'GPS recorded',
                          color: Color(0xFF12A478),
                        ),
                        _SummaryItem(
                          icon: Icons.calendar_month_rounded,
                          title: 'Visit Time',
                          value: _visitTimeLabel,
                          color: const Color(0xFF1768F2),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        FtAppIcon(Icons.handshake_rounded,
                            color: Color(0xFF1768F2)),
                        SizedBox(width: 8),
                        Text(
                          'Meeting Outcome',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF10214A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final outcome in const [
                          'Successful',
                          'Follow-up',
                          'Not Interested',
                          'Other',
                        ])
                          ChoiceChip(
                            label: Text(outcome),
                            selected: _outcome == outcome,
                            selectedColor: outcome == 'Successful'
                                ? const Color(0xFF1768F2)
                                : const Color(0xFFDDEBFF),
                            labelStyle: TextStyle(
                              color:
                                  _outcome == outcome && outcome == 'Successful'
                                      ? Colors.white
                                      : const Color(0xFF263B66),
                              fontWeight: FontWeight.w700,
                            ),
                            onSelected: (_) =>
                                setState(() => _outcome = outcome),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        FtAppIcon(Icons.description_outlined,
                            color: Color(0xFF1768F2)),
                        SizedBox(width: 8),
                        Text(
                          'Remarks',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF10214A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _remarks,
                      enabled: !_submitting,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText: 'Add visit remarks',
                        filled: true,
                        fillColor: Color(0xFFF7F9FD),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        FtAppIcon(Icons.photo_library_outlined,
                            color: Color(0xFF1768F2)),
                        SizedBox(width: 8),
                        Text(
                          'Add Photos (Optional)',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF10214A),
                          ),
                        ),
                        Spacer(),
                        Text(
                          '+ Add',
                          style: TextStyle(
                            color: Color(0xFF1768F2),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _submitting ? null : _addPhoto,
                      icon: const FtAppIcon(Icons.add_a_photo_outlined),
                      label: const Text('Add photo'),
                    ),
                    if (_photoPaths.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final path in _photoPaths)
                            Stack(
                              children: [
                                Container(
                                  width: 92,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAF0FA),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: const FtAppIcon(
                                    Icons.image_rounded,
                                    color: Color(0xFF1768F2),
                                    size: 38,
                                  ),
                                ),
                                Positioned(
                                  right: 2,
                                  top: 2,
                                  child: InkWell(
                                    onTap: () => _removePhoto(path),
                                    child: CircleAvatar(
                                      radius: 12,
                                      backgroundColor:
                                          Theme.of(context).colorScheme.surface,
                                      child: FtAppIcon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: Color(0xFFCF123C),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFCF123C)),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const FtAppIcon(Icons.check_rounded),
                  label: Text(_submitting ? 'Submitting…' : 'Submit Visit'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1768F2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => _navigate(0),
                icon: const FtAppIcon(Icons.home_rounded),
                label: const Text('Back to Dashboard'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.items});
  final List<_SummaryItem> items;

  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.25,
        children: items,
      );
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          FtAppIcon(icon, color: color, size: 28),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF60708E),
                  ),
                ),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF10214A),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}
