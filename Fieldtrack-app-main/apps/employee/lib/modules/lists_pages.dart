import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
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
import 'fieldtrack_action_button.dart';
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
  String _statusFilter = 'all';
  String _priorityFilter = 'all';
  String _sortOption = 'Due Date';
  String _searchQuery = '';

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
    final filteredTasks = _items.where((task) {
      final matchesStatus =
          _statusFilter == 'all' || task.status == _statusFilter;
      final matchesPriority =
          _priorityFilter == 'all' || task.priority == _priorityFilter;
      final matchesSearch =
          task.title.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesStatus && matchesPriority && matchesSearch;
    }).toList();
    filteredTasks.sort((a, b) {
      if (_sortOption == 'Priority') {
        int priorityRank(TaskItem task) =>
            switch (task.priority.toLowerCase()) {
              'high' => 0,
              'medium' => 1,
              _ => 2,
            };
        final byPriority = priorityRank(a).compareTo(priorityRank(b));
        if (byPriority != 0) return byPriority;
      }
      return a.dueDate.compareTo(b.dueDate);
    });
    final visibleTasks = _showAllTasks
        ? filteredTasks
        : filteredTasks.take(3).toList(growable: false);
    final statusCounts = <String, int>{
      'all': _items.length,
      'pending': _items.where((task) => task.status == 'pending').length,
      'in_progress':
          _items.where((task) => task.status == 'in_progress').length,
      'completed': _items.where((task) => task.status == 'completed').length,
    };
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Colors.black,
        iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        elevation: 0,
        surfaceTintColor: Colors.white,
        toolbarHeight: 76,
        titleSpacing: 12,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () {
            Navigator.of(context).maybePop();
          },
          icon: const FtAppIcon(Icons.arrow_back_rounded, color: Colors.black),
        ),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const FtAppIcon(
                Icons.task_alt_rounded,
                color: Color(0xFF1768F2),
                size: 25,
              ),
            ),
            const SizedBox(width: 11),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tasks',
                    style: TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'Track, manage and complete your tasks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF64708A),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Search tasks',
            onPressed: _searchTasks,
            icon: const FtAppIcon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Refresh tasks',
            onPressed: _load,
            icon: const FtAppIcon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _TasksSummaryCard(
              total: _items.length,
              high: _priorityCount(_items, 'high'),
              medium: _priorityCount(_items, 'medium'),
              low: _priorityCount(_items, 'low'),
            ),
            const SizedBox(height: 14),
            Center(
              child: FieldTrackActionButton(
                label: 'Add Task',
                onPressed: _createTask,
              ),
            ),
            const SizedBox(height: 18),
            _TaskStatusFilter(
              selected: _statusFilter,
              counts: statusCounts,
              onChanged: (status) => setState(() {
                _statusFilter = status;
                _showAllTasks = false;
              }),
            ),
            if (_loading) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(
                color: Color(0xFF1768F2),
                backgroundColor: Color(0xFFE6ECF7),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              _ErrorCard(message: _error!),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Container(
                  width: 4,
                  height: 22,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1768F2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 9),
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
                PopupMenuButton<String>(
                  tooltip: 'Sort tasks',
                  onSelected: (value) => setState(() => _sortOption = value),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'Due Date', child: Text('Due Date')),
                    PopupMenuItem(value: 'Priority', child: Text('Priority')),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Sort by: $_sortOption',
                        style: TextStyle(
                          color: Color(0xFF344A77),
                          fontSize: 11,
                        ),
                      ),
                      const FtAppIcon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 19,
                        color: Color(0xFF344A77),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Filter by priority',
                  onSelected: (value) =>
                      setState(() => _priorityFilter = value),
                  icon: FtAppIcon(
                    Icons.tune_rounded,
                    color: Color(0xFF344A77),
                    size: 21,
                  ),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'all', child: Text('All priorities')),
                    PopupMenuItem(value: 'high', child: Text('High')),
                    PopupMenuItem(value: 'medium', child: Text('Medium')),
                    PopupMenuItem(value: 'low', child: Text('Low')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (filteredTasks.isEmpty && !_loading && _error == null)
              _EmptyCard(
                icon: Icons.task_alt_rounded,
                title: _searchQuery.isNotEmpty
                    ? 'No matching tasks'
                    : _statusFilter == 'all'
                        ? 'No tasks assigned'
                        : 'No ${_statusFilter.replaceAll('_', ' ')} tasks',
                message: _searchQuery.isNotEmpty
                    ? 'Try another search.'
                    : 'New tasks will appear here.',
              ),
            ...visibleTasks.map(
              (task) => _TaskListCard(
                task: task,
                onStatusChanged: (value) => _updateTaskStatus(task, value),
                onViewDetails: () => _showTaskDetails(task),
              ),
            ),
            if (filteredTasks.length > 3) ...[
              Center(
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _showAllTasks = !_showAllTasks),
                  icon: FtAppIcon(
                    _showAllTasks
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.arrow_forward_rounded,
                  ),
                  label: Text(_showAllTasks ? 'Show Less' : 'View All'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _searchTasks() async {
    final controller = TextEditingController(text: _searchQuery);
    final query = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Search tasks'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter a task title',
            prefixIcon: FtAppIcon(Icons.search_rounded),
          ),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Search'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || query == null) return;
    setState(() {
      _searchQuery = query.trim();
      _showAllTasks = false;
    });
  }

  void _showTaskDetails(TaskItem task) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(task.title),
        content: Text(
          'Priority: ${_titleCase(task.priority)}\n'
          'Status: ${_titleCase(task.status.replaceAll('_', ' '))}\n'
          'Due: ${_shortDate(task.dueDate)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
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

int _priorityCount(List<TaskItem> tasks, String priority) =>
    tasks.where((task) => task.priority.toLowerCase() == priority).length;

class _TasksSummaryCard extends StatelessWidget {
  const _TasksSummaryCard({
    required this.total,
    required this.high,
    required this.medium,
    required this.low,
  });

  final int total;
  final int high;
  final int medium;
  final int low;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE7EDF7)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 108,
              height: 108,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 102,
                    height: 102,
                    child: CircularProgressIndicator(
                      value: total == 0 ? 0 : .8,
                      strokeWidth: 9,
                      backgroundColor: const Color(0xFFDCE8FB),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF2878F6),
                      ),
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$total',
                        style: const TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'Total Tasks',
                        style: TextStyle(
                          color: Color(0xFF344A77),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(width: 1, height: 86, color: const Color(0xFFE1E7F1)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  _TaskPrioritySummary(
                    label: 'High Priority',
                    count: high,
                    color: const Color(0xFFF04468),
                  ),
                  _TaskPrioritySummary(
                    label: 'Medium Priority',
                    count: medium,
                    color: const Color(0xFF3282F6),
                  ),
                  _TaskPrioritySummary(
                    label: 'Low Priority',
                    count: low,
                    color: const Color(0xFF24B875),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _TaskPrioritySummary extends StatelessWidget {
  const _TaskPrioritySummary({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF10214A),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$count',
              style: const TextStyle(
                color: Color(0xFF10214A),
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class _TaskStatusFilter extends StatelessWidget {
  const _TaskStatusFilter({
    required this.selected,
    required this.counts,
    required this.onChanged,
  });

  final String selected;
  final Map<String, int> counts;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE7EDF7)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C17365F),
              blurRadius: 9,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _TaskStatusTab(
                label: 'All',
                value: 'all',
                count: counts['all'] ?? 0,
                selected: selected == 'all',
                onTap: onChanged,
              ),
              _TaskStatusTab(
                label: 'Pending',
                value: 'pending',
                count: counts['pending'] ?? 0,
                selected: selected == 'pending',
                onTap: onChanged,
              ),
              _TaskStatusTab(
                label: 'In Progress',
                value: 'in_progress',
                count: counts['in_progress'] ?? 0,
                selected: selected == 'in_progress',
                onTap: onChanged,
              ),
              _TaskStatusTab(
                label: 'Completed',
                value: 'completed',
                count: counts['completed'] ?? 0,
                selected: selected == 'completed',
                onTap: onChanged,
              ),
            ],
          ),
        ),
      );
}

class _TaskStatusTab extends StatelessWidget {
  const _TaskStatusTab({
    required this.label,
    required this.value,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final int count;
  final bool selected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFF1768F2) : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => onTap(value),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : const Color(0xFF10214A),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 19),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: .25)
                        : const Color(0xFFEAF1FF),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$count',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF1768F2),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _TaskListCard extends StatelessWidget {
  const _TaskListCard({
    required this.task,
    required this.onStatusChanged,
    required this.onViewDetails,
  });

  final TaskItem task;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final priority = task.priority.toLowerCase();
    final (accent, soft, icon) = switch (priority) {
      'high' => (
          const Color(0xFFF04468),
          const Color(0xFFFFE9EE),
          Icons.bolt_rounded,
        ),
      'medium' => (
          const Color(0xFF1768F2),
          const Color(0xFFEAF1FF),
          Icons.access_time_rounded,
        ),
      _ => (
          const Color(0xFF24B875),
          const Color(0xFFE7F8EF),
          Icons.check_circle_rounded,
        ),
    };
    final isCompleted = task.status == 'completed';
    final due = DateTime.tryParse(task.dueDate);
    final dueText = due == null ? task.dueDate : _shortDate(task.dueDate);
    final today = DateUtils.dateOnly(DateTime.now());
    final isOverdue =
        !isCompleted && due != null && DateUtils.dateOnly(due).isBefore(today);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE2E9F3)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x10193160),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: soft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: FtAppIcon(
                isCompleted ? Icons.check_rounded : Icons.assignment_rounded,
                color: accent,
                size: 25,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFF10214A),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            decoration:
                                isCompleted ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Change task status',
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 42, minHeight: 40),
                        icon: const FtAppIcon(
                          Icons.more_vert_rounded,
                          color: Color(0xFF344A77),
                        ),
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'pending',
                            child: Text('Pending'),
                          ),
                          PopupMenuItem(
                            value: 'in_progress',
                            child: Text('In Progress'),
                          ),
                          PopupMenuItem(
                            value: 'completed',
                            child: Text('Completed'),
                          ),
                        ],
                        onSelected: onStatusChanged,
                      ),
                    ],
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 3, bottom: 7),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: soft,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FtAppIcon(icon, size: 14, color: accent),
                        const SizedBox(width: 5),
                        Text(
                          '${_titleCase(task.priority)} Priority',
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      const FtAppIcon(
                        Icons.calendar_month_rounded,
                        size: 17,
                        color: Color(0xFF344A77),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Due: $dueText',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isOverdue
                                ? const Color(0xFFD52F48)
                                : const Color(0xFF344A77),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (isOverdue)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFE9EE),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              FtAppIcon(
                                Icons.warning_amber_rounded,
                                size: 14,
                                color: Color(0xFFD52F48),
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Overdue',
                                style: TextStyle(
                                  color: Color(0xFFD52F48),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF1FF),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: DropdownButton<String>(
                          value: task.status,
                          isDense: true,
                          underline: const SizedBox.shrink(),
                          borderRadius: BorderRadius.circular(14),
                          style: const TextStyle(
                            color: Color(0xFF1768F2),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                          icon: const FtAppIcon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 17,
                            color: Color(0xFF1768F2),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'pending',
                              child: Text('Pending'),
                            ),
                            DropdownMenuItem(
                              value: 'in_progress',
                              child: Text('In Progress'),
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
                      ),
                      const Spacer(),
                      OutlinedButton.icon(
                        onPressed: onViewDetails,
                        icon: const FtAppIcon(Icons.arrow_forward_rounded,
                            size: 15),
                        label: const Text('View Details'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1768F2),
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 34),
                          side: const BorderSide(color: Color(0xFF1768F2)),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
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
  bool _clearingAll = false;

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
        _error = null;
      }),
      err: (m) => setState(() {
        _error = m;
        _loading = false;
      }),
    );
  }

  Future<void> _clearAll() async {
    if (_clearingAll) return;
    setState(() => _clearingAll = true);
    final result = await NotificationsRepository().markAllRead();
    if (!mounted) return;
    result.when(
      ok: (_) {
        setState(() => _clearingAll = false);
        _load();
      },
      err: (message) {
        setState(() => _clearingAll = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not clear alerts: $message')),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount =
        _items.where((notification) => !notification.isRead).length;
    final visible = _unreadOnly
        ? _items.where((notification) => !notification.isRead).toList()
        : _items;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        toolbarHeight: 76,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: const Color(0xFF111827),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Alerts',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          children: [
            _AlertsSummaryCard(
              unreadCount: unreadCount,
              clearing: _clearingAll,
              onClearAll: _clearAll,
            ),
            const SizedBox(height: 24),
            _NotificationsFilterCard(
              allCount: _items.length,
              unreadCount: unreadCount,
              unreadOnly: _unreadOnly,
              onFilterChanged: (value) => setState(() => _unreadOnly = value),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              _ErrorCard(message: _error!),
            ],
            if (_loading && _items.isEmpty) ...[
              const SizedBox(height: 18),
              const LinearProgressIndicator(
                color: Color(0xFF007BFF),
                backgroundColor: Color(0xFFE6ECF7),
              ),
            ] else if (visible.isEmpty && _error == null) ...[
              const SizedBox(height: 24),
              _AlertsEmptyState(allCaughtUp: _unreadOnly),
            ] else if (visible.isNotEmpty) ...[
              const SizedBox(height: 20),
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
                                ScaffoldMessenger.of(context).showSnackBar(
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
          ],
        ),
      ),
    );
  }
}

class _AlertsSummaryCard extends StatelessWidget {
  const _AlertsSummaryCard({
    required this.unreadCount,
    required this.clearing,
    required this.onClearAll,
  });

  final int unreadCount;
  final bool clearing;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C111827),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2FF),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: FtAppIcon(
                    Icons.notifications_active_rounded,
                    color: Color(0xFF007BFF),
                    size: 38,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your alerts',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        unreadCount == 0
                            ? 'You are all caught up with the latest updates.'
                            : 'You have $unreadCount unread '
                                '${unreadCount == 1 ? 'update' : 'updates'}.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: clearing ? null : onClearAll,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      child: clearing
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF007BFF),
                              ),
                            )
                          : const Text(
                              'CLEAR ALL',
                              style: TextStyle(
                                color: Color(0xFF007BFF),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _NotificationsFilterCard extends StatelessWidget {
  const _NotificationsFilterCard({
    required this.allCount,
    required this.unreadCount,
    required this.unreadOnly,
    required this.onFilterChanged,
  });

  final int allCount;
  final int unreadCount;
  final bool unreadOnly;
  final ValueChanged<bool> onFilterChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x10193160),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAF2FF),
                    shape: BoxShape.circle,
                  ),
                  child: const FtAppIcon(
                    Icons.notifications_active_rounded,
                    color: Color(0xFF007BFF),
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notifications',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Updates and activity from your workspace.',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const FtAppIcon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF6B7280),
                  size: 27,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _AlertFilterButton(
                    label: 'All',
                    count: allCount,
                    icon: Icons.chat_bubble_outline_rounded,
                    selected: !unreadOnly,
                    onTap: () => onFilterChanged(false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _AlertFilterButton(
                    label: 'Unread',
                    count: unreadCount,
                    icon: Icons.mark_email_unread_rounded,
                    selected: unreadOnly,
                    onTap: () => onFilterChanged(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _AlertFilterButton extends StatelessWidget {
  const _AlertFilterButton({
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
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFFEAF2FF) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: selected
                    ? const Color(0xFFB8D7FF)
                    : const Color(0xFFE5E7EB),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FtAppIcon(
                  icon,
                  size: 18,
                  color: selected
                      ? const Color(0xFF007BFF)
                      : const Color(0xFF6B7280),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFF007BFF)
                        : const Color(0xFF111827),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF007BFF)
                        : const Color(0xFFE5E7EB),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '$count',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color:
                            selected ? Colors.white : const Color(0xFF6B7280),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FtCard(
        accentColor: isUnread ? const Color(0xFF007BFF) : null,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FtTheme.cardRadius),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FtIconSurface(
                icon: isUnread
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 46,
                iconSize: 23,
                radius: 15,
                color: isUnread ? const Color(0xFF007BFF) : FtTheme.slate700,
                background: isUnread
                    ? const Color(0xFFEAF2FF)
                    : const Color(0xFFF3F4F6),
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
                              color: Theme.of(context).colorScheme.onSurface,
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
                              color: const Color(0xFF007BFF),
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
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        FtAppIcon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            notification.createdAt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (!isUnread)
                          const FtBadge(
                            label: 'READ',
                            tone: FtBadgeTone.neutral,
                            dense: true,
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
        constraints: const BoxConstraints(minHeight: 218),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFFE8EDF6)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x10193160),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 112,
              height: 112,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE6EEFF),
                        shape: BoxShape.circle,
                      ),
                      child: const FtAppIcon(
                        Icons.mail_rounded,
                        color: Color(0xFF1768F2),
                        size: 62,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: 1,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x1A10214A),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const FtAppIcon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF1768F2),
                        size: 34,
                      ),
                    ),
                  ),
                  const Positioned(
                    top: 0,
                    right: -3,
                    child: FtAppIcon(
                      Icons.auto_awesome_rounded,
                      color: Color(0xFF68A0FF),
                      size: 25,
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
                color: Color(0xFF10214A),
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              allCaughtUp
                  ? 'There are no unread notifications right now.'
                  : 'New alerts and updates will appear here.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF64708A),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
}

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({
    super.key,
    this.attendanceId,
    this.expenseDate,
    this.onOpenProfile,
  });

  final String? attendanceId;
  final String? expenseDate;
  final VoidCallback? onOpenProfile;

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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Colors.black,
        surfaceTintColor: Colors.white,
        titleSpacing: 0,
        automaticallyImplyLeading: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Expenses',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Track and manage your expenses',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color(0xFF25334D),
                fontSize: 12,
              ),
            ),
          ],
        ),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: FtAppIcon(
            Icons.arrow_back_rounded,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const NotificationsPage(),
              ),
            ),
            icon: const FtAppIcon(Icons.notifications_none_rounded),
          ),
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
              avatarBackgroundColor: const Color(0xFFE5F0FF),
              avatarForegroundColor: const Color(0xFF1768F2),
            ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FieldTrackActionButton(
        label: 'Add Expense',
        tooltip: 'Add expense',
        onPressed: _add,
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
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(23),
                      border: Border.all(color: const Color(0xFFF1F4FB)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x140B4DB3),
                          blurRadius: 16,
                          offset: Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE7EEFF),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: const FtAppIcon(
                            Icons.receipt_long_rounded,
                            color: Color(0xFF1768F2),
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
                                  color: Color(0xFF10214A),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              InkWell(
                                onTap: _selectMonth,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 3),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          isCurrentMonth
                                              ? 'This Month'
                                              : '${_monthLabel(_selectedMonth.month)} ${_selectedMonth.year}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF1768F2),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      const FtAppIcon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: Color(0xFF1768F2),
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 48,
                          color: const Color(0xFFDCE5F5),
                        ),
                        const SizedBox(width: 11),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _expenseCurrency(total),
                              style: const TextStyle(
                                color: Color(0xFF10214A),
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Text(
                              'Total Expenses',
                              style: TextStyle(
                                color: Color(0xFF53627A),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_error != null) _ErrorCard(message: _error!),
                  Row(
                    children: [
                      for (final filter in const [
                        (
                          id: 'all',
                          label: 'All',
                          icon: Icons.grid_view_rounded
                        ),
                        (
                          id: 'pending',
                          label: 'Pending',
                          icon: Icons.access_time_rounded,
                        ),
                        (
                          id: 'approved',
                          label: 'Approved',
                          icon: Icons.check_rounded
                        ),
                        (
                          id: 'rejected',
                          label: 'Rejected',
                          icon: Icons.close_rounded
                        ),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ChoiceChip(
                              showCheckmark: false,
                              label: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FtAppIcon(
                                    filter.icon,
                                    color: _selectedStatus == filter.id
                                        ? Colors.white
                                        : const Color(0xFF53627A),
                                    size: 13,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      filter.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              selected: _selectedStatus == filter.id,
                              onSelected: (_) =>
                                  setState(() => _selectedStatus = filter.id),
                              selectedColor: const Color(0xFF1768F2),
                              backgroundColor: const Color(0xFFE9EEFA),
                              labelStyle: TextStyle(
                                color: _selectedStatus == filter.id
                                    ? Colors.white
                                    : const Color(0xFF10214A),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                              shape: const StadiumBorder(),
                              side: BorderSide.none,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                                vertical: 7,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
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
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF1FF),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFDCE7FC)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x100B4DB3),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: Color(0xFFD9E7FF),
                            shape: BoxShape.circle,
                          ),
                          child: const FtAppIcon(
                            Icons.info_outline_rounded,
                            color: Color(0xFF1768F2),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Keep your expenses organized!',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Color(0xFF10214A),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Add new expenses or track your pending ones.',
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
                        const FtAppIcon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF1768F2),
                          size: 24,
                        ),
                      ],
                    ),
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
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF0F3FA)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140B4DB3),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: const BoxDecoration(
                color: Color(0xFF1768F2),
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(20),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE7EEFF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: FtAppIcon(
                        _expenseIcon(expense.category),
                        color: const Color(0xFF1768F2),
                        size: 31,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _expenseCategoryLabel(expense.category),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF10214A),
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const FtAppIcon(
                                Icons.calendar_month_rounded,
                                color: Color(0xFF53627A),
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _expenseDateLabel(expense.expenseDate),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF53627A),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (expense.description.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const FtAppIcon(
                                  Icons.location_on_rounded,
                                  color: Color(0xFF53627A),
                                  size: 15,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    expense.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF53627A),
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _expenseCurrency(expense.amount),
                          style: const TextStyle(
                            color: Color(0xFF10214A),
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _ExpenseStatusPill(status: expense.approvalStatus),
                      ],
                    ),
                    const SizedBox(width: 4),
                    const FtAppIcon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF53627A),
                      size: 22,
                    ),
                    if (expense.receiptPath.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(left: 2),
                        child: FtAppIcon(
                          Icons.attach_file_rounded,
                          color: Color(0xFF687384),
                          size: 14,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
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
          FtAppIcon(icon, color: color, size: 16),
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
  List<ScheduledVisitItem> _scheduledItems = [];
  List<DistributorItem> _customers = [];
  final TextEditingController _search = TextEditingController();
  String? _error;
  String _placeFilter = '';
  String _statusFilter = 'all';
  String _searchQuery = '';
  String _dateFilter = 'all';
  DateTime? _selectedVisitDate;
  bool _showMap = false;
  bool _loading = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await VisitsRepository().listMine(limit: 1000);
    final schedulesResult = await ScheduledVisitsRepository().listMine(
      limit: 1000,
    );
    final todayResult = widget.attendanceId == null
        ? null
        : await VisitsRepository().listForAttendance(widget.attendanceId!);
    final customersResult = await DistributorsRepository().listMine();
    if (!mounted) return;
    List<DistributorItem> customers = [];
    String? customerError;
    List<ScheduledVisitItem> schedules = [];
    String? scheduleError;
    customersResult.when(
      ok: (list) => customers = list,
      err: (message) =>
          customerError = 'Customer details unavailable: $message',
    );
    schedulesResult.when(
      ok: (list) => schedules = list,
      err: (message) =>
          scheduleError = 'Upcoming schedules unavailable: $message',
    );
    r.when(
      ok: (list) => setState(() {
        _items = list;
        _scheduledItems = schedules;
        _customers = customers;
        _placeFilter = '';
        _loading = false;
        _error = [customerError, scheduleError]
            .whereType<String>()
            .join('\n')
            .trim();
        if (_error!.isEmpty) _error = null;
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

  String _visitLocationFor(VisitItem visit) {
    final address = visit.toPlaceAddress.trim();
    if (address.isNotEmpty) return address;
    final destination = visit.toPlaceName.trim();
    if (destination.isNotEmpty && destination != visit.distributorName) {
      return destination;
    }
    for (final customer in _customers) {
      if (customer.id == visit.distributorId) {
        final customerAddress = customer.address.trim();
        final city = customer.city.trim();
        if (customerAddress.isNotEmpty && city.isNotEmpty) {
          return '$customerAddress, $city';
        }
        if (customerAddress.isNotEmpty) return customerAddress;
        if (city.isNotEmpty) return city;
        break;
      }
    }
    final fromAddress = visit.fromPlaceAddress.trim();
    if (fromAddress.isNotEmpty) return fromAddress;
    final fromPlace = visit.fromPlaceName.trim();
    return fromPlace.isEmpty ? 'Location not recorded' : fromPlace;
  }

  List<String> _placeOptions(Iterable<VisitItem> visits) {
    final places = visits
        .expand((visit) => [_fromPlaceFor(visit), _toPlaceFor(visit)])
        .followedBy(_scheduledItems.map((visit) => visit.locationName))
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
    return _isSameDay(checkIn, DateTime.now());
  }

  bool _isSameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  Future<void> _cancelScheduled(ScheduledVisitItem schedule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel scheduled visit?'),
        content:
            Text('Cancel the visit planned with ${schedule.distributorName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep visit'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel visit'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await ScheduledVisitsRepository().cancel(schedule.id);
    if (!mounted) return;
    result.when(
      ok: (_) => unawaited(_load()),
      err: (message) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      ),
    );
  }

  Future<void> _showVisitFilters(List<String> places) async {
    var status = _statusFilter;
    var dateFilter = _dateFilter;
    var place = _placeFilter;
    var selectedDate = _selectedVisitDate;
    final filters = await showModalBottomSheet<_VisitFilterSelection>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, updateSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Filter visits',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey('status-$status'),
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All visits')),
                    DropdownMenuItem(
                      value: 'upcoming',
                      child: Text('Upcoming'),
                    ),
                    DropdownMenuItem(
                      value: 'completed',
                      child: Text('Completed'),
                    ),
                    DropdownMenuItem(
                      value: 'in_progress',
                      child: Text('In progress'),
                    ),
                  ],
                  onChanged: (value) =>
                      updateSheet(() => status = value ?? 'all'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('date-$dateFilter-${selectedDate?.day}'),
                  initialValue: dateFilter,
                  decoration: const InputDecoration(labelText: 'Date'),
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
                        selectedDate == null
                            ? 'Choose date'
                            : _visitDateLabel(
                                selectedDate!.toIso8601String(),
                              ),
                      ),
                    ),
                  ],
                  onChanged: (value) async {
                    if (value == 'date') {
                      final selected = await showDatePicker(
                        context: context,
                        initialDate: selectedDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(
                          const Duration(days: 365),
                        ),
                      );
                      if (selected != null) {
                        updateSheet(() {
                          dateFilter = 'date';
                          selectedDate = selected;
                        });
                      }
                    } else {
                      updateSheet(() {
                        dateFilter = value ?? 'all';
                        selectedDate = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('place-$place'),
                  initialValue: place,
                  decoration: const InputDecoration(labelText: 'Place'),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('All places'),
                    ),
                    ...places.map(
                      (option) => DropdownMenuItem(
                        value: option,
                        child: Text(
                          option,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => updateSheet(() => place = value ?? ''),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(
                        const _VisitFilterSelection(
                          status: 'all',
                          dateFilter: 'all',
                          selectedDate: null,
                          place: '',
                        ),
                      ),
                      child: const Text('Clear'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.of(sheetContext).pop(
                        _VisitFilterSelection(
                          status: status,
                          dateFilter: dateFilter,
                          selectedDate: selectedDate,
                          place: place,
                        ),
                      ),
                      child: const Text('Apply filters'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (filters == null || !mounted) return;
    setState(() {
      _statusFilter = filters.status;
      _dateFilter = filters.dateFilter;
      _selectedVisitDate = filters.selectedDate;
      _placeFilter = filters.place;
    });
  }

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

  Future<void> _startScheduled(ScheduledVisitItem schedule) async {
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
          scheduledVisit: schedule,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (visit == null || !mounted) return;
    await _load();
    if (mounted) await _openActiveVisit(visit);
  }

  Future<void> _add() async {
    final visit = await Navigator.of(context).push<ScheduledVisitItem>(
      MaterialPageRoute(
        builder: (_) => AddVisitPage(
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (visit == null || !mounted) return;
    await _load();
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

  void _showAllVisits() {
    _search.clear();
    setState(() {
      _searchQuery = '';
      _statusFilter = 'all';
      _dateFilter = 'all';
      _selectedVisitDate = null;
      _placeFilter = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchQuery.trim().toLowerCase();
    final visibleItems =
        filterVisitsByStatus(_filterPlaces(_items), status: _statusFilter)
            .where((visit) {
      final matchesQuery = query.isEmpty ||
          visit.distributorName.toLowerCase().contains(query) ||
          _fromPlaceFor(visit).toLowerCase().contains(query) ||
          _toPlaceFor(visit).toLowerCase().contains(query) ||
          visit.remarks.toLowerCase().contains(query);
      return _matchesDate(visit) && matchesQuery;
    }).toList();
    final sortedItems = [...visibleItems]..sort((first, second) {
        final firstDate = DateTime.tryParse(first.checkIn) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final secondDate = DateTime.tryParse(second.checkIn) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return secondDate.compareTo(firstDate);
      });
    final upcomingItems =
        sortedItems.where((visit) => _visitStatus(visit) == 'upcoming').toList()
          ..sort((first, second) {
            final firstDate = DateTime.tryParse(first.checkIn) ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final secondDate = DateTime.tryParse(second.checkIn) ??
                DateTime.fromMillisecondsSinceEpoch(0);
            return firstDate.compareTo(secondDate);
          });
    final recentItems = sortedItems
        .where((visit) => _visitStatus(visit) != 'upcoming')
        .toList();
    final visibleSchedules = _scheduledItems.where((schedule) {
      if (_statusFilter != 'all' && _statusFilter != 'upcoming') return false;
      final scheduledAt = DateTime.tryParse(schedule.scheduledAt)?.toLocal();
      if (scheduledAt == null) return false;
      if (_dateFilter == 'today' && !_isSameDay(scheduledAt, DateTime.now())) {
        return false;
      }
      if (_dateFilter == 'date' &&
          _selectedVisitDate != null &&
          !_isSameDay(scheduledAt, _selectedVisitDate!)) {
        return false;
      }
      if (_placeFilter.isNotEmpty && schedule.locationName != _placeFilter) {
        return false;
      }
      return query.isEmpty ||
          schedule.distributorName.toLowerCase().contains(query) ||
          schedule.locationName.toLowerCase().contains(query) ||
          schedule.locationAddress.toLowerCase().contains(query) ||
          schedule.purpose.toLowerCase().contains(query) ||
          schedule.remarks.toLowerCase().contains(query);
    }).toList()
      ..sort((first, second) {
        final firstDate = DateTime.tryParse(first.scheduledAt) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final secondDate = DateTime.tryParse(second.scheduledAt) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return firstDate.compareTo(secondDate);
      });
    final places = _placeOptions(_items);
    final statusCounts = <String, int>{
      'all': _items.length + _scheduledItems.length,
      for (final status in ['completed', 'upcoming', 'in_progress'])
        status: _items.where((visit) => _visitStatus(visit) == status).length +
            (status == 'upcoming' ? _scheduledItems.length : 0),
    };

    Widget visitCard(VisitItem visit) {
      final status = _visitStatus(visit);
      return _VisitRecordCard(
        visit: visit,
        location: _visitLocationFor(visit),
        status: status,
        onOpen: () => _showDetails(visit),
        onStart: () => unawaited(_start()),
        onContinue: () => unawaited(_openActiveVisit(visit)),
        onCheckOut: () => unawaited(_checkout(visit)),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: 70,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: FtTheme.navy,
        scrolledUnderElevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Field Visits',
              style: TextStyle(
                color: Color(0xFF101A35),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              'Plan, start and track customer visits',
              style: TextStyle(
                color: Color(0xFF303A50),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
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
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FieldTrackActionButton(
        label: 'Add Visit',
        onPressed: _add,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                children: [
                  const _VisitsHero(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _VisitSummaryMetric(
                          label: 'All Visits',
                          value: statusCounts['all'] ?? 0,
                          icon: Icons.event_available_outlined,
                          accent: FtTheme.emerald,
                          highlighted: _statusFilter == 'all',
                          onTap: () => setState(() => _statusFilter = 'all'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _VisitSummaryMetric(
                          label: 'Completed',
                          value: statusCounts['completed'] ?? 0,
                          icon: Icons.check_circle_outline_rounded,
                          accent: FtTheme.navy,
                          highlighted: _statusFilter == 'completed',
                          onTap: () =>
                              setState(() => _statusFilter = 'completed'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _VisitSummaryMetric(
                          label: 'Upcoming',
                          value: statusCounts['upcoming'] ?? 0,
                          icon: Icons.event_available_outlined,
                          accent: FtTheme.emerald,
                          highlighted: _statusFilter == 'upcoming',
                          onTap: () =>
                              setState(() => _statusFilter = 'upcoming'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _VisitViewToggle(
                    showMap: _showMap,
                    onChanged: (showMap) => setState(() => _showMap = showMap),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 50,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: const Color(0xFFE0E5EC)),
                          ),
                          child: TextField(
                            controller: _search,
                            onChanged: (value) =>
                                setState(() => _searchQuery = value),
                            decoration: InputDecoration(
                              hintText: 'Search by customer, place...',
                              hintStyle: const TextStyle(
                                color: Color(0xFF495365),
                                fontSize: 13,
                              ),
                              prefixIcon: const FtAppIcon(
                                Icons.search_rounded,
                                color: Color(0xFF344054),
                              ),
                              suffixIcon: _search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        _search.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                      icon:
                                          const FtAppIcon(Icons.close_rounded),
                                    ),
                              border: InputBorder.none,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _VisitFilterButton(
                        active: _statusFilter != 'all' ||
                            _dateFilter != 'all' ||
                            _placeFilter.isNotEmpty,
                        onPressed: () => _showVisitFilters(places),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    _ErrorCard(message: _error!),
                  ],
                  const SizedBox(height: 16),
                  if (visibleItems.isEmpty &&
                      visibleSchedules.isEmpty &&
                      _error == null) ...[
                    _EmptyCard(
                      icon: Icons.storefront_outlined,
                      title: _items.isEmpty && _scheduledItems.isEmpty
                          ? 'No visits yet'
                          : 'No visits match these filters',
                      message: _items.isEmpty && _scheduledItems.isEmpty
                          ? 'Your saved customer visits will appear here.'
                          : 'Adjust the search or filters to see visits.',
                    ),
                  ] else if (_showMap)
                    _VisitHistoryMap(
                      visits: visibleItems,
                      scheduledVisits: visibleSchedules,
                      onVisitTap: _showDetails,
                      onScheduledVisitTap: _startScheduled,
                    )
                  else ...[
                    if (upcomingItems.isNotEmpty ||
                        visibleSchedules.isNotEmpty) ...[
                      _VisitSectionHeading(
                        title: 'Upcoming Visits '
                            '(${upcomingItems.length + visibleSchedules.length})',
                      ),
                      const SizedBox(height: 10),
                      ...upcomingItems.map(visitCard),
                      ...visibleSchedules.map(
                        (schedule) => _ScheduledVisitCard(
                          schedule: schedule,
                          onStart: () => unawaited(_startScheduled(schedule)),
                          onCancel: () => unawaited(_cancelScheduled(schedule)),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (recentItems.isNotEmpty) ...[
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Recent Visits',
                              style: TextStyle(
                                color: Color(0xFF101A35),
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _showAllVisits,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'View All',
                                  style: TextStyle(
                                    color: FtTheme.emeraldDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(width: 4),
                                FtAppIcon(
                                  Icons.arrow_forward_rounded,
                                  size: 18,
                                  color: FtTheme.emeraldDark,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...recentItems.map(visitCard),
                    ],
                    if (recentItems.isEmpty &&
                        upcomingItems.isEmpty &&
                        visibleSchedules.isNotEmpty) ...[
                      const _VisitSectionHeading(title: 'Recent Visits'),
                      const SizedBox(height: 6),
                      Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Completed visits will appear here.',
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
    );
  }
}

class _VisitFilterSelection {
  const _VisitFilterSelection({
    required this.status,
    required this.dateFilter,
    required this.selectedDate,
    required this.place,
  });

  final String status;
  final String dateFilter;
  final DateTime? selectedDate;
  final String place;
}

class _VisitHistoryMap extends StatelessWidget {
  const _VisitHistoryMap({
    required this.visits,
    required this.scheduledVisits,
    required this.onVisitTap,
    required this.onScheduledVisitTap,
  });

  final List<VisitItem> visits;
  final List<ScheduledVisitItem> scheduledVisits;
  final ValueChanged<VisitItem> onVisitTap;
  final ValueChanged<ScheduledVisitItem> onScheduledVisitTap;

  @override
  Widget build(BuildContext context) {
    final plottedVisits = visits
        .map((visit) => (visit: visit, point: _visitPoint(visit)))
        .where((entry) => entry.point != null)
        .toList();
    final plottedSchedules = scheduledVisits
        .map(
          (schedule) => (
            schedule: schedule,
            point: LatLng(
              schedule.locationLatitude,
              schedule.locationLongitude,
            ),
          ),
        )
        .toList();
    if (plottedVisits.isEmpty && plottedSchedules.isEmpty) {
      return const _EmptyCard(
        icon: Icons.location_off_outlined,
        title: 'No visit GPS points',
        message: 'Map view needs saved visit coordinates. Open a visit for '
            'its location details or return to the list.',
      );
    }

    final points = [
      ...plottedVisits.map((entry) => entry.point!),
      ...plottedSchedules.map((entry) => entry.point),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A14213D),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const FtAppIcon(
                    Icons.map_outlined,
                    color: Color(0xFF175CD3),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Visit locations',
                        style: TextStyle(
                          color: Color(0xFF101A35),
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${plottedVisits.length} visits · '
                        '${plottedSchedules.length} scheduled',
                        style: TextStyle(
                          color: Color(0xFF667085),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2FF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${points.length} pins',
                    style: TextStyle(
                      color: Color(0xFF175CD3),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              children: const [
                _VisitMapLegendItem(
                  color: Color(0xFF2563EB),
                  label: 'Completed / active',
                ),
                _VisitMapLegendItem(
                  color: Color(0xFFB45309),
                  label: 'Scheduled',
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(18),
            ),
            child: SizedBox(
              height: 320,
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
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'app.fieldtrack.employee',
                      ),
                      MarkerLayer(
                        markers: [
                          ...plottedVisits.map((entry) {
                            final visit = entry.visit;
                            return Marker(
                              point: entry.point!,
                              width: 48,
                              height: 48,
                              child: GestureDetector(
                                onTap: () => onVisitTap(visit),
                                child: Tooltip(
                                  message: visit.distributorName,
                                  child: FtAppIcon(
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
                          }),
                          ...plottedSchedules.map((entry) {
                            final schedule = entry.schedule;
                            return Marker(
                              point: entry.point,
                              width: 48,
                              height: 48,
                              child: GestureDetector(
                                onTap: () => onScheduledVisitTap(schedule),
                                child: Tooltip(
                                  message: schedule.distributorName,
                                  child: const FtAppIcon(
                                    Icons.location_on_rounded,
                                    color: Color(0xFFB45309),
                                    size: 38,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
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
                        padding:
                            EdgeInsets.symmetric(horizontal: 6, vertical: 3),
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
          ),
        ],
      ),
    );
  }
}

class _VisitMapLegendItem extends StatelessWidget {
  const _VisitMapLegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF475467),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
}

class _VisitsHero extends StatelessWidget {
  const _VisitsHero();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final artWidth = (constraints.maxWidth * .43).clamp(130.0, 205.0);
          return Container(
            height: 136,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFEDF4FF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(17, 18, 0, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Text(
                          'Customer Visits',
                          style: TextStyle(
                            color: Color(0xFF101A35),
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.35,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Create, track and manage your customer visits.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFF303A50),
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: artWidth,
                  height: 124,
                  child: const _VisitMapHeroArt(),
                ),
              ],
            ),
          );
        },
      );
}

class _VisitMapHeroArt extends StatelessWidget {
  const _VisitMapHeroArt();

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _FoldedVisitMapPainter()),
          ),
          Positioned(
            right: MediaQuery.sizeOf(context).width < 380 ? 24 : 38,
            top: 0,
            child: const FtAppIcon(
              Icons.location_on_rounded,
              color: Color(0xFF0756CF),
              size: 58,
              shadows: [
                Shadow(
                  color: Color(0x30213F7A),
                  blurRadius: 5,
                  offset: Offset(0, 3),
                ),
              ],
            ),
          ),
        ],
      );
}

class _FoldedVisitMapPainter extends CustomPainter {
  const _FoldedVisitMapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 200, size.height / 120);

    final map = ui.Path()
      ..moveTo(6, 73)
      ..lineTo(54, 46)
      ..lineTo(97, 56)
      ..lineTo(143, 38)
      ..lineTo(194, 66)
      ..lineTo(145, 98)
      ..lineTo(98, 86)
      ..lineTo(54, 104)
      ..close();
    canvas.drawShadow(map, const Color(0x33264068), 7, true);
    canvas.drawPath(map, Paint()..color = const Color(0xFFFFFFFF));

    final leftLand = ui.Path()
      ..moveTo(14, 71)
      ..lineTo(53, 50)
      ..lineTo(69, 55)
      ..lineTo(47, 70)
      ..lineTo(19, 84)
      ..close();
    final middleLand = ui.Path()
      ..moveTo(101, 57)
      ..lineTo(142, 41)
      ..lineTo(157, 50)
      ..lineTo(131, 64)
      ..lineTo(107, 65)
      ..close();
    final rightLand = ui.Path()
      ..moveTo(152, 72)
      ..lineTo(182, 65)
      ..lineTo(188, 69)
      ..lineTo(150, 91)
      ..lineTo(136, 86)
      ..close();
    final landPaint = Paint()..color = const Color(0xFF91D36F);
    canvas
      ..drawPath(leftLand, landPaint)
      ..drawPath(middleLand, landPaint)
      ..drawPath(rightLand, landPaint);

    final foldPaint = Paint()
      ..color = const Color(0xFFD4DFEC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas
      ..drawLine(const Offset(54, 46), const Offset(54, 104), foldPaint)
      ..drawLine(const Offset(97, 56), const Offset(98, 86), foldPaint)
      ..drawLine(const Offset(143, 38), const Offset(145, 98), foldPaint)
      ..drawPath(
        map,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FoldedVisitMapPainter oldDelegate) => false;
}

class _VisitSummaryMetric extends StatelessWidget {
  const _VisitSummaryMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 91,
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 9),
            decoration: BoxDecoration(
              color: highlighted ? const Color(0xFFEAF2FF) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: highlighted
                    ? const Color(0xFFD5E4FB)
                    : const Color(0xFFE2E6EC),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                FtAppIcon(icon, color: accent, size: 24),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF202A3D),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$value',
                  style: TextStyle(
                    color: accent,
                    fontSize: 20,
                    height: .9,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _VisitViewToggle extends StatelessWidget {
  const _VisitViewToggle({
    required this.showMap,
    required this.onChanged,
  });

  final bool showMap;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        height: 54,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFE2E6EC)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _VisitViewSegment(
                key: const ValueKey('visit_view_list'),
                selected: !showMap,
                icon: Icons.format_list_bulleted_rounded,
                label: 'Visit List',
                onTap: () => onChanged(false),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 7),
              child: VerticalDivider(width: 1, color: Color(0xFFE2E6EC)),
            ),
            Expanded(
              child: _VisitViewSegment(
                key: const ValueKey('visit_view_map'),
                selected: showMap,
                icon: Icons.map_outlined,
                label: 'Visit Map',
                onTap: () => onChanged(true),
              ),
            ),
          ],
        ),
      );
}

class _VisitViewSegment extends StatelessWidget {
  const _VisitViewSegment({
    super.key,
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFFEAF2FF) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FtAppIcon(
                icon,
                size: 20,
                color: selected ? const Color(0xFF175CD3) : FtTheme.navy,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: selected ? const Color(0xFF175CD3) : FtTheme.navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
}

class _VisitFilterButton extends StatelessWidget {
  const _VisitFilterButton({
    required this.active,
    required this.onPressed,
  });

  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(15),
          child: SizedBox(
            width: 52,
            height: 50,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const FtAppIcon(
                  Icons.filter_alt_outlined,
                  color: FtTheme.emeraldDark,
                  size: 25,
                ),
                if (active)
                  Positioned(
                    top: 8,
                    right: 9,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: FtTheme.emerald,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _VisitSectionHeading extends StatelessWidget {
  const _VisitSectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          color: Color(0xFF101A35),
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: -.3,
        ),
      );
}

class _ScheduledVisitCard extends StatelessWidget {
  const _ScheduledVisitCard({
    required this.schedule,
    required this.onStart,
    required this.onCancel,
  });

  final ScheduledVisitItem schedule;
  final VoidCallback onStart;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
          side: const BorderSide(color: Color(0xFFE4E8EF)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 46,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const FtAppIcon(
                      Icons.storefront_outlined,
                      color: FtTheme.emeraldDark,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          schedule.distributorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF101A35),
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          schedule.locationName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF344054),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Upcoming',
                      style: TextStyle(
                        color: FtTheme.emeraldDark,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  const FtAppIcon(
                    Icons.calendar_month_outlined,
                    size: 16,
                    color: Color(0xFF344054),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      _visitDateLabel(schedule.scheduledAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFF202A3D),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const FtAppIcon(
                    Icons.access_time_rounded,
                    size: 16,
                    color: Color(0xFF344054),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _formatClock(schedule.scheduledAt),
                    style: TextStyle(
                      color: Color(0xFF202A3D),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (schedule.purpose.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Purpose · ${schedule.purpose}',
                  style: const TextStyle(
                    color: Color(0xFF475569),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 7),
              Row(
                children: [
                  TextButton(
                    onPressed: onCancel,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFB91C1C),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 38),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: onStart,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: FtTheme.emeraldDark,
                      side: const BorderSide(color: FtTheme.emerald),
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: const FtAppIcon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Start Visit'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

class _VisitRecordCard extends StatelessWidget {
  const _VisitRecordCard({
    required this.visit,
    required this.location,
    required this.status,
    required this.onOpen,
    required this.onStart,
    required this.onContinue,
    required this.onCheckOut,
  });

  final VisitItem visit;
  final String location;
  final String status;
  final VoidCallback onOpen;
  final VoidCallback onStart;
  final VoidCallback onContinue;
  final VoidCallback onCheckOut;

  @override
  Widget build(BuildContext context) {
    final isUpcoming = status == 'upcoming';
    final isActive = status == 'in_progress' && visit.isOpen;
    final time = visit.checkOut == null
        ? _formatClock(visit.checkIn)
        : '${_formatClock(visit.checkIn)} – ${_formatClock(visit.checkOut!)}';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: const BorderSide(color: Color(0xFFE4E8EF)),
      ),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const FtAppIcon(
                      Icons.storefront_outlined,
                      color: FtTheme.emeraldDark,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          visit.distributorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF101A35),
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const FtAppIcon(
                              Icons.location_on_outlined,
                              color: Color(0xFF334155),
                              size: 15,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF344054),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _VisitStatusBadge(status: status),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const FtAppIcon(
                    Icons.calendar_month_outlined,
                    color: Color(0xFF344054),
                    size: 17,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      _visitDateLabel(visit.checkIn),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF202A3D),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: SizedBox(
                      height: 20,
                      child: VerticalDivider(
                        width: 1,
                        color: Color(0xFFD8DEE8),
                      ),
                    ),
                  ),
                  const FtAppIcon(
                    Icons.access_time_rounded,
                    color: Color(0xFF344054),
                    size: 17,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      time,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF202A3D),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (isUpcoming) ...[
                    const SizedBox(width: 6),
                    OutlinedButton.icon(
                      onPressed: onStart,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: FtTheme.emeraldDark,
                        side: const BorderSide(color: FtTheme.emerald),
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      icon: const FtAppIcon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Start Visit'),
                    ),
                  ],
                ],
              ),
              if (visit.remarks.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FtAppIcon(
                      Icons.sticky_note_2_outlined,
                      color: Color(0xFF475569),
                      size: 17,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        visit.remarks.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF344054),
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (isActive) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 6,
                    children: [
                      TextButton.icon(
                        onPressed: onContinue,
                        icon: const FtAppIcon(Icons.timer_outlined, size: 17),
                        label: const Text('Continue'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: onCheckOut,
                        icon: const FtAppIcon(Icons.logout_rounded, size: 17),
                        label: const Text('Check out'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VisitStatusBadge extends StatelessWidget {
  const _VisitStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, icon, color, background) = switch (status) {
      'upcoming' => (
          'Upcoming',
          Icons.access_time_rounded,
          FtTheme.emeraldDark,
          const Color(0xFFEAF2FF),
        ),
      'in_progress' => (
          'In progress',
          Icons.play_circle_outline_rounded,
          const Color(0xFFB45309),
          const Color(0xFFFFF3D6),
        ),
      _ => (
          'Completed',
          Icons.check_circle_rounded,
          FtTheme.emeraldDark,
          const Color(0xFFEAF2FF),
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FtAppIcon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

String _visitStatusFor(VisitItem visit) {
  final checkIn = DateTime.tryParse(visit.checkIn)?.toLocal();
  if (visit.checkOut == null &&
      checkIn != null &&
      checkIn.isAfter(DateTime.now())) {
    return 'upcoming';
  }
  if (visit.isOpen) return 'in_progress';
  return 'completed';
}

List<VisitItem> filterVisitsByStatus(
  Iterable<VisitItem> visits, {
  required String status,
}) {
  if (status == 'all') return visits.toList();
  return visits.where((visit) => _visitStatusFor(visit) == status).toList();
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
    this.onOpenProfile,
  });

  final VisitItem visit;
  final DistributorItem? customer;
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
      backgroundColor: FtTheme.canvas(context),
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
            FtAppIcon(icon, size: 15, color: const Color(0xFF64748B)),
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1768F2),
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
                          color: Color(0xFF1768F2),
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
                          color: const Color(0xFF1768F2),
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
                      icon: const FtAppIcon(Icons.calendar_month_rounded),
                      label: const Text('Apply for Leave'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1768F2),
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
            FtAppIcon(icon, color: color, size: 20),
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
          color: Theme.of(context).colorScheme.surface,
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
              child: const FtAppIcon(
                Icons.event_available_rounded,
                color: Color(0xFF1768F2),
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
            const FtAppIcon(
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
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFDCE6FB)),
          ),
          child: Row(
            children: [
              const FtAppIcon(
                Icons.calendar_month_rounded,
                color: Color(0xFF1768F2),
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
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDCE6FB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FtAppIcon(Icons.policy_outlined, color: Color(0xFF1768F2)),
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
          color: Theme.of(context).colorScheme.surface,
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
                              ? const Color(0xFF1768F2)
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
                            ? const Color(0xFF1768F2)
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
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCE6FB)),
        ),
        child: Row(
          children: [
            const FtAppIcon(
              Icons.beach_access_rounded,
              color: Color(0xFF1768F2),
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
                      color: Color(0xFF1768F2),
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
          FtAppIcon(Icons.location_on_rounded, size: 28),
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1768F2),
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
                    icon: const FtAppIcon(Icons.add_rounded),
                    label: const Text('Create Report'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: const Color(0xFF1768F2),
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
                      FtAppIcon(
                        Icons.download_rounded,
                        color: Color(0xFF1768F2),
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
                                const FtAppIcon(
                                  Icons.description_rounded,
                                  color: Color(0xFF1768F2),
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
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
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
                                  : const FtAppIcon(Icons.download_rounded),
                              label: Text(
                                _downloadingId == report.id
                                    ? 'Preparing…'
                                    : 'Download Report',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF1768F2),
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
  String _viewMode = 'Month';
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

  void _changeMonth(int offset) {
    final month = DateTime(_selectedMonth.year, _selectedMonth.month + offset);
    if (month.isAfter(DateTime(_today.year, _today.month))) return;
    setState(() => _selectedMonth = month);
  }

  Future<void> _exportAttendance() async {
    final records = _items.where((item) {
      final date = DateTime.tryParse(item.workDate);
      return date != null &&
          date.year == _selectedMonth.year &&
          date.month == _selectedMonth.month;
    });
    final csv = StringBuffer('Date,Status,Check in,Check out\r\n');
    for (final record in records) {
      csv
        ..write(
          '${_reportCsvCell(record.workDate)},'
          '${_reportCsvCell(record.status)},'
          '${_reportCsvCell(record.checkIn ?? '')},'
          '${_reportCsvCell(record.checkOut ?? '')}\r\n',
        );
    }
    try {
      final path = await FileSaver.instance.saveAs(
        name: 'attendance-${_selectedMonth.year}-${_selectedMonth.month}',
        bytes: Uint8List.fromList(utf8.encode(csv.toString())),
        fileExtension: 'csv',
        mimeType: MimeType.csv,
        dialogTitle: 'Export attendance',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            path == null
                ? 'Attendance export cancelled.'
                : 'Attendance exported as CSV.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not export attendance: $error')),
      );
    }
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
    final cutoffDay = _selectedMonth.year == _today.year &&
            _selectedMonth.month == _today.month
        ? _today.day
        : DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
    final dayOffDays = List.generate(cutoffDay, (index) {
      final date =
          DateTime(_selectedMonth.year, _selectedMonth.month, index + 1);
      return date.weekday == DateTime.saturday ||
          date.weekday == DateTime.sunday;
    }).where((isDayOff) => isDayOff).length;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: 70,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Colors.black,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: FtAppIcon(
            Icons.arrow_back_rounded,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFE7F0FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: FtAppIcon(
                Icons.calendar_month_rounded,
                color: Theme.of(context).colorScheme.onSurface,
                size: 23,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Attendance',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'View and manage employee attendance',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF53627A),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const NotificationsPage(),
              ),
            ),
            icon: const FtAppIcon(Icons.notifications_none_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: 'Export attendance',
            onSelected: (value) {
              if (value == 'csv') _exportAttendance();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'csv',
                child: Text('Export as CSV'),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFB8CEF5)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FtAppIcon(
                      Icons.download_rounded,
                      size: 17,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Export',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
              avatarBackgroundColor: const Color(0xFFE5F0FF),
              avatarForegroundColor: const Color(0xFF1768F2),
            )
          else
            const CircleAvatar(
              radius: 19,
              backgroundColor: Color(0xFFE5F0FF),
              child: Text(
                'E',
                style: TextStyle(
                  color: Color(0xFF1768F2),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
                children: [
                  _AttendanceControls(
                    month: _selectedMonth,
                    viewMode: _viewMode,
                    onPreviousMonth: () => _changeMonth(-1),
                    onSelectMonth: _selectMonth,
                    onViewModeChanged: (mode) =>
                        setState(() => _viewMode = mode),
                  ),
                  const SizedBox(height: 10),
                  if (_error != null)
                    _AttendanceLoadError(message: _error!, onRetry: _load),
                  if (_leaveError != null)
                    _AttendanceLoadError(
                      message:
                          'Leave records could not be loaded: $_leaveError',
                      onRetry: _load,
                    ),
                  if (_viewMode == 'Month')
                    _AttendanceMonthCalendar(
                      month: _selectedMonth,
                      today: _today,
                      records: recordsByDate,
                      leaveDays: leaveDays,
                    )
                  else if (_viewMode == 'Week')
                    _AttendanceWeekCalendar(
                      today: _today,
                      records: recordsByDate,
                      leaveDays: leaveDays,
                    )
                  else if (monthRecords.isEmpty)
                    const _EmptyCard(
                      icon: Icons.event_busy_outlined,
                      title: 'No attendance records',
                      message:
                          'Your saved attendance records will appear here.',
                    )
                  else
                    ...monthRecords.map(
                      (record) => _StandardAttendanceRecordCard(
                        record: record,
                        isToday: record.workDate == _workDateKey(_today),
                      ),
                    ),
                  const SizedBox(height: 10),
                  _AttendanceMonthSummary(
                    present: presentDays.length,
                    leave: leaveDays.length,
                    absent: absentDays.length,
                    dayOff: dayOffDays,
                  ),
                ],
              ),
            ),
    );
  }
}

class _AttendanceControls extends StatelessWidget {
  const _AttendanceControls({
    required this.month,
    required this.viewMode,
    required this.onPreviousMonth,
    required this.onSelectMonth,
    required this.onViewModeChanged,
  });

  final DateTime month;
  final String viewMode;
  final VoidCallback onPreviousMonth;
  final VoidCallback onSelectMonth;
  final ValueChanged<String> onViewModeChanged;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          SizedBox(
            width: 30,
            height: 36,
            child: IconButton(
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              tooltip: 'Previous month',
              onPressed: onPreviousMonth,
              icon: const FtAppIcon(Icons.chevron_left_rounded, size: 22),
              color: const Color(0xFF26334B),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: onSelectMonth,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E9F3)),
                  ),
                  child: Row(
                    children: [
                      const FtAppIcon(
                        Icons.calendar_today_rounded,
                        color: Color(0xFF26334B),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${_monthLabel(month.month)} ${month.year}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF1F2D45),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const FtAppIcon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: Color(0xFF26334B),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 7),
          for (final mode in const ['Month', 'Week', 'List'])
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: _AttendanceViewButton(
                label: mode,
                selected: viewMode == mode,
                onTap: () => onViewModeChanged(mode),
              ),
            ),
        ],
      );
}

class _AttendanceViewButton extends StatelessWidget {
  const _AttendanceViewButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? const Color(0xFF1768F2) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF26334B),
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
}

class _AttendanceWeekCalendar extends StatelessWidget {
  const _AttendanceWeekCalendar({
    required this.today,
    required this.records,
    required this.leaveDays,
  });

  final DateTime today;
  final Map<String, DailyAttendance> records;
  final Set<String> leaveDays;

  @override
  Widget build(BuildContext context) {
    final weekStart = today.subtract(Duration(days: today.weekday % 7));
    const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE0E9FA)),
      ),
      child: Row(
        children: [
          for (var index = 0; index < 7; index++)
            Expanded(
              child: _AttendanceWeekDay(
                date: weekStart.add(Duration(days: index)),
                weekday: weekdays[index],
                today: today,
                record:
                    records[_workDateKey(weekStart.add(Duration(days: index)))],
                isLeave: leaveDays.contains(
                  _workDateKey(weekStart.add(Duration(days: index))),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AttendanceWeekDay extends StatelessWidget {
  const _AttendanceWeekDay({
    required this.date,
    required this.weekday,
    required this.today,
    required this.record,
    required this.isLeave,
  });

  final DateTime date;
  final String weekday;
  final DateTime today;
  final DailyAttendance? record;
  final bool isLeave;

  @override
  Widget build(BuildContext context) {
    final status = record?.status.toLowerCase();
    final isToday = date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final color = status == 'present'
        ? const Color(0xFF199D76)
        : status == 'absent'
            ? const Color(0xFFD94A68)
            : isLeave
                ? const Color(0xFF9A5BE8)
                : const Color(0xFF9AA8BC);
    return Column(
      children: [
        Text(
          weekday,
          style: const TextStyle(fontSize: 9, color: Color(0xFF53627A)),
        ),
        const SizedBox(height: 4),
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isToday ? const Color(0xFFE7F0FF) : Colors.transparent,
            shape: BoxShape.circle,
            border: isToday ? Border.all(color: const Color(0xFF1768F2)) : null,
          ),
          child: Text(
            '${date.day}',
            style: TextStyle(
              color:
                  isToday ? const Color(0xFF1768F2) : const Color(0xFF18243A),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ],
    );
  }
}

class _AttendanceMonthSummary extends StatelessWidget {
  const _AttendanceMonthSummary({
    required this.present,
    required this.leave,
    required this.absent,
    required this.dayOff,
  });

  final int present;
  final int leave;
  final int absent;
  final int dayOff;

  @override
  Widget build(BuildContext context) => Container(
        height: 72,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E9FA)),
        ),
        child: Row(
          children: [
            const Expanded(
              child: _AttendanceSummaryCell(
                label: 'This Month',
                icon: Icons.calendar_month_rounded,
                value: null,
                color: Color(0xFF1768F2),
                selected: true,
              ),
            ),
            Expanded(
              child: _AttendanceSummaryCell(
                label: 'Present',
                value: '$present',
                color: const Color(0xFF20A876),
              ),
            ),
            Expanded(
              child: _AttendanceSummaryCell(
                label: 'Leave',
                value: '$leave',
                color: const Color(0xFF9A5BE8),
              ),
            ),
            Expanded(
              child: _AttendanceSummaryCell(
                label: 'Absent',
                value: '$absent',
                color: const Color(0xFFD94A68),
              ),
            ),
            Expanded(
              child: _AttendanceSummaryCell(
                label: 'Day Off',
                value: '$dayOff',
                color: const Color(0xFF9AA8BC),
              ),
            ),
          ],
        ),
      );
}

class _AttendanceSummaryCell extends StatelessWidget {
  const _AttendanceSummaryCell({
    required this.label,
    required this.color,
    this.value,
    this.icon,
    this.selected = false,
  });

  final String label;
  final Color color;
  final String? value;
  final IconData? icon;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
        height: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEAF2FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null)
              FtAppIcon(icon, size: 19, color: color)
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    value ?? '',
                    style: const TextStyle(
                      color: Color(0xFF121A35),
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: selected ? const Color(0xFF17233A) : color,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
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
          color: Theme.of(context).colorScheme.surface,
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
              child: const FtAppIcon(
                Icons.calendar_month_rounded,
                color: Color(0xFF1768F2),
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
                      const FtAppIcon(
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
              child: FtAppIcon(icon, color: color, size: 22),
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

  static const _weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  @override
  Widget build(BuildContext context) {
    final firstWeekday = DateTime(month.year, month.month, 1).weekday % 7;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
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
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: ((firstWeekday + daysInMonth + 6) ~/ 7) * 7,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 1.02,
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
              final isDayOff = date.weekday == DateTime.saturday ||
                  date.weekday == DateTime.sunday;
              final statusColor = status == 'present'
                  ? const Color(0xFF20A876)
                  : status == 'absent'
                      ? const Color(0xFFD94A68)
                      : isLeave
                          ? const Color(0xFF9A5BE8)
                          : const Color(0xFF9AA8BC);
              final statusLabel = status == 'present'
                  ? 'Present'
                  : status == 'absent'
                      ? 'Absent'
                      : isLeave
                          ? 'Leave'
                          : isDayOff
                              ? 'Day Off'
                              : null;
              return Padding(
                padding: const EdgeInsets.all(2),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 3, 3, 2),
                  decoration: BoxDecoration(
                    color: isToday
                        ? const Color(0xFFF0F6FF)
                        : status == 'present'
                            ? const Color(0xFFFAFDFC)
                            : status == 'absent'
                                ? const Color(0xFFFFF8F9)
                                : isLeave
                                    ? const Color(0xFFFCFAFF)
                                    : isDayOff
                                        ? const Color(0xFFF5F7FA)
                                        : Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isToday
                          ? const Color(0xFF1768F2)
                          : const Color(0xFFE5EAF1),
                      width: isToday ? 1.4 : 0.8,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$day',
                        style: TextStyle(
                          color: isToday
                              ? const Color(0xFF1768F2)
                              : const Color(0xFF18243A),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (statusLabel != null) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                statusLabel,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  color: status == 'present'
                                      ? const Color(0xFF26334B)
                                      : statusColor,
                                  fontSize: 7,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (status == 'present' &&
                          _attendanceDurationLabel(record!) != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            _attendanceDurationLabel(record!)!,
                            maxLines: 1,
                            style: const TextStyle(
                              color: Color(0xFF60708A),
                              fontSize: 7,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

String? _attendanceDurationLabel(DailyAttendance record) {
  final checkIn = DateTime.tryParse(record.checkIn ?? '');
  final checkOut = DateTime.tryParse(record.checkOut ?? '');
  if (checkIn == null || checkOut == null) return null;
  final minutes = checkOut.difference(checkIn).inMinutes;
  if (minutes <= 0) return null;
  return '${(minutes / 60).toStringAsFixed(1)}h';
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
          FtAppIcon(icon, size: 13, color: color),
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
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE0E9FA)),
        ),
        child: Column(
          children: [
            const Row(
              children: [
                FtAppIcon(Icons.schedule_rounded, color: Color(0xFF0756E8)),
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
          const FtAppIcon(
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
            icon: FtAppIcon(
              showAll ? Icons.keyboard_arrow_up_rounded : Icons.arrow_forward,
              size: 16,
            ),
            label: Text(showAll ? 'Show Less' : 'View All'),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1768F2),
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
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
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
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1768F2),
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
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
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
                                        FtAppIcon(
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
                      color: Theme.of(context).colorScheme.surface,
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
                          icon: const FtAppIcon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: Text(
                            '${_monthLabel(_selectedDate.month)} ${_selectedDate.year}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Theme.of(context).colorScheme.onSurface,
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
                          icon: const FtAppIcon(Icons.chevron_right_rounded),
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
                    Text(
                      'Daily times and working hours are shown from saved attendance records.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12),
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
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const FtAppIcon(
                  Icons.access_time_filled_rounded,
                  color: Color(0xFF1768F2),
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
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FtAppIcon(icon, size: 15, color: const Color(0xFF1768F2)),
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
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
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
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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
              icon: const FtAppIcon(Icons.refresh),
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
            FtIconSurface(
              icon: icon,
              size: 46,
              iconSize: 23,
              color: color,
              background: color.withValues(alpha: .12),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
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
  Widget build(BuildContext context) => FtCard(
        accentColor: FtTheme.danger,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FtIconSurface(
              icon: Icons.error_outline_rounded,
              size: 38,
              iconSize: 19,
              radius: 12,
              color: FtTheme.danger,
              background: FtTheme.dangerSoft,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ],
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
        padding: EdgeInsets.zero,
        child: FtEmptyState(
          icon: icon,
          title: title,
          message: message,
        ),
      );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final tone = switch (normalized) {
      'approved' || 'accepted' || 'completed' => FtBadgeTone.success,
      'rejected' => FtBadgeTone.danger,
      'open' || 'pending' || 'in_progress' || 'upcoming' => FtBadgeTone.warning,
      'sent' => FtBadgeTone.info,
      _ => FtBadgeTone.neutral,
    };
    final label =
        normalized == 'in_progress' ? 'In progress' : _titleCase(normalized);
    return FtBadge(label: label, tone: tone, dense: true);
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: MediaQuery.sizeOf(context).width < 380 ? 88 : 108,
              child: Text(
                label,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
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

String _visitDateLabel(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  final local = parsed.toLocal();
  final month = _monthLabel(local.month);
  return '${_weekdayLabel(local.weekday)}, ${month.substring(0, 3)} '
      '${local.day}, ${local.year}';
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
