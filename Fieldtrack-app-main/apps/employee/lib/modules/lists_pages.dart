import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:latlong2/latlong.dart';

import 'add_visit_page.dart';
import 'active_visit_page.dart';
import 'create_flows.dart';
import 'create_task_page.dart';
import '../home/app_shell.dart';
import 'premium_form_ui.dart';
import 'visit_route_map.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  List<TaskItem> _items = [];
  String? _error;
  bool _loading = true;
  bool _showAllTasks = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await TasksRepository().listMine();
    if (!mounted) return;
    r.when(
      ok: (list) => setState(() {
        _items = list;
        _loading = false;
        _error = null;
      }),
      err: (m) => setState(() {
        _error = m;
        _loading = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final openTasks = _items
        .where((task) => task.status != 'completed')
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final completedTasks = _items
        .where((task) => task.status == 'completed')
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final upcomingTasks = openTasks.where((task) {
      final due = DateTime.tryParse(task.dueDate);
      return due != null &&
          DateTime(due.year, due.month, due.day).isAfter(todayDate);
    }).toList();
    final visibleTasks =
        _showAllTasks ? openTasks : openTasks.take(3).toList(growable: false);
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1454D1),
        foregroundColor: Colors.white,
        title: const Text(
          'Tasks',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh tasks',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _TaskCountCard(
                          label: 'Total',
                          value: '${_items.length}',
                          icon: Icons.assignment_rounded,
                          color: const Color(0xFF1454D1),
                          background: const Color(0xFFEAF1FF),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TaskCountCard(
                          label: 'High',
                          value:
                              '${_items.where((task) => task.priority.toLowerCase() == 'high').length}',
                          icon: Icons.priority_high_rounded,
                          color: const Color(0xFFEF5A61),
                          background: const Color(0xFFFFECEC),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TaskCountCard(
                          label: 'Medium',
                          value:
                              '${_items.where((task) => task.priority.toLowerCase() == 'medium').length}',
                          icon: Icons.schedule_rounded,
                          color: const Color(0xFF2475FF),
                          background: const Color(0xFFEAF3FF),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _TaskCountCard(
                          label: 'Low',
                          value:
                              '${_items.where((task) => task.priority.toLowerCase() == 'low').length}',
                          icon: Icons.check_circle_rounded,
                          color: const Color(0xFF16A765),
                          background: const Color(0xFFE9F8F0),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _createTask,
                    icon: const Icon(Icons.add_task),
                    label: const Text('Add task'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_error != null) _ErrorCard(message: _error!),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'My Tasks',
                          style: TextStyle(
                            color: Color(0xFF10214A),
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (openTasks.length > 3)
                        TextButton.icon(
                          onPressed: () => setState(
                            () => _showAllTasks = !_showAllTasks,
                          ),
                          icon: Icon(
                            _showAllTasks
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.arrow_forward_rounded,
                            size: 17,
                          ),
                          label: Text(_showAllTasks ? 'Show Less' : 'View All'),
                        ),
                    ],
                  ),
                  if (openTasks.isEmpty && _error == null)
                    const _EmptyCard(
                      icon: Icons.task_alt_outlined,
                      title: 'No tasks assigned',
                      message: 'New tasks assigned to you will appear here.',
                    ),
                  ...visibleTasks.map(
                    (task) => _TaskListCard(
                      task: task,
                      onStatusChanged: (value) =>
                          _updateTaskStatus(task, value),
                    ),
                  ),
                  if (upcomingTasks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Upcoming Tasks',
                      style: TextStyle(
                        color: Color(0xFF10214A),
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...upcomingTasks.take(3).map(
                          (task) => _TaskListCard(
                            task: task,
                            onStatusChanged: (value) =>
                                _updateTaskStatus(task, value),
                          ),
                        ),
                  ],
                  if (completedTasks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Completed',
                      style: TextStyle(
                        color: Color(0xFF10214A),
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...completedTasks.map(
                      (task) => _TaskListCard(
                        task: task,
                        onStatusChanged: (value) =>
                            _updateTaskStatus(task, value),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Future<void> _createTask() async {
    final created = await Navigator.of(context).push<TaskItem>(
      MaterialPageRoute(builder: (_) => const CreateTaskPage()),
    );
    if (!mounted || created == null) return;
    await _load();
  }

  Future<void> _updateTaskStatus(TaskItem task, String value) async {
    final result = await TasksRepository().updateStatus(task.id, value);
    if (!mounted) return;
    result.when(
      ok: (_) => _load(),
      err: (message) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update task: $message')),
      ),
    );
  }
}

class _TaskCountCard extends StatelessWidget {
  const _TaskCountCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        height: 91,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 5),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: .1)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                color: Color(0xFF10214A),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}

class _TaskListCard extends StatelessWidget {
  const _TaskListCard({
    required this.task,
    required this.onStatusChanged,
  });

  final TaskItem task;
  final ValueChanged<String> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final priority = task.priority.toLowerCase();
    final color = priority == 'high'
        ? const Color(0xFFEF5A61)
        : priority == 'medium'
            ? const Color(0xFF2475FF)
            : const Color(0xFF16A765);
    final due = DateTime.tryParse(task.dueDate);
    final dueText = due == null ? task.dueDate : _shortDate(task.dueDate);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E9FA)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 10, 8, 8),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        task.status == 'completed'
                            ? Icons.check_rounded
                            : Icons.assignment_rounded,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF10214A),
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_titleCase(task.priority)} · Due $dueText',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: color,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          DropdownButton<String>(
                            value: task.status,
                            isDense: true,
                            underline: const SizedBox.shrink(),
                            items: const [
                              DropdownMenuItem(
                                value: 'pending',
                                child: Text('Pending'),
                              ),
                              DropdownMenuItem(
                                value: 'in_progress',
                                child: Text('In progress'),
                              ),
                              DropdownMenuItem(
                                value: 'completed',
                                child: Text('Completed'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) onStatusChanged(value);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<NotificationItem> _items = [];
  String? _error;
  bool _loading = true;
  bool _unreadOnly = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await NotificationsRepository().listMine();
    if (!mounted) return;
    r.when(
      ok: (list) => setState(() {
        _items = list;
        _loading = false;
      }),
      err: (m) => setState(() {
        _error = m;
        _loading = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount =
        _items.where((notification) => !notification.isRead).length;
    final visible = _unreadOnly
        ? _items.where((notification) => !notification.isRead).toList()
        : _items;
    return PremiumFormTheme(
      child: Scaffold(
        appBar: AppBar(title: const Text('Alerts')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  children: [
                    PremiumFormHeader(
                      title: 'Your alerts',
                      subtitle: unreadCount == 0
                          ? 'You are all caught up with the latest updates.'
                          : 'You have $unreadCount unread '
                              '${unreadCount == 1 ? 'update' : 'updates'}.',
                      icon: Icons.notifications_active_rounded,
                      badge:
                          unreadCount == 0 ? 'ALL CLEAR' : '$unreadCount NEW',
                    ),
                    const SizedBox(height: 16),
                    PremiumSectionCard(
                      title: 'Notifications',
                      subtitle: 'Updates and activity from your workspace.',
                      icon: Icons.notifications_outlined,
                      child: _AlertFilterTabs(
                        unreadOnly: _unreadOnly,
                        allCount: _items.length,
                        unreadCount: unreadCount,
                        onChanged: (value) =>
                            setState(() => _unreadOnly = value),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      PremiumFormError(message: _error!),
                    ],
                    if (visible.isEmpty && _error == null) ...[
                      const SizedBox(height: 14),
                      _AlertsEmptyState(allCaughtUp: _unreadOnly),
                    ],
                    if (visible.isNotEmpty) const SizedBox(height: 14),
                    ...visible.map(
                      (notification) => _AlertNotificationCard(
                        notification: notification,
                        onTap: notification.isRead
                            ? null
                            : () async {
                                final result = await NotificationsRepository()
                                    .markRead(notification.id);
                                if (!context.mounted) return;
                                result.when(
                                  ok: (_) => _load(),
                                  err: (message) =>
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Could not mark as read: $message',
                                      ),
                                    ),
                                  ),
                                );
                              },
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _AlertFilterTabs extends StatelessWidget {
  const _AlertFilterTabs({
    required this.unreadOnly,
    required this.allCount,
    required this.unreadCount,
    required this.onChanged,
  });

  final bool unreadOnly;
  final int allCount;
  final int unreadCount;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F3FA),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            _AlertFilterTab(
              label: 'All',
              count: allCount,
              icon: Icons.inbox_rounded,
              selected: !unreadOnly,
              onTap: () => onChanged(false),
            ),
            _AlertFilterTab(
              label: 'Unread',
              count: unreadCount,
              icon: Icons.mark_email_unread_rounded,
              selected: unreadOnly,
              onTap: () => onChanged(true),
            ),
          ],
        ),
      );
}

class _AlertFilterTab extends StatelessWidget {
  const _AlertFilterTab({
    required this.label,
    required this.count,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(13),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(13),
                boxShadow: selected
                    ? const [
                        BoxShadow(
                          color: Color(0x1217253D),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 17,
                    color: selected ? premiumFormBlue : premiumFormMuted,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? premiumFormBlue : premiumFormMuted,
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFEAF0FF)
                          : const Color(0xFFE3E8F0),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        color: selected ? premiumFormBlue : premiumFormMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _AlertNotificationCard extends StatelessWidget {
  const _AlertNotificationCard({
    required this.notification,
    required this.onTap,
  });

  final NotificationItem notification;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isUnread = !notification.isRead;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: isUnread ? 1.5 : 0.5,
      shadowColor: const Color(0x161454D1),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isUnread ? const Color(0xFFC9D8F8) : const Color(0xFFE4EAF2),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: isUnread
                      ? const LinearGradient(
                          colors: [Color(0xFFE7EEFF), Color(0xFFF0ECFF)],
                        )
                      : null,
                  color: isUnread ? null : const Color(0xFFF1F4F8),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  isUnread
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                  color: isUnread ? premiumFormBlue : premiumFormMuted,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              color: premiumFormInk,
                              fontSize: 14,
                              height: 1.3,
                              fontWeight:
                                  isUnread ? FontWeight.w800 : FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isUnread) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: const BoxDecoration(
                              color: premiumFormBlue,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (notification.body.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        notification.body,
                        style: const TextStyle(
                          color: premiumFormMuted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: premiumFormMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            notification.createdAt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: premiumFormMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (!isUnread)
                          const Text(
                            'READ',
                            style: TextStyle(
                              color: premiumFormMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertsEmptyState extends StatelessWidget {
  const _AlertsEmptyState({required this.allCaughtUp});

  final bool allCaughtUp;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 26),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE2E9F3)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C17365F),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            SizedBox(
              width: 108,
              height: 108,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFFEAF0FF), Color(0xFFF2EDFF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Icon(
                    allCaughtUp
                        ? Icons.notifications_none_rounded
                        : Icons.mark_email_read_rounded,
                    size: 46,
                    color: premiumFormBlue,
                  ),
                  Positioned(
                    right: 4,
                    bottom: 7,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE0E7F2)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x1617253D),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        allCaughtUp
                            ? Icons.check_rounded
                            : Icons.auto_awesome_rounded,
                        size: 18,
                        color: premiumFormPurple,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              allCaughtUp ? 'All caught up' : 'No notifications',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: premiumFormInk,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              allCaughtUp
                  ? 'There are no unread notifications right now.'
                  : 'New alerts and updates will appear here.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: premiumFormMuted,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
        ),
      );
}

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({super.key, this.attendanceId, this.expenseDate});

  final String? attendanceId;
  final String? expenseDate;

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  List<ExpenseItem> _items = [];
  String? _error;
  bool _loading = true;
  String _selectedStatus = 'all';
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _selectedMonth = DateTime(today.year, today.month);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await ExpensesRepository().listMine();
    if (!mounted) return;
    r.when(
      ok: (list) => setState(() {
        _items = list;
        _loading = false;
        _error = null;
      }),
      err: (m) => setState(() {
        _error = m;
        _loading = false;
      }),
    );
  }

  Future<void> _add() async {
    final id = widget.attendanceId;
    final date = widget.expenseDate;
    if (id == null || date == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Mark Present attendance first to add an expense.')),
      );
      return;
    }
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateExpensePage(attendanceId: id, expenseDate: date),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _selectMonth() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDatePickerMode: DatePickerMode.year,
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedMonth = DateTime(selected.year, selected.month);
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isCurrentMonth =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;
    final monthItems = _items.where((expense) {
      final date = DateTime.tryParse(expense.expenseDate);
      return date != null &&
          date.year == _selectedMonth.year &&
          date.month == _selectedMonth.month;
    }).toList();
    final total = monthItems.fold<double>(
      0,
      (sum, expense) => sum + expense.amount,
    );
    final visible = _selectedStatus == 'all'
        ? monthItems
        : monthItems
            .where(
              (expense) =>
                  expense.approvalStatus.toLowerCase() == _selectedStatus,
            )
            .toList();
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1454D1),
        foregroundColor: Colors.white,
        title: const Text(
          'Expenses',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        backgroundColor: const Color(0xFF1454D1),
        foregroundColor: Colors.white,
        elevation: 5,
        shape: const CircleBorder(),
        tooltip: 'Add expense',
        child: const Icon(Icons.add_rounded, size: 38),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 15, 16, 16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFDCEEFF), Color(0xFFC9E1FB)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 58,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD4E8FF),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            color: Color(0xFF1454D1),
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'My Expenses',
                                style: TextStyle(
                                  color: Color(0xFF101820),
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              InkWell(
                                onTap: _selectMonth,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 3),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        isCurrentMonth
                                            ? 'This Month'
                                            : '${_monthLabel(_selectedMonth.month)} ${_selectedMonth.year}',
                                        style: const TextStyle(
                                          color: Color(0xFF536070),
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: Color(0xFF536070),
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _expenseCurrency(total),
                              style: const TextStyle(
                                color: Color(0xFF101820),
                                fontSize: 23,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Text(
                              'Total Expenses',
                              style: TextStyle(
                                color: Color(0xFF536070),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_error != null) _ErrorCard(message: _error!),
                  Row(
                    children: [
                      for (final filter in const [
                        (id: 'all', label: 'All'),
                        (id: 'pending', label: 'Pending'),
                        (id: 'approved', label: 'Approved'),
                        (id: 'rejected', label: 'Rejected'),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: ChoiceChip(
                              showCheckmark: false,
                              label: Center(child: Text(filter.label)),
                              selected: _selectedStatus == filter.id,
                              onSelected: (_) =>
                                  setState(() => _selectedStatus = filter.id),
                              selectedColor: const Color(0xFF1454D1),
                              backgroundColor: const Color(0xFFE6EAF1),
                              labelStyle: TextStyle(
                                color: _selectedStatus == filter.id
                                    ? Colors.white
                                    : const Color(0xFF202735),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                              shape: const StadiumBorder(),
                              side: BorderSide.none,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 8,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (monthItems.isEmpty && _error == null)
                    const _EmptyCard(
                      icon: Icons.receipt_long_outlined,
                      title: 'No expenses submitted',
                      message:
                          'Expenses submitted for this month will appear here.',
                    ),
                  if (monthItems.isNotEmpty && visible.isEmpty)
                    const _EmptyCard(
                      icon: Icons.filter_alt_off_rounded,
                      title: 'No matching expenses',
                      message: 'Try a different approval status filter.',
                    ),
                  ...visible.map(
                    (expense) => _ExpenseListCard(expense: expense),
                  ),
                ],
              ),
            ),
    );
  }
}

class _ExpenseListCard extends StatelessWidget {
  const _ExpenseListCard({required this.expense});

  final ExpenseItem expense;

  @override
  Widget build(BuildContext context) {
    final categoryColor = _expenseColor(expense.category);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1,
      shadowColor: const Color(0x1410214A),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E7EF)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 62,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: categoryColor.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                _expenseIcon(expense.category),
                color: categoryColor,
                size: 31,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _expenseCategoryLabel(expense.category),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF111820),
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        color: Color(0xFF58616D),
                        size: 16,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          _expenseDateLabel(expense.expenseDate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF505762),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (expense.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      expense.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF78808A),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _expenseCurrency(expense.amount),
                  style: const TextStyle(
                    color: Color(0xFF111820),
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                _ExpenseStatusPill(status: expense.approvalStatus),
                if (expense.receiptPath.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  const Icon(
                    Icons.attach_file_rounded,
                    color: Color(0xFF687384),
                    size: 15,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpenseStatusPill extends StatelessWidget {
  const _ExpenseStatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final color = switch (normalized) {
      'approved' => const Color(0xFF168328),
      'rejected' => const Color(0xFFD52B28),
      _ => const Color(0xFFDB7100),
    };
    final icon = switch (normalized) {
      'approved' => Icons.check_rounded,
      'rejected' => Icons.cancel_outlined,
      _ => Icons.access_time_rounded,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 4),
          Text(
            _titleCase(normalized),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

Color _expenseColor(String category) => switch (category.toLowerCase()) {
      'fuel' || 'petrol' => const Color(0xFF1762B2),
      'food' => const Color(0xFF9A5A24),
      'travel' => const Color(0xFF7657A5),
      'hotel' || 'lodging' => const Color(0xFF218C70),
      _ => const Color(0xFF1454D1),
    };

String _expenseCategoryLabel(String category) {
  final normalized = category.toLowerCase();
  if (normalized == 'fuel') return 'Petrol';
  if (normalized == 'travel') return 'Travel';
  return _titleCase(category);
}

String _expenseCurrency(double amount) =>
    '₹${amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 2)}';

String _expenseDateLabel(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  return '${date.day.toString().padLeft(2, '0')} '
      '${_monthLabel(date.month).substring(0, 3)} ${date.year}';
}

class VisitsPage extends StatefulWidget {
  const VisitsPage({
    super.key,
    this.attendanceId,
    this.onOpenProfile,
    this.onNavigate,
    this.onModuleNavigate,
  });

  final String? attendanceId;
  final VoidCallback? onOpenProfile;
  final ValueChanged<int>? onNavigate;
  final ValueChanged<int>? onModuleNavigate;

  @override
  State<VisitsPage> createState() => _VisitsPageState();
}

class _VisitsPageState extends State<VisitsPage> {
  List<VisitItem> _items = [];
  List<VisitItem> _todayItems = [];
  List<DistributorItem> _customers = [];
  String? _error;
  String _placeFilter = '';
  String _statusFilter = 'all';
  String _dateFilter = 'all';
  DateTime? _selectedVisitDate;
  bool _showMap = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await VisitsRepository().listMine(limit: 1000);
    final todayResult = widget.attendanceId == null
        ? null
        : await VisitsRepository().listForAttendance(widget.attendanceId!);
    final customersResult = await DistributorsRepository().listMine();
    if (!mounted) return;
    List<DistributorItem> customers = [];
    String? customerError;
    customersResult.when(
      ok: (list) => customers = list,
      err: (message) =>
          customerError = 'Customer details unavailable: $message',
    );
    r.when(
      ok: (list) => setState(() {
        _items = list;
        _customers = customers;
        _placeFilter = '';
        _loading = false;
        _error = customerError;
      }),
      err: (m) => setState(() {
        _error = m;
        _loading = false;
      }),
    );
    todayResult?.when(
      ok: (visits) => setState(() => _todayItems = visits),
      err: (message) => setState(() {
        _error = _error == null ? message : '$_error\n$message';
      }),
    );
  }

  String _fromPlaceFor(VisitItem visit) {
    final place = visit.fromPlaceName.trim();
    if (place.isNotEmpty) return place;
    return visit.checkInLat != null && visit.checkInLng != null
        ? 'Starting location (GPS)'
        : 'Starting location';
  }

  String _toPlaceFor(VisitItem visit) {
    final place = visit.toPlaceName.trim();
    if (place.isNotEmpty) return place;
    if (visit.toPlaceAddress.trim().isNotEmpty) {
      return visit.toPlaceAddress.trim();
    }
    for (final customer in _customers) {
      if (customer.id == visit.distributorId) {
        if (customer.address.trim().isNotEmpty) return customer.address.trim();
        if (customer.city.trim().isNotEmpty) return customer.city.trim();
        break;
      }
    }
    return visit.distributorName;
  }

  List<String> _placeOptions(Iterable<VisitItem> visits) {
    final places = visits
        .expand((visit) => [_fromPlaceFor(visit), _toPlaceFor(visit)])
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return places;
  }

  List<VisitItem> _filterPlaces(Iterable<VisitItem> visits) =>
      visits.where((visit) {
        return _placeFilter.isEmpty ||
            _fromPlaceFor(visit) == _placeFilter ||
            _toPlaceFor(visit) == _placeFilter;
      }).toList();

  bool _isToday(VisitItem visit) {
    final checkIn = DateTime.tryParse(visit.checkIn)?.toLocal();
    if (checkIn == null) return false;
    final now = DateTime.now();
    return checkIn.year == now.year &&
        checkIn.month == now.month &&
        checkIn.day == now.day;
  }

  void _clearPlaceFilter() => setState(() => _placeFilter = '');

  Future<void> _start() async {
    final id = widget.attendanceId;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Check in before starting a visit.')),
      );
      return;
    }
    if (_todayItems.length >= FtConstants.maxVisitsPerDay ||
        _todayItems.any((visit) => visit.isOpen)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Finish the open visit before starting another.'),
        ),
      );
      return;
    }
    final visit = await Navigator.of(context).push<VisitItem>(
      MaterialPageRoute(
        builder: (_) => StartVisitPage(
          attendanceId: id,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (visit == null || !mounted) return;
    await _load();
    if (mounted) await _openActiveVisit(visit);
  }

  Future<void> _add() async {
    final id = widget.attendanceId;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Check in before adding a visit.')),
      );
      return;
    }
    if (_todayItems.length >= FtConstants.maxVisitsPerDay) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daily visit limit reached (max 5).')),
      );
      return;
    }
    if (_todayItems.any((visit) => visit.isOpen)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Finish the open visit before adding another.'),
        ),
      );
      return;
    }
    final visit = await Navigator.of(context).push<VisitItem>(
      MaterialPageRoute(
        builder: (_) => AddVisitPage(
          attendanceId: id,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (visit == null || !mounted) return;
    await _load();
    if (visit.isOpen && mounted) await _openActiveVisit(visit);
  }

  Future<void> _openActiveVisit(VisitItem visit) async {
    final ended = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ActiveVisitPage(
          visit: visit,
          onOpenProfile: widget.onOpenProfile,
          onNavigate: widget.onNavigate,
        ),
      ),
    );
    if (ended == true && mounted) await _load();
  }

  Future<void> _checkout(VisitItem v) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CheckOutVisitPage(
          visit: v,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _showDetails(VisitItem visit) async {
    final customers = _customers.where(
      (customer) => customer.id == visit.distributorId,
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _VisitDetailsPage(
          visit: visit,
          customer: customers.isEmpty ? null : customers.first,
          preview: visit.id.startsWith('preview-'),
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
  }

  String _visitStatus(VisitItem visit) => _visitStatusFor(visit);

  bool _matchesDate(VisitItem visit) {
    if (_dateFilter == 'today') return _isToday(visit);
    final selectedDate = _selectedVisitDate;
    if (_dateFilter != 'date' || selectedDate == null) return true;
    final checkIn = DateTime.tryParse(visit.checkIn)?.toLocal();
    return checkIn != null &&
        checkIn.year == selectedDate.year &&
        checkIn.month == selectedDate.month &&
        checkIn.day == selectedDate.day;
  }

  Future<void> _selectVisitDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedVisitDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _dateFilter = 'date';
      _selectedVisitDate = selected;
    });
  }

  @override
  Widget build(BuildContext context) {
    final preview = !_loading && _items.isEmpty;
    final sourceItems = preview ? _previewVisitExamples() : _items;
    final visibleItems = _filterPlaces(sourceItems).where((visit) {
      final matchesStatus =
          _statusFilter == 'all' || _visitStatus(visit) == _statusFilter;
      return matchesStatus && _matchesDate(visit);
    }).toList();
    final places = _placeOptions(sourceItems);
    final openVisits = visibleItems
        .where((visit) => _visitStatus(visit) == 'in_progress')
        .length;
    final statusCounts = <String, int>{
      'all': sourceItems.length,
      for (final status in ['completed', 'upcoming', 'in_progress'])
        status:
            sourceItems.where((visit) => _visitStatus(visit) == status).length,
    };

    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: const Text('Visits'),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 600
          ? FieldTrackMainNavigationBar(
              selectedIndex: 2,
              onDestinationSelected: (index) {
                if (index == 2) return;
                if (widget.onModuleNavigate != null) {
                  widget.onModuleNavigate!(index);
                } else if (index == 0) {
                  Navigator.of(context).maybePop();
                }
              },
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                children: [
                  _ModuleSummary(
                    icon: Icons.storefront_outlined,
                    title: 'Field visits',
                    subtitle: '${visibleItems.length} visits shown · '
                        '$openVisits open',
                    color: FtTheme.emerald,
                  ),
                  if (preview) ...[
                    const SizedBox(height: 8),
                    const FtStatusChip(
                      label: 'PREVIEW EXAMPLES · NOT SAVED',
                      ok: false,
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 70,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: 4,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        const categories = [
                          (id: 'all', label: 'All visits'),
                          (id: 'completed', label: 'Completed'),
                          (id: 'upcoming', label: 'Upcoming'),
                          (id: 'in_progress', label: 'In progress'),
                        ];
                        final category = categories[index];
                        return FtCountFilterCard(
                          label: category.label,
                          count: statusCounts[category.id] ?? 0,
                          selected: _statusFilter == category.id,
                          onTap: () =>
                              setState(() => _statusFilter = category.id),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _dateFilter,
                          decoration: const InputDecoration(
                            labelText: 'Date',
                            prefixIcon: Icon(Icons.calendar_today_outlined),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: 'all',
                              child: Text('All dates'),
                            ),
                            const DropdownMenuItem(
                              value: 'today',
                              child: Text('Today'),
                            ),
                            DropdownMenuItem(
                              value: 'date',
                              child: Text(
                                _selectedVisitDate == null
                                    ? 'Choose date'
                                    : _dateOnly(
                                        _selectedVisitDate!.toIso8601String(),
                                      ),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            if (value == 'date') {
                              unawaited(_selectVisitDate());
                            } else {
                              setState(() => _dateFilter = value ?? 'all');
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.view_list_outlined),
                            label: Text('List'),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.map_outlined),
                            label: Text('Map'),
                          ),
                        ],
                        selected: {_showMap},
                        onSelectionChanged: (selection) =>
                            setState(() => _showMap = selection.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _start,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Start Visit'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _add,
                          icon: const Icon(Icons.add_location_alt_outlined),
                          label: const Text('Add Visit'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FtCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Filter visit history by place',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _placeFilter,
                          decoration: const InputDecoration(
                            labelText: 'Place',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('All places'),
                            ),
                            ...places.map(
                              (place) => DropdownMenuItem(
                                value: place,
                                child: Text(
                                  place,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _placeFilter = value ?? ''),
                        ),
                        if (_placeFilter.isNotEmpty)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _clearPlaceFilter,
                              child: const Text('Clear filters'),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_error != null) _ErrorCard(message: _error!),
                  if (visibleItems.isEmpty && _error == null)
                    _EmptyCard(
                      icon: Icons.storefront_outlined,
                      title: _dateFilter == 'today'
                          ? 'No visits today'
                          : 'No visits match these filters',
                      message: _dateFilter == 'today'
                          ? 'No customer visits have been recorded today.'
                          : 'Adjust the status, date, or place filter and try again.',
                    ),
                  if (_showMap && visibleItems.isNotEmpty)
                    _VisitHistoryMap(
                      visits: visibleItems,
                      onVisitTap: _showDetails,
                    ),
                  if (!_showMap)
                    ...visibleItems.map(
                      (visit) => Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(FtTheme.cardRadius),
                          side: const BorderSide(color: FtTheme.border),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const CircleAvatar(
                                    backgroundColor: FtTheme.emeraldSoft,
                                    foregroundColor: FtTheme.emeraldDark,
                                    child: Icon(Icons.storefront_outlined),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Text(
                                      visit.distributorName,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  _StatusPill(status: _visitStatus(visit)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const SizedBox(height: 8),
                              _VisitInfoLine(
                                icon: Icons.calendar_today_outlined,
                                text: _dateOnly(visit.checkIn),
                              ),
                              _VisitInfoLine(
                                icon: Icons.login_rounded,
                                text: 'Start · ${_formatClock(visit.checkIn)}',
                              ),
                              if (visit.checkOut != null)
                                _VisitInfoLine(
                                  icon: Icons.logout_rounded,
                                  text:
                                      'End · ${_formatClock(visit.checkOut!)}',
                                ),
                              _VisitInfoLine(
                                icon: Icons.place_outlined,
                                text: 'From ${_fromPlaceFor(visit)} → '
                                    'To ${_toPlaceFor(visit)}',
                              ),
                              if (visit.remarks.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  visit.remarks,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const Divider(height: 20),
                              Row(
                                children: [
                                  TextButton.icon(
                                    onPressed: () => _showDetails(visit),
                                    icon: const Icon(Icons.info_outline),
                                    label: const Text('Details'),
                                  ),
                                  const Spacer(),
                                  if (visit.isOpen &&
                                      !visit.id.startsWith('preview-'))
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Open active visit screen',
                                          onPressed: () =>
                                              _openActiveVisit(visit),
                                          icon: const Icon(
                                            Icons.timer_outlined,
                                          ),
                                        ),
                                        FilledButton.tonalIcon(
                                          onPressed: () => _checkout(visit),
                                          icon: const Icon(Icons.logout),
                                          label: const Text('Check out'),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _VisitHistoryMap extends StatelessWidget {
  const _VisitHistoryMap({
    required this.visits,
    required this.onVisitTap,
  });

  final List<VisitItem> visits;
  final ValueChanged<VisitItem> onVisitTap;

  @override
  Widget build(BuildContext context) {
    final plottedVisits = visits
        .map((visit) => (visit: visit, point: _visitPoint(visit)))
        .where((entry) => entry.point != null)
        .toList();
    if (plottedVisits.isEmpty) {
      return const _EmptyCard(
        icon: Icons.location_off_outlined,
        title: 'No visit GPS points',
        message: 'Map view needs saved visit coordinates. Open a visit for '
            'its location details or return to the list.',
      );
    }

    final points = plottedVisits.map((entry) => entry.point!).toList();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 360,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: points.first,
                initialZoom: 13,
                initialCameraFit: points.length > 1
                    ? CameraFit.bounds(
                        bounds: LatLngBounds.fromPoints(points),
                        padding: const EdgeInsets.all(48),
                      )
                    : null,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'app.fieldtrack.employee',
                ),
                MarkerLayer(
                  markers: plottedVisits.map((entry) {
                    final visit = entry.visit;
                    return Marker(
                      point: entry.point!,
                      width: 48,
                      height: 48,
                      child: GestureDetector(
                        onTap: () => onVisitTap(visit),
                        child: Tooltip(
                          message: visit.distributorName,
                          child: Icon(
                            Icons.location_on_rounded,
                            color: switch (_visitStatusFor(visit)) {
                              'upcoming' => const Color(0xFFB45309),
                              'in_progress' => const Color(0xFF15803D),
                              _ => const Color(0xFF2563EB),
                            },
                            size: 38,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 10, color: Colors.black87),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<VisitItem> _previewVisitExamples() {
  final now = DateTime.now();
  final completedStart = DateTime(now.year, now.month, now.day, 9, 6);
  final completedEnd = completedStart.add(const Duration(hours: 1, minutes: 6));
  final upcomingStart = now.add(const Duration(hours: 1));
  return [
    VisitItem(
      id: 'preview-completed',
      distributorId: 'preview-customer-metro',
      distributorName: 'Metro Retail',
      attendanceId: 'preview-attendance',
      checkIn: completedStart.toIso8601String(),
      checkOut: completedEnd.toIso8601String(),
      fromPlaceName: 'Indiranagar',
      fromPlaceAddress: 'Indiranagar, Bengaluru',
      fromPlaceLatitude: 12.9716,
      fromPlaceLongitude: 77.5946,
      toPlaceName: 'Metro Retail',
      toPlaceAddress: '100 Feet Road, Bengaluru',
      toPlaceLatitude: 12.9784,
      toPlaceLongitude: 77.6408,
      remarks: 'Preview visit · product walkthrough completed.',
    ),
    VisitItem(
      id: 'preview-upcoming',
      distributorId: 'preview-customer-nova',
      distributorName: 'Nova Traders',
      attendanceId: 'preview-attendance',
      checkIn: upcomingStart.toIso8601String(),
      fromPlaceName: 'Whitefield',
      fromPlaceAddress: 'Whitefield, Bengaluru',
      fromPlaceLatitude: 12.9698,
      fromPlaceLongitude: 77.7499,
      toPlaceName: 'Nova Traders',
      toPlaceAddress: 'ITPL Main Road, Bengaluru',
      toPlaceLatitude: 12.9865,
      toPlaceLongitude: 77.7362,
      remarks: 'Preview visit · scheduled customer meeting.',
    ),
  ];
}

String _visitStatusFor(VisitItem visit) {
  final checkIn = DateTime.tryParse(visit.checkIn)?.toLocal();
  if (visit.id == 'preview-upcoming' ||
      (checkIn != null && checkIn.isAfter(DateTime.now()))) {
    return 'upcoming';
  }
  if (visit.isOpen) return 'in_progress';
  return 'completed';
}

String _visitStatusText(VisitItem visit) => switch (_visitStatusFor(visit)) {
      'in_progress' => 'In progress',
      'upcoming' => 'Upcoming',
      _ => 'Completed',
    };

LatLng? _visitPoint(VisitItem visit) {
  final candidates = [
    (visit.toPlaceLatitude, visit.toPlaceLongitude),
    (visit.checkInLat, visit.checkInLng),
    (visit.checkOutLat, visit.checkOutLng),
  ];
  for (final (latitude, longitude) in candidates) {
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      continue;
    }
    return LatLng(latitude, longitude);
  }
  return null;
}

class _VisitDetailsPage extends StatelessWidget {
  const _VisitDetailsPage({
    required this.visit,
    this.customer,
    this.preview = false,
    this.onOpenProfile,
  });

  final VisitItem visit;
  final DistributorItem? customer;
  final bool preview;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final savedToPlace = visit.toPlaceName.trim();
    final fromPlace = visit.fromPlaceName.trim().isEmpty
        ? visit.checkInLat != null && visit.checkInLng != null
            ? 'Starting location (GPS)'
            : 'Starting location'
        : visit.fromPlaceName.trim();
    final toPlace = savedToPlace.isNotEmpty
        ? savedToPlace
        : visit.toPlaceAddress.trim().isNotEmpty
            ? visit.toPlaceAddress.trim()
            : customer?.address.trim().isNotEmpty == true
                ? customer!.address.trim()
                : customer?.city.trim().isNotEmpty == true
                    ? customer!.city.trim()
                    : visit.distributorName;
    final fromLatitude = visit.fromPlaceLatitude ?? visit.checkInLat;
    final fromLongitude = visit.fromPlaceLongitude ?? visit.checkInLng;
    final from = fromLatitude == null || fromLongitude == null
        ? null
        : LatLng(fromLatitude, fromLongitude);
    final to = visit.toPlaceLatitude != null && visit.toPlaceLongitude != null
        ? LatLng(visit.toPlaceLatitude!, visit.toPlaceLongitude!)
        : customer?.latitude != null && customer?.longitude != null
            ? LatLng(customer!.latitude!, customer!.longitude!)
            : null;
    final savedCustomerLocation =
        customer?.latitude != null && customer?.longitude != null
            ? LatLng(customer!.latitude!, customer!.longitude!)
            : null;
    final distanceMeters = from == null || to == null
        ? null
        : FtGeo.distanceMeters(
            from.latitude,
            from.longitude,
            to.latitude,
            to.longitude,
          );
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: const Text('Visit details'),
        actions: [
          if (onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: onOpenProfile!,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (preview)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: FtStatusChip(
                label: 'PREVIEW EXAMPLE · NOT SAVED',
                ok: false,
              ),
            ),
          _ModuleSummary(
            icon: Icons.storefront_outlined,
            title: visit.distributorName,
            subtitle: _visitStatusText(visit),
            color: FtTheme.emerald,
          ),
          const SizedBox(height: 12),
          FtCard(
            child: Column(
              children: [
                _DetailRow('Customer', visit.distributorName),
                _DetailRow('From place', fromPlace),
                _DetailRow('To place', toPlace),
                if (customer?.mobile.isNotEmpty == true)
                  _DetailRow('Customer phone', customer!.mobile),
                if (visit.toPlaceAddress.isNotEmpty)
                  _DetailRow('To address', visit.toPlaceAddress)
                else if (customer?.address.isNotEmpty == true)
                  _DetailRow(
                    'To address',
                    [
                      customer!.address,
                      customer!.city,
                    ].where((part) => part.trim().isNotEmpty).join(', '),
                  ),
                _DetailRow('Visit date', _dateOnly(visit.checkIn)),
                _DetailRow('Start time', _formatClock(visit.checkIn)),
                if (visit.checkOut != null)
                  _DetailRow('End time', _formatClock(visit.checkOut!)),
                _DetailRow('Status', _visitStatusText(visit)),
                if (visit.checkOut != null)
                  _DetailRow(
                    'Duration',
                    _visitDuration(visit.checkIn, visit.checkOut!),
                  ),
                if (visit.feedback != null)
                  _DetailRow('Feedback', _titleCase(visit.feedback!)),
                if (visit.remarks.isNotEmpty)
                  _DetailRow('Visit notes', visit.remarks),
                if (visit.sitePhotoPath?.isNotEmpty == true)
                  _DetailRow('Photo file', visit.sitePhotoPath!),
              ],
            ),
          ),
          if (visit.sitePhotoPath?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            _VisitPhotoPreview(path: visit.sitePhotoPath!),
          ],
          const SizedBox(height: 12),
          FtCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('From / To locations',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (from != null)
                  _DetailRow(
                    'From · $fromPlace',
                    '${from.latitude.toStringAsFixed(5)}, '
                        '${from.longitude.toStringAsFixed(5)}',
                  ),
                if (visit.fromPlaceAddress.isNotEmpty)
                  _DetailRow('From address', visit.fromPlaceAddress),
                if (visit.checkInLat != null && visit.checkInLng != null)
                  _DetailRow(
                    'Actual check-in GPS',
                    '${visit.checkInLat!.toStringAsFixed(5)}, '
                        '${visit.checkInLng!.toStringAsFixed(5)}',
                  ),
                if (to != null)
                  _DetailRow(
                    'To · $toPlace selected pin',
                    '${to.latitude.toStringAsFixed(5)}, '
                        '${to.longitude.toStringAsFixed(5)}',
                  ),
                if (savedCustomerLocation != null &&
                    savedCustomerLocation != to)
                  _DetailRow(
                    'Saved customer location',
                    '${savedCustomerLocation.latitude.toStringAsFixed(5)}, '
                        '${savedCustomerLocation.longitude.toStringAsFixed(5)}',
                  ),
                if (distanceMeters != null)
                  _DetailRow(
                    'Direct distance',
                    distanceMeters < 1000
                        ? '${distanceMeters.round()} m'
                        : '${(distanceMeters / 1000).toStringAsFixed(2)} km',
                  ),
                if (visit.checkOutLat != null && visit.checkOutLng != null)
                  _DetailRow(
                    'End location',
                    '${visit.checkOutLat!.toStringAsFixed(5)}, '
                        '${visit.checkOutLng!.toStringAsFixed(5)}',
                  ),
              ],
            ),
          ),
          if (from != null || to != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 280,
              child: VisitRouteMap(
                center: to ?? from!,
                from: from,
                to: to,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VisitInfoLine extends StatelessWidget {
  const _VisitInfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          children: [
            Icon(icon, size: 15, color: const Color(0xFF64748B)),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(color: Color(0xFF475569), fontSize: 12),
              ),
            ),
          ],
        ),
      );
}

class _VisitPhotoPreview extends StatefulWidget {
  const _VisitPhotoPreview({required this.path});

  final String path;

  @override
  State<_VisitPhotoPreview> createState() => _VisitPhotoPreviewState();
}

class _VisitPhotoPreviewState extends State<_VisitPhotoPreview> {
  String? _url;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final url = await FtSupabase.client.storage
          .from('fieldtrack-attachments')
          .createSignedUrl(widget.path, 300);
      if (mounted) setState(() => _url = url);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not load visit photo: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) => FtCard(
        child: _url == null
            ? _error == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : Text(_error!, style: const TextStyle(color: Colors.red))
            : ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  _url!,
                  width: double.infinity,
                  height: 240,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Text(
                    'Could not display the visit photo.',
                    style: TextStyle(color: FtTheme.slate700),
                  ),
                ),
              ),
      );
}

class LeavePage extends StatefulWidget {
  const LeavePage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<LeavePage> createState() => _LeavePageState();
}

class _LeavePageState extends State<LeavePage> {
  List<LeaveItem> _items = [];
  String? _error;
  bool _loading = true;
  String _selectedTab = 'My Leaves';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await LeaveRepository().listMine();
    if (!mounted) return;
    r.when(
      ok: (list) => setState(() {
        _items = list;
        _loading = false;
        _error = null;
      }),
      err: (m) => setState(() {
        _error = m;
        _loading = false;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = !_loading && _items.isEmpty && _error == null;
    final source = preview ? _previewLeaveRequest : _items;
    final pending = source.where((item) => item.status == 'pending').length;
    final approved = source.where((item) => item.status == 'approved').length;
    final usedDays = _items.fold<int>(
      0,
      (total, item) => total + _leaveDaysUsed(item, DateTime.now()),
    );
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B4DB3),
        foregroundColor: Colors.white,
        title: const _HrmPageBrandTitle(),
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
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 26),
                children: [
                  _HrmLeaveHero(
                    pending: pending,
                    approved: approved,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: _LeaveSummaryCard(
                          label: 'Total',
                          value: '—',
                          icon: Icons.calendar_month_rounded,
                          color: Color(0xFF1454D1),
                          note: 'Not configured',
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: _LeaveSummaryCard(
                          label: 'Available',
                          value: '—',
                          icon: Icons.access_time_filled_rounded,
                          color: Color(0xFF0F9F6E),
                          note: 'Not configured',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _LeaveSummaryCard(
                          label: 'Used',
                          value: '$usedDays',
                          icon: Icons.check_circle_rounded,
                          color: const Color(0xFF1454D1),
                          note: 'Days',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final ok = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => CreateLeavePage(
                              onOpenProfile: widget.onOpenProfile,
                            ),
                          ),
                        );
                        if (ok == true) _load();
                      },
                      icon: const Icon(Icons.calendar_month_rounded),
                      label: const Text('Apply for Leave'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0B4DB3),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _LeaveTabs(
                    selected: _selectedTab,
                    onSelected: (tab) => setState(() => _selectedTab = tab),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null) _ErrorCard(message: _error!),
                  if (preview && _selectedTab != 'Leave Policy')
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: FtStatusChip(
                        label: 'PREVIEW EXAMPLE · NOT SAVED',
                        ok: false,
                      ),
                    ),
                  if (_selectedTab == 'Leave Policy')
                    const _LeavePolicyCard()
                  else if (_selectedTab == 'Leave Calendar')
                    _LeaveCalendarList(requests: source)
                  else if (source.isEmpty && _error == null)
                    const _EmptyCard(
                      icon: Icons.event_busy_outlined,
                      title: 'No leave requests',
                      message:
                          'Apply for leave to see your requests and their status here.',
                    )
                  else
                    ...source.map((leave) => _LeaveRequestCard(leave: leave)),
                ],
              ),
            ),
    );
  }
}

class _LeaveSummaryCard extends StatelessWidget {
  const _LeaveSummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.note,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String note;

  @override
  Widget build(BuildContext context) => Container(
        height: 105,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: .12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (note.isNotEmpty)
              Text(
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF60708E),
                  fontSize: 8,
                ),
              ),
          ],
        ),
      );
}

int _leaveDaysUsed(LeaveItem leave, DateTime today) {
  if (leave.status.toLowerCase() != 'approved') return 0;
  final start = DateTime.tryParse(leave.startDate);
  final end = DateTime.tryParse(leave.endDate);
  if (start == null || end == null || end.isBefore(start)) return 0;
  final todayOnly = DateTime(today.year, today.month, today.day);
  if (start.isAfter(todayOnly)) return 0;
  final lastUsed = end.isBefore(todayOnly) ? end : todayOnly;
  return lastUsed.difference(start).inDays + 1;
}

final _previewLeaveRequest = [
  LeaveItem(
    id: 'preview-leave-request',
    leaveType: 'Personal leave',
    startDate: '2026-12-18',
    endDate: '2026-12-18',
    reason: 'Preview example only',
    status: 'pending',
  ),
];

class _LeaveRequestCard extends StatelessWidget {
  const _LeaveRequestCard({required this.leave});

  final LeaveItem leave;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDCE6FB)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B0B4DB3),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F0FF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.event_available_rounded,
                color: Color(0xFF1454D1),
                size: 21,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titleCase(leave.leaveType),
                    style: const TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_shortDate(leave.startDate)} – ${_shortDate(leave.endDate)}',
                    style: const TextStyle(
                      color: Color(0xFF60708E),
                      fontSize: 10,
                    ),
                  ),
                  if (leave.reason.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      leave.reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF60708E),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 7),
            _StatusPill(status: leave.status),
            const SizedBox(width: 2),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF10214A),
              size: 20,
            ),
          ],
        ),
      );
}

class _LeaveCalendarList extends StatelessWidget {
  const _LeaveCalendarList({required this.requests});

  final List<LeaveItem> requests;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final month = _monthLabel(today.month);
    final monthRequests = requests.where((request) {
      final start = DateTime.tryParse(request.startDate);
      final end = DateTime.tryParse(request.endDate);
      if (start == null || end == null) return false;
      return (start.year == today.year && start.month == today.month) ||
          (end.year == today.year && end.month == today.month) ||
          (!start.isAfter(DateTime(today.year, today.month + 1, 0)) &&
              !end.isBefore(DateTime(today.year, today.month, 1)));
    }).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFDCE6FB)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.calendar_month_rounded,
                color: Color(0xFF1454D1),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$month ${today.year}',
                  style: const TextStyle(
                    color: Color(0xFF10214A),
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${monthRequests.length} ${monthRequests.length == 1 ? 'request' : 'requests'}',
                style: const TextStyle(
                  color: Color(0xFF60708E),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (monthRequests.isEmpty)
          const _EmptyCard(
            icon: Icons.event_note_rounded,
            title: 'No leave in this month',
            message: 'Your leave requests for this month will appear here.',
          )
        else
          ...monthRequests.map((leave) => _LeaveRequestCard(leave: leave)),
      ],
    );
  }
}

class _LeavePolicyCard extends StatelessWidget {
  const _LeavePolicyCard();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDCE6FB)),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.policy_outlined, color: Color(0xFF1454D1)),
                SizedBox(width: 9),
                Text(
                  'Leave Policy',
                  style: TextStyle(
                    color: Color(0xFF10214A),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            SizedBox(height: 10),
            Text(
              'Your leave entitlement and policy details are managed by your HR team. They are not currently available from this account.',
              style: TextStyle(
                color: Color(0xFF60708E),
                height: 1.4,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
}

class _LeaveTabs extends StatelessWidget {
  const _LeaveTabs({
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2E9F8)),
        ),
        child: Row(
          children: [
            for (final tab in const [
              'My Leaves',
              'Leave Calendar',
              'Leave Policy',
            ])
              Expanded(
                child: InkWell(
                  onTap: () => onSelected(tab),
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: selected == tab
                              ? const Color(0xFF1454D1)
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      tab,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected == tab
                            ? const Color(0xFF1454D1)
                            : const Color(0xFF60708E),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _HrmLeaveHero extends StatelessWidget {
  const _HrmLeaveHero({
    required this.pending,
    required this.approved,
  });

  final int pending;
  final int approved;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCE6FB)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.beach_access_rounded,
              color: Color(0xFF1454D1),
              size: 42,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Leave Management',
                    style: TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Plan your leave with ease',
                    style: TextStyle(
                      color: Color(0xFF60708E),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '$pending pending · $approved approved',
                    style: const TextStyle(
                      color: Color(0xFF1454D1),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _HrmPageBrandTitle extends StatelessWidget {
  const _HrmPageBrandTitle();

  @override
  Widget build(BuildContext context) => const Row(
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
      );
}

String _shortDate(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  return '${date.day.toString().padLeft(2, '0')} '
      '${_monthLabel(date.month).substring(0, 3)} ${date.year}';
}

class WorkReportsPage extends StatefulWidget {
  const WorkReportsPage({super.key});

  @override
  State<WorkReportsPage> createState() => _WorkReportsPageState();
}

class _WorkReportsPageState extends State<WorkReportsPage> {
  List<ReportItem> _items = [];
  String? _error;
  String? _downloadingId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await ReportsRepository().listMine();
    if (!mounted) return;
    r.when(
      ok: (list) => setState(() {
        _items = list;
        _loading = false;
        _error = null;
      }),
      err: (m) => setState(() {
        _error = m;
        _loading = false;
      }),
    );
  }

  Future<void> _downloadReport(ReportItem report) async {
    setState(() => _downloadingId = report.id);
    try {
      final path = await FileSaver.instance.saveAs(
        name: 'fieldtrack-report-${report.id}',
        bytes: Uint8List.fromList(
          utf8.encode(
            'FieldTrack Work Report\r\n'
            'Title,${_reportCsvCell(report.title)}\r\n'
            'Summary,${_reportCsvCell(report.summary)}\r\n'
            'Created,${_reportCsvCell(_dateOnly(report.createdAt))}\r\n',
          ),
        ),
        fileExtension: 'csv',
        mimeType: MimeType.csv,
        dialogTitle: 'Download report · ${report.title}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            path == null
                ? 'Report download cancelled.'
                : 'Report downloaded as CSV.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Report download failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1454D1),
        foregroundColor: Colors.white,
        title: const Text(
          'Work Reports',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  FilledButton.icon(
                    onPressed: () async {
                      final created = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => const CreateReportPage(),
                        ),
                      );
                      if (created == true) _load();
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Create Report'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: const Color(0xFF1454D1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Row(
                    children: [
                      Icon(
                        Icons.download_rounded,
                        color: Color(0xFF1454D1),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Download Report',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_error != null) _ErrorCard(message: _error!),
                  if (_items.isEmpty && _error == null)
                    const _EmptyCard(
                      icon: Icons.description_outlined,
                      title: 'No reports to download',
                      message: 'Create a report and it will appear here.',
                    ),
                  ..._items.map(
                    (report) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
                        side: const BorderSide(color: FtTheme.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.description_rounded,
                                  color: Color(0xFF1454D1),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    report.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Text(
                                  _dateOnly(report.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: FtTheme.slate700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              report.summary,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _downloadingId == report.id
                                  ? null
                                  : () => _downloadReport(report),
                              icon: _downloadingId == report.id
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.download_rounded),
                              label: Text(
                                _downloadingId == report.id
                                    ? 'Preparing…'
                                    : 'Download Report',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF1454D1),
                                side: const BorderSide(
                                  color: Color(0xFFB8CEF8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

String _reportCsvCell(String value) => '"${value.replaceAll('"', '""')}"';

class EmployeeAttendancePage extends StatefulWidget {
  const EmployeeAttendancePage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<EmployeeAttendancePage> createState() => _EmployeeAttendancePageState();
}

class _EmployeeAttendancePageState extends State<EmployeeAttendancePage> {
  List<DailyAttendance> _items = [];
  List<LeaveItem> _leaves = [];
  String? _error;
  String? _leaveError;
  bool _loading = true;
  bool _showAllRecent = false;
  late final DateTime _today;
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    _today = DateTime.parse(AttendanceRepository.todayWorkDate());
    _selectedMonth = DateTime(_today.year, _today.month);
    _load();
  }

  Future<void> _load() async {
    if (_items.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final result = await AttendanceRepository().history(limit: 400);
    final leaveResult = await LeaveRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (items) => setState(() {
        _items = items;
        _loading = false;
        _error = null;
      }),
      err: (message) => setState(() {
        _loading = false;
        _error = message;
      }),
    );
    leaveResult.when(
      ok: (items) => setState(() {
        _leaves = items;
        _leaveError = null;
      }),
      err: (message) => setState(() => _leaveError = message),
    );
  }

  Future<void> _selectMonth() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(_today.year - 5),
      lastDate: _today,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedMonth = DateTime(selected.year, selected.month);
    });
  }

  Set<String> _approvedLeaveDays(DateTime month) {
    final monthStart = DateTime(month.year, month.month, 1);
    final monthEnd = DateTime(month.year, month.month + 1, 0);
    final days = <String>{};
    for (final leave in _leaves.where(
      (item) => item.status.toLowerCase() == 'approved',
    )) {
      final start = DateTime.tryParse(leave.startDate);
      final end = DateTime.tryParse(leave.endDate);
      if (start == null || end == null || end.isBefore(start)) continue;
      var date = start.isBefore(monthStart) ? monthStart : start;
      final last = end.isAfter(monthEnd) ? monthEnd : end;
      while (!date.isAfter(last)) {
        days.add(_workDateKey(date));
        date = date.add(const Duration(days: 1));
      }
    }
    return days;
  }

  @override
  Widget build(BuildContext context) {
    final monthRecords = _items.where((item) {
      final date = DateTime.tryParse(item.workDate);
      return date != null &&
          date.year == _selectedMonth.year &&
          date.month == _selectedMonth.month;
    }).toList()
      ..sort((a, b) => a.workDate.compareTo(b.workDate));
    final recordsByDate = <String, DailyAttendance>{
      for (final record in monthRecords) record.workDate: record,
    };
    final presentDays = monthRecords
        .where((item) => item.status.toLowerCase() == 'present')
        .map((item) => item.workDate)
        .toSet();
    final absentDays = monthRecords
        .where((item) => item.status.toLowerCase() == 'absent')
        .map((item) => item.workDate)
        .toSet();
    final leaveDays = _approvedLeaveDays(_selectedMonth)
      ..addAll(
        monthRecords
            .where((item) => item.status.toLowerCase() == 'leave')
            .map((item) => item.workDate),
      )
      ..removeAll(presentDays)
      ..removeAll(absentDays);
    final workingDays =
        presentDays.length + absentDays.length + leaveDays.length;
    final attendanceRate =
        workingDays == 0 ? 0.0 : presentDays.length * 100 / workingDays;
    final recentItems =
        _showAllRecent ? _items : _items.take(3).toList(growable: false);
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B4DB3),
        foregroundColor: Colors.white,
        title: const _HrmPageBrandTitle(),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 66,
        selectedIndex: 3,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Leads',
          ),
          NavigationDestination(
            icon: Icon(Icons.place_outlined),
            selectedIcon: Icon(Icons.place_rounded),
            label: 'Visits',
          ),
          NavigationDestination(
            icon: Icon(Icons.access_time_rounded),
            selectedIcon: Icon(Icons.access_time_filled_rounded),
            label: 'HRM',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'More',
          ),
        ],
        onDestinationSelected: (index) {
          if (index != 3) Navigator.of(context).maybePop();
        },
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                children: [
                  _AttendanceMonthHeader(
                    month: _selectedMonth,
                    onSelectMonth: _selectMonth,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _AttendanceCountCard(
                          label: 'Working Days',
                          value: '$workingDays',
                          icon: Icons.calendar_month_rounded,
                          color: const Color(0xFF1454D1),
                          background: const Color(0xFFE7F1FF),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: _AttendanceCountCard(
                          label: 'Present',
                          value: '${presentDays.length}',
                          icon: Icons.check_circle_rounded,
                          color: const Color(0xFF159947),
                          background: const Color(0xFFE9F7EE),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: _AttendanceCountCard(
                          label: 'Absent',
                          value: '${absentDays.length}',
                          icon: Icons.cancel_rounded,
                          color: const Color(0xFFE66B13),
                          background: const Color(0xFFFFF2E8),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: _AttendanceCountCard(
                          label: 'Leave',
                          value: '${leaveDays.length}',
                          icon: Icons.access_time_filled_rounded,
                          color: const Color(0xFF7541CF),
                          background: const Color(0xFFF1EAFF),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    _AttendanceLoadError(message: _error!, onRetry: _load),
                  if (_leaveError != null)
                    _AttendanceLoadError(
                      message:
                          'Leave records could not be loaded: $_leaveError',
                      onRetry: _load,
                    ),
                  _AttendanceMonthCalendar(
                    month: _selectedMonth,
                    today: _today,
                    records: recordsByDate,
                    leaveDays: leaveDays,
                  ),
                  const SizedBox(height: 12),
                  _MonthlyAttendanceDetails(
                    presentDays: presentDays.length,
                    workingDays: workingDays,
                    attendanceRate: attendanceRate,
                    leaveDays: leaveDays.length,
                  ),
                  const SizedBox(height: 12),
                  _RecentAttendanceHeader(
                    showAll: _showAllRecent,
                    onToggle: () =>
                        setState(() => _showAllRecent = !_showAllRecent),
                  ),
                  const SizedBox(height: 6),
                  if (_error != null)
                    const SizedBox.shrink()
                  else if (_items.isEmpty)
                    const _EmptyCard(
                      icon: Icons.event_busy_outlined,
                      title: 'No attendance records',
                      message:
                          'Your saved attendance records will appear here.',
                    )
                  else
                    ...recentItems.map(
                      (record) => _StandardAttendanceRecordCard(
                        record: record,
                        isToday: record.workDate ==
                            AttendanceRepository.todayWorkDate(),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _AttendanceMonthHeader extends StatelessWidget {
  const _AttendanceMonthHeader({
    required this.month,
    required this.onSelectMonth,
  });

  final DateTime month;
  final VoidCallback onSelectMonth;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFDCE6FB)),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFE7F0FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: Color(0xFF1454D1),
                size: 28,
              ),
            ),
            const SizedBox(width: 11),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Attendance',
                    style: TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'Track your monthly attendance',
                    style: TextStyle(
                      color: Color(0xFF60708E),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 5),
            Material(
              color: const Color(0xFFE7F0FF),
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                onTap: onSelectMonth,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_monthLabel(month.month)} ${month.year}',
                        style: const TextStyle(
                          color: Color(0xFF173DB5),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Color(0xFF173DB5),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

class _AttendanceCountCard extends StatelessWidget {
  const _AttendanceCountCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        height: 112,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: .08)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .75),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: Color(0xFF10214A),
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}

class _AttendanceMonthCalendar extends StatelessWidget {
  const _AttendanceMonthCalendar({
    required this.month,
    required this.today,
    required this.records,
    required this.leaveDays,
  });

  final DateTime month;
  final DateTime today;
  final Map<String, DailyAttendance> records;
  final Set<String> leaveDays;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final firstWeekday = DateTime(month.year, month.month, 1).weekday - 1;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE0E9FA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B173DB5),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (final weekday in _weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      weekday,
                      style: const TextStyle(
                        color: Color(0xFF10214A),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: firstWeekday + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: .9,
            ),
            itemBuilder: (context, index) {
              if (index < firstWeekday) return const SizedBox.shrink();
              final day = index - firstWeekday + 1;
              final date = DateTime(month.year, month.month, day);
              final key = _workDateKey(date);
              final record = records[key];
              final status = record?.status.toLowerCase();
              final isLeave = leaveDays.contains(key) || status == 'leave';
              final isToday = date.year == today.year &&
                  date.month == today.month &&
                  date.day == today.day;
              final IconData? mark = status == 'present'
                  ? Icons.check_circle_rounded
                  : status == 'absent'
                      ? Icons.cancel_rounded
                      : isLeave
                          ? Icons.access_time_filled_rounded
                          : null;
              final markColor = status == 'present'
                  ? const Color(0xFF14A85A)
                  : status == 'absent'
                      ? const Color(0xFFF06B12)
                      : const Color(0xFF7146D8);
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 29,
                    height: 29,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isToday
                          ? const Color(0xFF0756E8)
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$day',
                      style: TextStyle(
                        color: isToday ? Colors.white : const Color(0xFF334B7A),
                        fontSize: 12,
                        fontWeight: isToday ? FontWeight.w900 : FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 1),
                  if (mark != null)
                    Icon(mark, color: markColor, size: 20)
                  else
                    const SizedBox(height: 20),
                ],
              );
            },
          ),
          const SizedBox(height: 7),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 13,
            runSpacing: 6,
            children: [
              _AttendanceLegend(
                color: Color(0xFF14A85A),
                icon: Icons.check_circle_rounded,
                label: 'Present',
              ),
              _AttendanceLegend(
                color: Color(0xFFF06B12),
                icon: Icons.cancel_rounded,
                label: 'Absent',
              ),
              _AttendanceLegend(
                color: Color(0xFF7146D8),
                icon: Icons.access_time_filled_rounded,
                label: 'Leave',
              ),
              _AttendanceLegend(
                color: Color(0xFF0756E8),
                icon: Icons.circle,
                label: 'Today',
              ),
              _AttendanceLegend(
                color: Color(0xFFB8C6E2),
                icon: Icons.circle,
                label: 'Holiday / no record',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttendanceLegend extends StatelessWidget {
  const _AttendanceLegend({
    required this.color,
    required this.icon,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF53658C),
              fontSize: 9,
            ),
          ),
        ],
      );
}

class _MonthlyAttendanceDetails extends StatelessWidget {
  const _MonthlyAttendanceDetails({
    required this.presentDays,
    required this.workingDays,
    required this.attendanceRate,
    required this.leaveDays,
  });

  final int presentDays;
  final int workingDays;
  final double attendanceRate;
  final int leaveDays;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(13, 13, 13, 15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE0E9FA)),
        ),
        child: Column(
          children: [
            const Row(
              children: [
                Icon(Icons.schedule_rounded, color: Color(0xFF0756E8)),
                SizedBox(width: 8),
                Text(
                  "This Month's Details",
                  style: TextStyle(
                    color: Color(0xFF10214A),
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MonthlyValue(
                    value: '$presentDays / $workingDays',
                    label: 'Present Days',
                  ),
                ),
                const SizedBox(
                  width: 1,
                  height: 48,
                  child: ColoredBox(color: Color(0xFFDCE6FB)),
                ),
                Expanded(
                  child: _MonthlyValue(
                    value: '${attendanceRate.toStringAsFixed(1)}%',
                    label: 'Attendance Rate',
                  ),
                ),
                const SizedBox(
                  width: 1,
                  height: 48,
                  child: ColoredBox(color: Color(0xFFDCE6FB)),
                ),
                Expanded(
                  child: _MonthlyValue(
                    value: '$leaveDays',
                    label: 'Leave Taken',
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _MonthlyValue extends StatelessWidget {
  const _MonthlyValue({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF10214A),
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF53658C),
              fontSize: 10,
            ),
          ),
        ],
      );
}

class _RecentAttendanceHeader extends StatelessWidget {
  const _RecentAttendanceHeader({
    required this.showAll,
    required this.onToggle,
  });

  final bool showAll;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const Icon(
            Icons.event_note_rounded,
            color: Color(0xFF0756E8),
            size: 21,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Recent Attendance',
              style: TextStyle(
                color: Color(0xFF10214A),
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onToggle,
            iconAlignment: IconAlignment.end,
            icon: Icon(
              showAll ? Icons.keyboard_arrow_up_rounded : Icons.arrow_forward,
              size: 16,
            ),
            label: Text(showAll ? 'Show Less' : 'View All'),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1454D1),
              backgroundColor: const Color(0xFFE7F0FF),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      );
}

class _StandardAttendanceRecordCard extends StatelessWidget {
  const _StandardAttendanceRecordCard({
    required this.record,
    required this.isToday,
  });

  final DailyAttendance record;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = record.status.toLowerCase();
    final statusLabel = normalizedStatus == 'present'
        ? 'Present'
        : normalizedStatus == 'absent'
            ? 'Absent'
            : normalizedStatus == 'leave'
                ? 'Leave'
                : _titleCase(record.status);
    final statusColor = switch (normalizedStatus) {
      'present' => const Color(0xFF15803D),
      'absent' => const Color(0xFFE66B13),
      'leave' => const Color(0xFF7541CF),
      _ => const Color(0xFF64748B),
    };
    final date = DateTime.tryParse(record.workDate);
    final weekday = date == null ? '' : _weekdayLabel(date.weekday);
    final checkIn =
        record.checkIn == null ? '—' : _formatClock(record.checkIn!);
    final checkOut =
        record.checkOut == null ? '—' : _formatClock(record.checkOut!);

    return Container(
      margin: const EdgeInsets.only(bottom: 1),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE3EAF8)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color:
                  isToday ? const Color(0xFF0756E8) : const Color(0xFF52658F),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_shortDate(record.workDate)}${weekday.isEmpty ? '' : ', $weekday'}',
                  style: const TextStyle(
                    color: Color(0xFF10214A),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Checked In: $checkIn  |  Checked Out: $checkOut',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF344A77),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                color: statusColor,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceLoadError extends StatelessWidget {
  const _AttendanceLoadError({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFED7AA)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Color(0xFF9A3412)),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
}

class AttendanceHistoryPage extends StatefulWidget {
  const AttendanceHistoryPage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<AttendanceHistoryPage> createState() => _AttendanceHistoryPageState();
}

class _AttendanceHistoryPageState extends State<AttendanceHistoryPage> {
  List<DailyAttendance> _items = [];
  List<VisitItem> _selectedVisits = [];
  String? _error;
  String? _visitsError;
  String? _visitsAttendanceId;
  bool _loading = true;
  bool _visitsLoading = false;
  late final DateTime _today;
  late DateTime _selectedDate;
  late final PageController _monthController;

  List<DateTime> get _months => List.generate(
        12,
        (index) => DateTime(_today.year, _today.month - 5 + index, 1),
      );

  @override
  void initState() {
    super.initState();
    _today = DateTime.parse(AttendanceRepository.todayWorkDate());
    _selectedDate = _today;
    _monthController = PageController(initialPage: 5);
    _load();
  }

  @override
  void dispose() {
    _monthController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await AttendanceRepository().history(limit: 400);
    if (!mounted) return;
    r.when(
      ok: (list) => setState(() {
        _items = list;
        _loading = false;
      }),
      err: (m) => setState(() {
        _error = m;
        _loading = false;
      }),
    );
    await _loadVisitsForSelectedDate(force: true);
  }

  Future<void> _loadVisitsForSelectedDate({bool force = false}) async {
    final selectedKey = _workDateKey(_selectedDate);
    final record = _items.cast<DailyAttendance?>().firstWhere(
          (item) => item?.workDate == selectedKey,
          orElse: () => null,
        );
    final attendanceId = record?.id;
    if (!force && attendanceId == _visitsAttendanceId && !_visitsLoading) {
      return;
    }
    if (attendanceId == null) {
      setState(() {
        _visitsAttendanceId = null;
        _selectedVisits = [];
        _visitsError = null;
        _visitsLoading = false;
      });
      return;
    }
    setState(() {
      _visitsAttendanceId = attendanceId;
      _selectedVisits = [];
      _visitsError = null;
      _visitsLoading = true;
    });
    final result = await VisitsRepository().listForAttendance(attendanceId);
    if (!mounted || _visitsAttendanceId != attendanceId) return;
    result.when(
      ok: (visits) => setState(() {
        _selectedVisits = visits;
        _visitsLoading = false;
      }),
      err: (message) => setState(() {
        _visitsError = message;
        _visitsLoading = false;
      }),
    );
  }

  Future<void> _selectDate(DateTime date) async {
    setState(() => _selectedDate = date);
    await _loadVisitsForSelectedDate();
  }

  @override
  Widget build(BuildContext context) {
    final selectedKey = _workDateKey(_selectedDate);
    final selectedRecord = _items.cast<DailyAttendance?>().firstWhere(
          (item) => item?.workDate == selectedKey,
          orElse: () => null,
        );
    final todayRecord = _items.cast<DailyAttendance?>().firstWhere(
          (item) => item?.workDate == _workDateKey(_today),
          orElse: () => null,
        );
    final monthIndex = _months.indexWhere(
      (month) =>
          month.year == _selectedDate.year &&
          month.month == _selectedDate.month,
    );
    final weekStart = _startOfWeek(_selectedDate);
    final weekEnd = weekStart.add(const Duration(days: 6));
    final weekLabel = _weekRangeLabel(weekStart, weekEnd);
    final weekTitle =
        _weekContainsDate(_today, weekStart) ? 'This Week' : 'Week';
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B4DB3),
        foregroundColor: Colors.white,
        title: const _HrmPageBrandTitle(),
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
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  _TodayAttendanceCard(
                    date: _today,
                    record: todayRecord,
                  ),
                  const SizedBox(height: 12),
                  FtCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$weekTitle · $weekLabel',
                          style: const TextStyle(
                            color: Color(0xFF10214A),
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Your weekly check-ins at a glance',
                          style: TextStyle(
                            color: Color(0xFF60708E),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 77,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 7,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 7),
                            itemBuilder: (context, index) {
                              final date = weekStart.add(Duration(days: index));
                              final key = _workDateKey(date);
                              final record =
                                  _items.cast<DailyAttendance?>().firstWhere(
                                        (item) => item?.workDate == key,
                                        orElse: () => null,
                                      );
                              final selected =
                                  _workDateKey(_selectedDate) == key;
                              return Material(
                                color: selected
                                    ? FtTheme.emeraldSoft
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(13),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(13),
                                  onTap: () => _selectDate(date),
                                  child: Container(
                                    width: 58,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: selected
                                            ? FtTheme.emerald
                                            : FtTheme.border,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _weekdayLabel(date.weekday),
                                          style: const TextStyle(
                                            color: FtTheme.slate700,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          '${date.day}',
                                          style: TextStyle(
                                            color: selected
                                                ? FtTheme.emeraldDark
                                                : FtTheme.slate900,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 16,
                                          ),
                                        ),
                                        Icon(
                                          record?.isPresent == true
                                              ? Icons.check_circle_rounded
                                              : Icons.circle_outlined,
                                          size: 12,
                                          color: record?.isPresent == true
                                              ? FtTheme.success
                                              : FtTheme.slate700,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFDCE6FB)),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Attendance History',
                          style: TextStyle(
                            color: Color(0xFF10214A),
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Review saved attendance month by month.',
                          style: TextStyle(
                            color: Color(0xFF60708E),
                            fontSize: 12,
                          ),
                        ),
                        SizedBox(height: 12),
                        Wrap(
                          spacing: 14,
                          runSpacing: 8,
                          children: [
                            _CalendarLegend(
                              color: Color(0xFF16A34A),
                              label: 'Present',
                            ),
                            _CalendarLegend(
                              color: Color(0xFFDC2626),
                              label: 'Absent',
                            ),
                            _CalendarLegend(
                              color: Colors.transparent,
                              label: 'No record',
                              outlined: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_error != null)
                    _CalendarError(message: _error!, onRetry: _load)
                  else ...[
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous month',
                          onPressed: monthIndex <= 0
                              ? null
                              : () => _monthController.previousPage(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                  ),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: Text(
                            '${_monthLabel(_selectedDate.month)} ${_selectedDate.year}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: FtTheme.slate900,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next month',
                          onPressed: monthIndex >= _months.length - 1
                              ? null
                              : () => _monthController.nextPage(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOut,
                                  ),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 350,
                      child: PageView.builder(
                        controller: _monthController,
                        itemCount: _months.length,
                        onPageChanged: (index) {
                          final month = _months[index];
                          _selectDate(
                            month.year == _today.year &&
                                    month.month == _today.month
                                ? _today
                                : month,
                          );
                        },
                        itemBuilder: (context, index) => _AttendanceMonthCard(
                          monthStart: _months[index],
                          currentDate: _today,
                          selectedDate: _selectedDate,
                          records: _items,
                          onDateSelected: _selectDate,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _AttendanceDayDetails(
                      date: _selectedDate,
                      record: selectedRecord,
                      visits: _selectedVisits,
                      visitsLoading: _visitsLoading,
                      visitsError: _visitsError,
                    ),
                    if (monthIndex == 5)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Current month',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF2563EB),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    const Text(
                      'Daily times and working hours are shown from saved attendance records.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: FtTheme.slate700, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _TodayAttendanceCard extends StatelessWidget {
  const _TodayAttendanceCard({
    required this.date,
    required this.record,
  });

  final DateTime date;
  final DailyAttendance? record;

  @override
  Widget build(BuildContext context) {
    final checkIn = record?.checkIn;
    final checkOut = record?.checkOut;
    final isToday = _workDateKey(date) == AttendanceRepository.todayWorkDate();
    final workingHours = _attendanceHours(record, isToday: isToday);
    final statusLabel = record == null
        ? 'No record'
        : record!.isActivePresent
            ? 'Checked in'
            : record!.isCheckedOut
                ? 'Checked out'
                : _titleCase(record!.status);
    final statusColor = record?.isPresent == true
        ? const Color(0xFF15803D)
        : const Color(0xFF64748B);
    final dateLabel =
        '${_weekdayLabel(date.weekday)}, ${date.day} ${_monthLabel(date.month)}';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE5EEFF), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD3E1FC)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100B4DB3),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.access_time_filled_rounded,
                  color: Color(0xFF1454D1),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Today's Attendance",
                      style: TextStyle(
                        color: Color(0xFF10214A),
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      dateLabel,
                      style: const TextStyle(
                        color: Color(0xFF60708E),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _AttendanceMetric(
                  icon: Icons.login_rounded,
                  label: 'Check in',
                  value: checkIn == null ? '—' : _formatClock(checkIn),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _AttendanceMetric(
                  icon: Icons.logout_rounded,
                  label: 'Check out',
                  value: checkOut == null ? '—' : _formatClock(checkOut),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _AttendanceMetric(
                  icon: Icons.hourglass_bottom_rounded,
                  label: 'Working hours',
                  value: workingHours,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttendanceMetric extends StatelessWidget {
  const _AttendanceMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 15, color: const Color(0xFF1454D1)),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF60708E),
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: const TextStyle(
                  color: Color(0xFF10214A),
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
}

String _attendanceHours(
  DailyAttendance? record, {
  required bool isToday,
}) {
  final checkIn = record?.checkIn;
  if (checkIn == null) return '—';
  final start = DateTime.tryParse(checkIn);
  final checkOut = record?.checkOut;
  final end = checkOut == null
      ? (isToday && record?.isActivePresent == true ? DateTime.now() : null)
      : DateTime.tryParse(checkOut);
  if (start == null || end == null) return '—';
  final duration = end.difference(start);
  if (duration.isNegative) return '—';
  return '${duration.inHours}h ${duration.inMinutes % 60}m';
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend({
    required this.color,
    required this.label,
    this.outlined = false,
  });

  final Color color;
  final String label;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: outlined ? Border.all(color: Colors.black26) : null,
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      );
}

class _AttendanceDayDetails extends StatelessWidget {
  const _AttendanceDayDetails({
    required this.date,
    required this.record,
    required this.visits,
    required this.visitsLoading,
    required this.visitsError,
  });

  final DateTime date;
  final DailyAttendance? record;
  final List<VisitItem> visits;
  final bool visitsLoading;
  final String? visitsError;

  @override
  Widget build(BuildContext context) {
    final checkIn = record?.checkIn;
    final checkOut = record?.checkOut;
    final start = checkIn == null ? null : DateTime.tryParse(checkIn);
    final end = checkOut == null ? null : DateTime.tryParse(checkOut);
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final endTime = end ?? (isToday ? now : null);
    final duration =
        start == null || endTime == null ? null : endTime.difference(start);
    final hours = duration == null || duration.isNegative
        ? '—'
        : '${duration.inHours}h ${duration.inMinutes % 60}m';
    final dateKey = _workDateKey(date);
    final status = record?.status;

    return FtCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _dateOnly(dateKey),
            style: const TextStyle(
              color: FtTheme.slate900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          _DetailRow(
            'Attendance',
            status == null ? 'No record' : _titleCase(status),
          ),
          _DetailRow(
            'Check in',
            checkIn == null ? '—' : _formatClock(checkIn),
          ),
          _DetailRow(
            'Check out',
            checkOut == null ? '—' : _formatClock(checkOut),
          ),
          _DetailRow('Working hours', hours),
          const Divider(height: 24),
          Text(
            'Customer visits · ${visits.length}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (visitsLoading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (visitsError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                visitsError!,
                style: const TextStyle(color: Colors.red),
              ),
            )
          else if (visits.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'No customer visits recorded for this attendance.',
                style: TextStyle(color: FtTheme.slate700),
              ),
            )
          else
            ...visits.map(
              (visit) => Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visit.distributorName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${visit.fromPlaceName.trim().isEmpty ? 'Starting location' : visit.fromPlaceName.trim()} '
                      '→ ${visit.toPlaceName.trim().isEmpty ? visit.distributorName : visit.toPlaceName.trim()}',
                      style: const TextStyle(
                        color: FtTheme.slate700,
                        fontSize: 12,
                      ),
                    ),
                    _VisitInfoLine(
                      icon: Icons.login_rounded,
                      text: 'Start · ${_formatClock(visit.checkIn)}',
                    ),
                    if (visit.checkOut != null)
                      _VisitInfoLine(
                        icon: Icons.logout_rounded,
                        text: 'End · ${_formatClock(visit.checkOut!)}',
                      ),
                    if (visit.remarks.isNotEmpty)
                      Text('Notes · ${visit.remarks}'),
                    if (visit.sitePhotoPath?.isNotEmpty == true)
                      _VisitPhotoPreview(path: visit.sitePhotoPath!),
                    if (visit != visits.last) const Divider(height: 18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CalendarError extends StatelessWidget {
  const _CalendarError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FtCard(
        child: Column(
          children: [
            Text(message, textAlign: TextAlign.center),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
}

class _AttendanceMonthCard extends StatelessWidget {
  const _AttendanceMonthCard({
    required this.monthStart,
    required this.currentDate,
    required this.selectedDate,
    required this.records,
    required this.onDateSelected,
  });

  final DateTime monthStart;
  final DateTime currentDate;
  final DateTime selectedDate;
  final List<DailyAttendance> records;
  final ValueChanged<DateTime> onDateSelected;

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final year = monthStart.year;
    final month = monthStart.month;
    final isCurrentMonth =
        currentDate.year == year && currentDate.month == month;
    final firstWeekday = DateTime(year, month, 1).weekday - 1;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final recordsByDay = <String, DailyAttendance>{
      for (final record in records) record.workDate: record,
    };

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: isCurrentMonth ? const Color(0xFFF0F7FF) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        side: BorderSide(
          color: isCurrentMonth ? const Color(0xFF3B82F6) : FtTheme.border,
          width: isCurrentMonth ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    year == currentDate.year
                        ? _months[month - 1]
                        : '${_months[month - 1]} $year',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (isCurrentMonth)
                  const Text(
                    'CURRENT',
                    style: TextStyle(
                      color: Color(0xFF2563EB),
                      fontSize: 9,
                      letterSpacing: .7,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                itemCount: 7 + firstWeekday + daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: 1.05,
                ),
                itemBuilder: (context, index) {
                  if (index < 7) {
                    return Center(
                      child: Text(
                        _weekdays[index],
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.black45,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  }
                  final dayIndex = index - 7 - firstWeekday;
                  if (dayIndex < 0 || dayIndex >= daysInMonth) {
                    return const SizedBox.shrink();
                  }
                  final day = dayIndex + 1;
                  final dateKey =
                      '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                  final record = recordsByDay[dateKey];
                  final status = record?.status.toLowerCase();
                  final isToday = currentDate.year == year &&
                      currentDate.month == month &&
                      currentDate.day == day;
                  final isSelected = selectedDate.year == year &&
                      selectedDate.month == month &&
                      selectedDate.day == day;
                  final dotColor = status == 'present'
                      ? const Color(0xFF16A34A)
                      : status == 'absent'
                          ? const Color(0xFFDC2626)
                          : null;
                  return Tooltip(
                    message: dotColor == null ? dateKey : '$dateKey · $status',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => onDateSelected(DateTime(year, month, day)),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 27,
                            height: 27,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isToday
                                  ? const Color(0xFF1D4ED8)
                                  : Colors.transparent,
                              shape: BoxShape.circle,
                              border: isSelected && !isToday
                                  ? Border.all(
                                      color: const Color(0xFF1D4ED8),
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: Text(
                              '$day',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isToday || isSelected
                                    ? FontWeight.w900
                                    : FontWeight.w500,
                                color:
                                    isToday ? Colors.white : FtTheme.slate900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: dotColor ?? Colors.transparent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleSummary extends StatelessWidget {
  const _ModuleSummary({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) => FtCard(
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 25),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: FtTheme.slate900,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: FtTheme.slate700),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFFFFF7ED),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FtTheme.cardRadius),
          side: const BorderSide(color: Color(0xFFFED7AA)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, color: Color(0xFFC2410C)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: Color(0xFF9A3412)),
                ),
              ),
            ],
          ),
        ),
      );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => FtCard(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: FtTheme.emeraldSoft,
                borderRadius: BorderRadius.circular(FtTheme.cardRadius),
              ),
              child: Icon(icon, size: 29, color: FtTheme.emeraldDark),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: FtTheme.slate900,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: FtTheme.slate700, height: 1.4),
            ),
          ],
        ),
      );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final color = switch (normalized) {
      'approved' || 'accepted' || 'completed' => const Color(0xFF15803D),
      'rejected' => const Color(0xFFB91C1C),
      'open' ||
      'pending' ||
      'in_progress' ||
      'upcoming' =>
        const Color(0xFFB45309),
      'sent' => const Color(0xFF1D4ED8),
      _ => const Color(0xFF6B7280),
    };
    final label =
        normalized == 'in_progress' ? 'In progress' : _titleCase(normalized);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: MediaQuery.sizeOf(context).width < 380 ? 88 : 108,
              child: Text(
                label,
                style: const TextStyle(
                  color: FtTheme.slate700,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );
}

IconData _expenseIcon(String category) {
  switch (category.toLowerCase()) {
    case 'travel':
      return Icons.directions_car_outlined;
    case 'petrol':
    case 'fuel':
      return Icons.local_gas_station_outlined;
    case 'food':
      return Icons.restaurant_outlined;
    case 'hotel':
    case 'lodging':
      return Icons.bed_outlined;
    case 'parking':
      return Icons.local_parking_outlined;
    case 'toll':
      return Icons.toll_outlined;
    default:
      return Icons.receipt_long_outlined;
  }
}

String _titleCase(String value) => value
    .replaceAll('_', ' ')
    .split(' ')
    .map(
      (part) => part.isEmpty
          ? part
          : '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
    )
    .join(' ');

String _dateOnly(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  final local = parsed.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String _workDateKey(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime _startOfWeek(DateTime date) => DateTime(
      date.year,
      date.month,
      date.day - ((date.weekday + 6) % 7),
    );

bool _weekContainsDate(DateTime date, DateTime weekStart) {
  final day = DateTime(date.year, date.month, date.day);
  return !day.isBefore(weekStart) &&
      day.isBefore(weekStart.add(const Duration(days: 7)));
}

String _weekRangeLabel(DateTime start, DateTime end) {
  if (start.month == end.month) {
    return '${start.day}-${end.day} ${_monthLabel(end.month)}';
  }
  return '${start.day} ${_monthLabel(start.month)} - '
      '${end.day} ${_monthLabel(end.month)}';
}

String _weekdayLabel(int weekday) => const [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ][weekday - 1];

String _monthLabel(int month) => const [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ][month - 1];

String _formatClock(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  final local = parsed.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $period';
}

String _visitDuration(String start, String end) {
  final startTime = DateTime.tryParse(start);
  final endTime = DateTime.tryParse(end);
  if (startTime == null || endTime == null) return 'Unavailable';
  final duration = endTime.difference(startTime);
  if (duration.isNegative) return 'Unavailable';
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  return hours > 0 ? '${hours}h ${minutes}m' : '${minutes}m';
}
