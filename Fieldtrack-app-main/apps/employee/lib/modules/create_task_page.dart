import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart' show FtAppIcon, FtTheme;

import 'premium_form_ui.dart';

class CreateTaskPage extends StatefulWidget {
  const CreateTaskPage({super.key});

  @override
  State<CreateTaskPage> createState() => _CreateTaskPageState();
}

class _CreateTaskPageState extends State<CreateTaskPage> {
  static const _months = [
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

  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  String _priority = 'medium';
  DateTime? _dueDate;
  bool _saving = false;
  String? _error;
  int _notesLength = 0;

  @override
  void initState() {
    super.initState();
    _notes.addListener(_updateNotesLength);
  }

  void _updateNotesLength() {
    if (mounted) setState(() => _notesLength = _notes.text.length);
  }

  @override
  void dispose() {
    _notes.removeListener(_updateNotesLength);
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _dueDate = DateUtils.dateOnly(selected);
      _error = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final dueDate = _dueDate;
    if (dueDate == null) {
      setState(() => _error = 'Choose a due date');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await TasksRepository().create(
      title: _title.text,
      priority: _priority,
      dueDate: '${dueDate.year.toString().padLeft(4, '0')}-'
          '${dueDate.month.toString().padLeft(2, '0')}-'
          '${dueDate.day.toString().padLeft(2, '0')}',
      notes: _notes.text,
    );
    if (!mounted) return;
    result.when(
      ok: (task) => Navigator.of(context).pop(task),
      err: (message) => setState(() {
        _saving = false;
        _error = message;
      }),
    );
  }

  String get _dueDateLabel {
    final dueDate = _dueDate;
    if (dueDate == null) return 'Select date';
    return '${dueDate.day} ${_months[dueDate.month - 1]} ${dueDate.year}';
  }

  void _setQuickDueDate(int daysFromToday) {
    setState(() {
      _dueDate = DateUtils.dateOnly(
        DateTime.now().add(Duration(days: daysFromToday)),
      );
      _error = null;
    });
  }

  void _setEndOfWeek() {
    final today = DateUtils.dateOnly(DateTime.now());
    final daysUntilSunday = (DateTime.sunday - today.weekday) % 7;
    setState(() {
      _dueDate = today.add(Duration(days: daysUntilSunday));
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) => PremiumFormTheme(
        child: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: AppBar(
            toolbarHeight: 66,
            backgroundColor: Theme.of(context).colorScheme.surface,
            foregroundColor: Colors.black,
            iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
            elevation: 0,
            surfaceTintColor: Colors.white,
            titleSpacing: 4,
            leading: IconButton(
              tooltip: 'Back',
              onPressed: () {
                Navigator.of(context).maybePop();
              },
              icon: const FtAppIcon(Icons.arrow_back_rounded,
                  color: Colors.black),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add Task',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Create a new task with details',
                  style: TextStyle(
                    color: premiumFormMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: [
                const _TaskFormArtwork(),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  PremiumFormError(message: _error!),
                ],
                const SizedBox(height: 8),
                const _TaskFieldHeading(
                  title: 'Task Title',
                  isRequired: true,
                ),
                const SizedBox(height: 7),
                TextFormField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    hintText: 'Enter task title...',
                    counterText: '',
                    prefixIcon: FtAppIcon(Icons.edit_rounded),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a task title'
                      : null,
                ),
                const SizedBox(height: 12),
                const _TaskFieldHeading(
                  title: 'Notes (Optional)',
                  icon: Icons.description_outlined,
                ),
                const SizedBox(height: 7),
                TextFormField(
                  controller: _notes,
                  minLines: 3,
                  maxLines: 3,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Add any additional details...',
                    alignLabelWithHint: true,
                    counterText: '',
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '$_notesLength/500',
                    style: const TextStyle(
                      color: premiumFormMuted,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const _TaskFieldHeading(
                  title: 'Priority',
                  icon: Icons.flag_outlined,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _TaskPriorityChoice(
                        label: 'High',
                        icon: Icons.bolt_rounded,
                        color: const Color(0xFFE84259),
                        selected: _priority == 'high',
                        onTap: _saving
                            ? null
                            : () => setState(() => _priority = 'high'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TaskPriorityChoice(
                        label: 'Medium',
                        icon: Icons.access_time_rounded,
                        color: premiumFormBlue,
                        selected: _priority == 'medium',
                        onTap: _saving
                            ? null
                            : () => setState(() => _priority = 'medium'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TaskPriorityChoice(
                        label: 'Low',
                        icon: Icons.check_circle_rounded,
                        color: const Color(0xFF24B875),
                        selected: _priority == 'low',
                        onTap: _saving
                            ? null
                            : () => setState(() => _priority = 'low'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _TaskFieldHeading(
                  title: 'Due Date',
                  icon: Icons.calendar_month_outlined,
                  isRequired: true,
                ),
                const SizedBox(height: 8),
                Material(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: _saving ? null : _pickDueDate,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFDCE4F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _dueDateLabel,
                              style: TextStyle(
                                color: _dueDate == null
                                    ? premiumFormMuted
                                    : premiumFormInk,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          const FtAppIcon(
                            Icons.calendar_month_rounded,
                            color: premiumFormMuted,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _TaskDateShortcut(
                      label: 'Today',
                      selected: _isSameDate(_dueDate, DateTime.now()),
                      onTap: _saving ? null : () => _setQuickDueDate(0),
                    ),
                    _TaskDateShortcut(
                      label: 'Tomorrow',
                      selected: _isSameDate(
                        _dueDate,
                        DateTime.now().add(const Duration(days: 1)),
                      ),
                      onTap: _saving ? null : () => _setQuickDueDate(1),
                    ),
                    _TaskDateShortcut(
                      label: 'This Week',
                      selected: _isSameDate(_dueDate, _endOfWeekDate()),
                      onTap: _saving ? null : _setEndOfWeek,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
          bottomNavigationBar: PremiumStickyAction(
            label: 'Save Task',
            icon: Icons.check_rounded,
            onPressed: _saving ? null : _save,
            isLoading: _saving,
          ),
        ),
      );

  bool _isSameDate(DateTime? date, DateTime other) =>
      date != null &&
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;

  DateTime _endOfWeekDate() {
    final today = DateUtils.dateOnly(DateTime.now());
    return today.add(Duration(days: (DateTime.sunday - today.weekday) % 7));
  }
}

class _TaskPriorityChoice extends StatelessWidget {
  const _TaskPriorityChoice({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? color.withValues(alpha: 0.08) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 60,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? color : const Color(0xFFE2E9F3),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FtAppIcon(icon, size: 20, color: color),
                      const SizedBox(height: 3),
                      Text(
                        label,
                        style: TextStyle(
                          color: selected ? color : premiumFormInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Positioned(
                    top: -1,
                    right: 6,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: const BoxDecoration(
                        color: premiumFormBlue,
                        shape: BoxShape.circle,
                      ),
                      child: const FtAppIcon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _TaskFieldHeading extends StatelessWidget {
  const _TaskFieldHeading({
    required this.title,
    this.icon,
    this.isRequired = false,
  });

  final String title;
  final IconData? icon;
  final bool isRequired;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          if (icon != null) ...[
            FtAppIcon(icon, color: premiumFormBlue, size: 21),
            const SizedBox(width: 10),
          ],
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: title),
                if (isRequired)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(color: Color(0xFFE84259)),
                  ),
              ],
            ),
            style: const TextStyle(
              color: premiumFormInk,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
}

class _TaskDateShortcut extends StatelessWidget {
  const _TaskDateShortcut({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFFE5EEFF) : const Color(0xFFF0F3FA),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? premiumFormBlue : premiumFormInk,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
}

class _TaskFormArtwork extends StatelessWidget {
  const _TaskFormArtwork();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 94,
        width: double.infinity,
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _TaskWavePainter()),
            ),
            const Positioned(
              right: 4,
              top: 0,
              child: _TaskClipboardArtwork(),
            ),
          ],
        ),
      );
}

class _TaskClipboardArtwork extends StatelessWidget {
  const _TaskClipboardArtwork();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 88,
        height: 86,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: 9,
              child: Container(
                width: 70,
                height: 72,
                padding: const EdgeInsets.fromLTRB(9, 15, 8, 7),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: premiumFormBlue, width: 2.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x241765D9),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: const Column(
                  children: [
                    _TaskArtworkLine(checked: true),
                    SizedBox(height: 6),
                    _TaskArtworkLine(checked: true),
                    SizedBox(height: 6),
                    _TaskArtworkLine(checked: false),
                  ],
                ),
              ),
            ),
            Container(
              width: 26,
              height: 13,
              decoration: BoxDecoration(
                color: premiumFormBlue,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x261765D9),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: const FtAppIcon(
                Icons.circle,
                color: Color(0xFF9FC3FF),
                size: 7,
              ),
            ),
          ],
        ),
      );
}

class _TaskArtworkLine extends StatelessWidget {
  const _TaskArtworkLine({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          FtAppIcon(
            checked ? Icons.check_rounded : Icons.circle,
            color: checked ? const Color(0xFF24B875) : const Color(0xFFDCE4F0),
            size: checked ? 12 : 7,
          ),
          const SizedBox(width: 5),
          const Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xFFDCE4F0),
                borderRadius: BorderRadius.all(Radius.circular(3)),
              ),
              child: SizedBox(height: 4),
            ),
          ),
        ],
      );
}

class _TaskWavePainter extends CustomPainter {
  const _TaskWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final backWave = Path()
      ..moveTo(0, size.height * .45)
      ..cubicTo(
        size.width * .22,
        size.height * .05,
        size.width * .34,
        size.height * .88,
        size.width * .58,
        size.height * .48,
      )
      ..cubicTo(
        size.width * .78,
        size.height * .12,
        size.width * .83,
        size.height * .92,
        size.width,
        size.height * .42,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final frontWave = Path()
      ..moveTo(0, size.height * .7)
      ..cubicTo(
        size.width * .27,
        size.height * .3,
        size.width * .35,
        size.height,
        size.width * .62,
        size.height * .62,
      )
      ..cubicTo(
        size.width * .8,
        size.height * .38,
        size.width * .9,
        size.height * .82,
        size.width,
        size.height * .58,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(
        backWave,
        Paint()..color = const Color(0xFFEAF2FF).withValues(alpha: .85),
      )
      ..drawPath(
        frontWave,
        Paint()..color = const Color(0xFFF5F8FF).withValues(alpha: .9),
      );
  }

  @override
  bool shouldRepaint(covariant _TaskWavePainter oldDelegate) => false;
}
