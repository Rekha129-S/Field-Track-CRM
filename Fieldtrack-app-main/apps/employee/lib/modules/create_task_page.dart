import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';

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
  DateTime _dueDate = DateUtils.dateOnly(DateTime.now());
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;
    setState(() => _dueDate = DateUtils.dateOnly(selected));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await TasksRepository().create(
      title: _title.text,
      priority: _priority,
      dueDate: '${_dueDate.year.toString().padLeft(4, '0')}-'
          '${_dueDate.month.toString().padLeft(2, '0')}-'
          '${_dueDate.day.toString().padLeft(2, '0')}',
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

  String get _dueDateLabel =>
      '${_dueDate.day} ${_months[_dueDate.month - 1]} ${_dueDate.year}';

  @override
  Widget build(BuildContext context) => PremiumFormTheme(
        child: Scaffold(
          appBar: AppBar(title: const Text('Add task')),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                const PremiumFormHeader(
                  title: 'Create a task',
                  subtitle: 'Set a clear goal, priority, and due date.',
                  icon: Icons.add_task,
                  badge: 'TASK',
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  PremiumFormError(message: _error!),
                ],
                const SizedBox(height: 16),
                PremiumSectionCard(
                  title: 'Task details',
                  subtitle: 'Add a title and any helpful notes.',
                  icon: Icons.edit_note_rounded,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _title,
                        textCapitalization: TextCapitalization.sentences,
                        maxLength: 120,
                        decoration: const InputDecoration(
                          labelText: 'Task title *',
                          hintText: 'What needs to be done?',
                          prefixIcon: Icon(Icons.task_alt_rounded),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter a task title'
                                : null,
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _notes,
                        minLines: 3,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          hintText: 'Add context or instructions',
                          alignLabelWithHint: true,
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                PremiumSectionCard(
                  title: 'Priority',
                  subtitle: 'Choose how urgent this task is.',
                  icon: Icons.flag_outlined,
                  child: Row(
                    children: [
                      Expanded(
                        child: _TaskPriorityChoice(
                          label: 'High',
                          icon: Icons.priority_high_rounded,
                          color: const Color(0xFFDC4C5A),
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
                          icon: Icons.schedule_rounded,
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
                          icon: Icons.check_circle_outline_rounded,
                          color: const Color(0xFF15966A),
                          selected: _priority == 'low',
                          onTap: _saving
                              ? null
                              : () => setState(() => _priority = 'low'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                PremiumSectionCard(
                  title: 'Due date',
                  subtitle: 'Choose when this task should be completed.',
                  icon: Icons.calendar_month_outlined,
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : _pickDueDate,
                    icon: const Icon(Icons.event_available_rounded),
                    label: Text(_dueDateLabel),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: PremiumStickyAction(
            label: 'Save task',
            icon: Icons.check_rounded,
            onPressed: _saving ? null : _save,
            isLoading: _saving,
          ),
        ),
      );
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
        color: selected ? color.withValues(alpha: 0.1) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 74,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? color : const Color(0xFFE2E9F3),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(height: 4),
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
        ),
      );
}
