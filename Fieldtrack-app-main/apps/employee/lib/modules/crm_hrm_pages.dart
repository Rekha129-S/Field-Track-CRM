import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

import '../home/app_shell.dart';
import 'clients_page.dart';
import 'leads_page.dart';
import 'lists_pages.dart';
import 'quotation_page.dart';

const _crmScreenBlue = Color(0xFF007BFF);
const _crmScreenBlueSoft = Color(0xFFEAF3FF);
const _crmScreenInk = Color(0xFF111827);
const _crmScreenMuted = Color(0xFF6B7280);
const _crmScreenBorder = Color(0xFFE5E7EB);

class CrmHubPage extends StatelessWidget {
  const CrmHubPage({
    super.key,
    this.onOpenProfile,
    this.attendanceId,
    this.onNavigate,
  });

  final VoidCallback? onOpenProfile;
  final String? attendanceId;
  final ValueChanged<int>? onNavigate;

  @override
  Widget build(BuildContext context) => _ModuleHubPage(
        title: 'CRM',
        subtitle: 'Manage your customers and sales activity.',
        onOpenProfile: onOpenProfile,
        sections: [
          _HubSection(
            title: 'Leads',
            detail: 'Track prospects and follow-ups',
            icon: Icons.business_center_outlined,
            page: LeadsPage(
              onOpenProfile: onOpenProfile,
              onNavigate: onNavigate,
            ),
          ),
          _HubSection(
            title: 'Clients',
            detail: 'Customer profiles and locations',
            icon: Icons.groups_2_outlined,
            page: ClientsPage(onOpenProfile: onOpenProfile),
          ),
          _HubSection(
            title: 'Visits',
            detail: 'Customer visit history and routes',
            icon: Icons.route_outlined,
            page: VisitsPage(
              attendanceId: attendanceId,
              onOpenProfile: onOpenProfile,
              onNavigate: onNavigate,
              onModuleNavigate: onNavigate,
            ),
          ),
          _HubSection(
            title: 'Deals',
            detail: 'Review your sales pipeline',
            icon: Icons.handshake_outlined,
            page: DealsPage(
              onOpenProfile: onOpenProfile,
              onNavigate: onNavigate,
            ),
          ),
          _HubSection(
            title: 'Quotations',
            detail: 'Create and review quotations',
            icon: Icons.request_quote_outlined,
            page: QuotationCreatorPage(onOpenProfile: onOpenProfile),
          ),
        ],
      );
}

class HrmPage extends StatelessWidget {
  const HrmPage({
    super.key,
    this.onOpenProfile,
    this.onOpenEmployees,
  });

  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenEmployees;

  @override
  Widget build(BuildContext context) => _HrmDashboardPage(
        onOpenProfile: onOpenProfile,
        onOpenEmployees: onOpenEmployees,
      );
}

class _HrmDashboardPage extends StatelessWidget {
  const _HrmDashboardPage({this.onOpenProfile, this.onOpenEmployees});

  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenEmployees;

  static const _blue = Color(0xFF1768F2);
  static const _navy = Color(0xFF101A3A);
  static const _muted = Color(0xFF52617A);
  static const _modules = [
    _HrmModule(
      title: 'Attendance',
      detail: 'Track daily and monthly attendance',
      icon: Icons.calendar_month_rounded,
      color: Color(0xFF1768F2),
      tint: Color(0xFFE5F0FF),
    ),
    _HrmModule(
      title: 'Leave',
      detail: 'Manage leave requests and balance',
      icon: Icons.beach_access_rounded,
      color: Color(0xFF9A5BE8),
      tint: Color(0xFFF3E9FF),
    ),
    _HrmModule(
      title: 'Payslips',
      detail: 'Generate and download monthly payslips',
      icon: Icons.description_rounded,
      color: Color(0xFF1EAA69),
      tint: Color(0xFFE5F8EE),
    ),
    _HrmModule(
      title: 'Employees',
      detail: 'View and manage employee details',
      icon: Icons.groups_rounded,
      color: Color(0xFFE59B24),
      tint: Color(0xFFFFF4DF),
    ),
  ];

  void _open(BuildContext context, int index) {
    final Widget page;
    switch (index) {
      case 0:
        page = EmployeeAttendancePage(onOpenProfile: onOpenProfile);
        break;
      case 1:
        page = LeavePage(onOpenProfile: onOpenProfile);
        break;
      case 2:
        page = PayslipsPage(onOpenProfile: onOpenProfile);
        break;
      default:
        if (onOpenEmployees == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Employee management is available to managers.'),
            ),
          );
          return;
        }
        onOpenEmployees!();
        return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _showSearch(BuildContext context) {
    final pageContext = context;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        var query = '';
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final matches = List.generate(_modules.length, (index) => index)
                .where((index) => _modules[index]
                    .title
                    .toLowerCase()
                    .contains(query.trim().toLowerCase()))
                .toList();
            return AlertDialog(
              title: const Text('Search HRM'),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'Search modules',
                        prefixIcon: FtAppIcon(Icons.search_rounded),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) => setDialogState(() => query = value),
                    ),
                    const SizedBox(height: 8),
                    for (final index in matches)
                      ListTile(
                        leading: FtAppIcon(
                          _modules[index].icon,
                          color: _modules[index].color,
                        ),
                        title: Text(_modules[index].title),
                        onTap: () {
                          Navigator.of(dialogContext).pop();
                          _open(pageContext, index);
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showQuickActions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < _modules.length; index++)
                ListTile(
                  leading: FtAppIcon(
                    _modules[index].icon,
                    color: _modules[index].color,
                  ),
                  title: Text(_modules[index].title),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _open(context, index);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayName = onOpenProfile == null
        ? 'Employee'
        : FtSupabase.user?.email ?? 'Employee';
    final initial = displayName.trim().isEmpty
        ? 'E'
        : displayName.trim().substring(0, 1).toUpperCase();
    final now = DateTime.now();
    final month = const [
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
    ][now.month - 1];

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(76),
        child: SafeArea(
          bottom: false,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: FtAppIcon(
                    Icons.arrow_back_rounded,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F1FF),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const FtAppIcon(
                    Icons.groups_rounded,
                    color: _blue,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HRM',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Human Resource Management',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Search',
                  onPressed: () => _showSearch(context),
                  icon: const FtAppIcon(Icons.search_rounded, color: _navy),
                ),
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsPage(),
                    ),
                  ),
                  icon: const FtAppIcon(
                    Icons.notifications_none_rounded,
                    color: _navy,
                  ),
                ),
                if (onOpenProfile != null)
                  FtProfileMenuButton(
                    displayName: displayName,
                    onOpenProfile: onOpenProfile!,
                    avatarBackgroundColor: const Color(0xFFE5F0FF),
                    avatarForegroundColor: _blue,
                  )
                else
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: const Color(0xFFE5F0FF),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: _blue,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
            children: [
              _HrmWelcomeCard(
                onQuickActions: () => _showQuickActions(context),
              ),
              const SizedBox(height: 14),
              const _HrmSummaryCards(),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'HR Modules',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _showQuickActions(context),
                    child: const Text('View All  →'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final gap = 10.0;
                  final tileWidth = (constraints.maxWidth - gap) / 2;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (var index = 0; index < _modules.length; index++)
                        SizedBox(
                          width: tileWidth,
                          child: _HrmModuleCard(
                            module: _modules[index],
                            onTap: () => _open(context, index),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),
              _HrmMonthOverview(month: month, year: now.year),
            ],
          ),
        ),
      ),
    );
  }
}

class _HrmModule {
  const _HrmModule({
    required this.title,
    required this.detail,
    required this.icon,
    required this.color,
    required this.tint,
  });

  final String title;
  final String detail;
  final IconData icon;
  final Color color;
  final Color tint;
}

class _HrmWelcomeCard extends StatelessWidget {
  const _HrmWelcomeCard({required this.onQuickActions});

  final VoidCallback onQuickActions;

  @override
  Widget build(BuildContext context) => Container(
        height: 138,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFE8F1FF), Color(0xFFD6E6FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Stack(
          children: [
            Positioned(
              right: 8,
              bottom: 5,
              child: _HrmCalendarIllustration(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 12, 118, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Welcome to HRM 👋',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF101A3A),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Manage your team, attendance, leaves, payroll and more from one platform.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFF24334E),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: onQuickActions,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1768F2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Quick Actions',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          SizedBox(width: 7),
                          FtAppIcon(Icons.keyboard_arrow_down_rounded,
                              size: 19),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _HrmCalendarIllustration extends StatelessWidget {
  const _HrmCalendarIllustration();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 108,
        height: 104,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              bottom: 2,
              child: Container(
                width: 102,
                height: 16,
                decoration: BoxDecoration(
                  color: const Color(0xFFB7D1FB).withValues(alpha: .6),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
            Container(
              width: 82,
              height: 84,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFABC8F5), width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x332D63B8),
                    blurRadius: 12,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    height: 22,
                    decoration: const BoxDecoration(
                      color: Color(0xFF648EF0),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        FtAppIcon(Icons.circle, size: 7, color: Colors.white),
                        FtAppIcon(Icons.circle, size: 7, color: Colors.white),
                      ],
                    ),
                  ),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.all(7),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              _CalendarCell(),
                              SizedBox(width: 5),
                              _CalendarCell(),
                              SizedBox(width: 5),
                              _CalendarCell(),
                            ],
                          ),
                          SizedBox(height: 5),
                          Row(
                            children: [
                              _CalendarCell(),
                              SizedBox(width: 5),
                              _CalendarCell(),
                              SizedBox(width: 5),
                              _CalendarCell(),
                            ],
                          ),
                          SizedBox(height: 5),
                          Row(
                            children: [
                              _CalendarCell(),
                              SizedBox(width: 5),
                              _CalendarCell(),
                              SizedBox(width: 5),
                              _CalendarCell(),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Positioned(
              right: 0,
              bottom: 2,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: Color(0xFF21B681),
                child: FtAppIcon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
            ),
          ],
        ),
      );
}

class _CalendarCell extends StatelessWidget {
  const _CalendarCell();

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          height: 9,
          decoration: BoxDecoration(
            color: const Color(0xFFD8E6FC),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

class _HrmSummaryCards extends StatelessWidget {
  const _HrmSummaryCards();

  @override
  Widget build(BuildContext context) => const Row(
        children: [
          Expanded(
            child: _HrmStatCard(
              label: 'Present',
              value: '24',
              icon: Icons.event_available_rounded,
              color: Color(0xFF199D76),
              tint: Color(0xFFE5F8F1),
              trend: '↑ +8%',
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: _HrmStatCard(
              label: 'On Leave',
              value: '2',
              icon: Icons.beach_access_rounded,
              color: Color(0xFFE8A127),
              tint: Color(0xFFFFF4DF),
              trend: '↑ +2%',
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: _HrmStatCard(
              label: 'Absent',
              value: '0',
              icon: Icons.schedule_rounded,
              color: Color(0xFFD94A68),
              tint: Color(0xFFFFE9EE),
              trend: '↓ −100%',
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: _HrmStatCard(
              label: 'Total Employees',
              value: '26',
              icon: Icons.groups_rounded,
              color: Color(0xFF1768F2),
              tint: Color(0xFFE5F0FF),
            ),
          ),
        ],
      );
}

class _HrmStatCard extends StatelessWidget {
  const _HrmStatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.tint,
    this.trend,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color tint;
  final String? trend;

  @override
  Widget build(BuildContext context) => Container(
        height: 76,
        padding: const EdgeInsets.fromLTRB(7, 7, 6, 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE8EDF5)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C27395B),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: tint, width: 1.5),
                  ),
                  child: FtAppIcon(icon, size: 14, color: color),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (trend != null) ...[
              const Spacer(),
              Text(
                trend!,
                maxLines: 1,
                style: TextStyle(
                  color: trend!.startsWith('↓')
                      ? const Color(0xFFB84056)
                      : const Color(0xFF16834F),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ),
      );
}

class _HrmModuleCard extends StatelessWidget {
  const _HrmModuleCard({required this.module, required this.onTap});

  final _HrmModule module;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            constraints: const BoxConstraints(minHeight: 74),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE8EDF5)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0C27395B),
                  blurRadius: 9,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 46,
                  decoration: BoxDecoration(
                    color: module.tint,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: FtAppIcon(module.icon, color: module.color, size: 24),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        module.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF111A36),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        module.detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF45536B),
                          fontSize: 9,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                CircleAvatar(
                  radius: 13,
                  backgroundColor: const Color(0xFFEAF1FC),
                  child: FtAppIcon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: module.color,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _HrmMonthOverview extends StatelessWidget {
  const _HrmMonthOverview({required this.month, required this.year});

  final String month;
  final int year;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE8EDF5)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C27395B),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final shortMonth = month.substring(0, 3);
                final dateLabel = constraints.maxWidth < 420
                    ? '$shortMonth $year'
                    : '$month $year';
                return Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'This Month Overview',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF111A36),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: OutlinedButton.icon(
                        onPressed: null,
                        icon: const FtAppIcon(Icons.calendar_today_rounded,
                            size: 15),
                        label: Text(
                          dateLabel,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF26334B),
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          visualDensity: VisualDensity.compact,
                          side: const BorderSide(color: Color(0xFFE5EAF2)),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  flex: 8,
                  child: _HrmAttendanceRing(),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  flex: 8,
                  child: _HrmAttendanceLegend(),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 9,
                  child: _HrmWeekBars(),
                ),
              ],
            ),
          ],
        ),
      );
}

class _HrmAttendanceRing extends StatelessWidget {
  const _HrmAttendanceRing();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 92,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 68,
              height: 68,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size.square(68),
                    painter: _HrmRingPainter(),
                  ),
                  const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FtAppIcon(
                        Icons.groups_rounded,
                        color: Color(0xFF218ED4),
                        size: 18,
                      ),
                      Text(
                        '92%',
                        style: TextStyle(
                          color: Color(0xFF121A35),
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Text(
              'Attendance Rate',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF394860),
                fontSize: 8,
              ),
            ),
          ],
        ),
      );
}

class _HrmRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 7;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final background = Paint()
      ..color = const Color(0xFFE7F0FD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9;
    final foreground = Paint()
      ..shader = const SweepGradient(
        colors: [Color(0xFF20A7E8), Color(0xFF1463E7)],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, background);
    canvas.drawArc(
      rect,
      -1.5708,
      6.2832 * .92,
      false,
      foreground,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HrmAttendanceLegend extends StatelessWidget {
  const _HrmAttendanceLegend();

  @override
  Widget build(BuildContext context) => const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _HrmLegendRow(
            color: Color(0xFF20A876),
            label: 'Present',
            value: '24',
          ),
          SizedBox(height: 10),
          _HrmLegendRow(
            color: Color(0xFFE5A322),
            label: 'Leave',
            value: '2',
          ),
          SizedBox(height: 10),
          _HrmLegendRow(
            color: Color(0xFFD94A68),
            label: 'Absent',
            value: '0',
          ),
        ],
      );
}

class _HrmLegendRow extends StatelessWidget {
  const _HrmLegendRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Color(0xFF29364D)),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Color(0xFF18223B),
            ),
          ),
        ],
      );
}

class _HrmWeekBars extends StatelessWidget {
  const _HrmWeekBars();

  @override
  Widget build(BuildContext context) {
    const values = [0.61, 0.79, 0.94, 0.73, 0.55, 0.78];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return SizedBox(
      height: 92,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var index = 0; index < values.length; index++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: values[index],
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF9DC7FA),
                                  Color(0xFF72A8EC),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      days[index],
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: const TextStyle(
                        fontSize: 7,
                        color: Color(0xFF29364D),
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

class _ModuleHubPage extends StatelessWidget {
  const _ModuleHubPage({
    required this.title,
    required this.subtitle,
    required this.sections,
    this.onOpenProfile,
  });

  final String title;
  final String subtitle;
  final List<_HubSection> sections;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(title),
          actions: [
            if (onOpenProfile != null)
              FtProfileMenuButton(
                displayName: FtSupabase.user?.email ?? 'Employee',
                onOpenProfile: onOpenProfile!,
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                FtHeroCard(
                  eyebrow: 'Fildo workspace',
                  title: title,
                  subtitle: subtitle,
                  trailing: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const FtAppIcon(
                      Icons.grid_view_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const FtSectionHeading(
                  title: 'Modules',
                  subtitle: 'Everything you need, one tap away',
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 600) {
                      return Column(
                        children: [
                          for (var index = 0;
                              index < sections.length;
                              index++) ...[
                            if (index > 0) const SizedBox(height: 12),
                            _HubSectionTile(section: sections[index]),
                          ],
                        ],
                      );
                    }
                    const gap = 12.0;
                    final tileWidth = (constraints.maxWidth - gap) / 2;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final section in sections)
                          SizedBox(
                            width: tileWidth,
                            child: _HubSectionTile(section: section),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
}

class _HubSection {
  const _HubSection({
    required this.title,
    required this.detail,
    required this.icon,
    required this.page,
  });

  final String title;
  final String detail;
  final IconData icon;
  final Widget page;
}

class _HubSectionTile extends StatelessWidget {
  const _HubSectionTile({required this.section});

  final _HubSection section;

  @override
  Widget build(BuildContext context) => FtInfoTile(
        icon: section.icon,
        title: section.title,
        subtitle: section.detail,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => section.page),
        ),
      );
}

class DealsPage extends StatefulWidget {
  const DealsPage({super.key, this.onOpenProfile, this.onNavigate});

  final VoidCallback? onOpenProfile;
  final ValueChanged<int>? onNavigate;

  @override
  State<DealsPage> createState() => _DealsPageState();
}

class _DealsPageState extends State<DealsPage> {
  final _search = TextEditingController();
  final List<_DealPreview> _deals = _dealReportStore;
  String _selectedStage = 'all';
  bool _sortByValueDescending = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _addDeal() async {
    final deal = await Navigator.of(context).push<_DealPreview>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _DealEditorPage(onOpenProfile: widget.onOpenProfile),
      ),
    );
    if (deal == null || !mounted) return;
    setState(() => _deals.insert(0, deal));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Deal added to this preview only; not saved.')),
    );
  }

  Future<void> _showDeal(_DealPreview deal) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(deal.name),
            const SizedBox(height: 8),
            FtBadge(
              label: _dealStageLabel(deal.stage),
              tone: _stageTone(deal.stage),
              icon: _stageVisual(deal.stage).icon,
              dense: true,
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FtStatusChip(label: 'PREVIEW ONLY', ok: false),
              const SizedBox(height: 12),
              Text('Company · ${deal.company}'),
              Text('Stage · ${_dealStageLabel(deal.stage)}'),
              Text('Owner · ${deal.owner}'),
              Text('Expected close · ${deal.expectedClose}'),
              Text('Next step · ${deal.nextStep}'),
              if (deal.description.isNotEmpty)
                Text('Description · ${deal.description}'),
              if (deal.contact.isNotEmpty) Text('Contact · ${deal.contact}'),
              if (deal.team.isNotEmpty) Text('Team · ${deal.team}'),
              if (deal.source.isNotEmpty) Text('Source · ${deal.source}'),
              if (deal.priority.isNotEmpty) Text('Priority · ${deal.priority}'),
              Text('Probability · ${deal.probability}%'),
              if (deal.products.isNotEmpty)
                Text('Products · ${deal.products.join(', ')}'),
              if (deal.tags.isNotEmpty) Text('Tags · ${deal.tags}'),
              if (deal.notes.isNotEmpty) Text('Notes · ${deal.notes}'),
              const SizedBox(height: 12),
              Text(
                'Value · ₹${deal.value.toStringAsFixed(0)}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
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

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final filtered = _deals.where((deal) {
      final matchesStage = _selectedStage == 'all' ||
          (_selectedStage == 'in_progress'
              ? ['prospecting', 'proposal', 'negotiation'].contains(deal.stage)
              : deal.stage == _selectedStage);
      final matchesSearch = query.isEmpty ||
          deal.name.toLowerCase().contains(query) ||
          deal.company.toLowerCase().contains(query);
      return matchesStage && matchesSearch;
    }).toList()
      ..sort(
        (a, b) => _sortByValueDescending
            ? b.value.compareTo(a.value)
            : a.value.compareTo(b.value),
      );
    final boardDeals = filtered;
    final wonCount = _deals.where((deal) => deal.stage == 'won').length;
    final inProgressCount = _deals
        .where((deal) =>
            ['prospecting', 'proposal', 'negotiation'].contains(deal.stage))
        .length;
    final lostCount = _deals.where((deal) => deal.stage == 'lost').length;
    final totalValue = _deals.fold<double>(0, (sum, deal) => sum + deal.value);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: _crmScreenInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(Icons.arrow_back_rounded, color: Colors.black),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Deals & Pipeline',
              style: TextStyle(
                color: _crmScreenInk,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              'Track your deals and close more business',
              style: TextStyle(color: _crmScreenMuted, fontSize: 12),
            ),
          ],
        ),
        actions: [
          if (widget.onOpenProfile != null)
            _DealsProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 600
          ? Theme(
              data: Theme.of(context).copyWith(
                colorScheme: Theme.of(context).colorScheme.copyWith(
                      primary: _crmScreenBlue,
                    ),
              ),
              child: FieldTrackMainNavigationBar(
                selectedIndex: 3,
                indicatorColor: _crmScreenBlueSoft,
                onDestinationSelected: (index) {
                  if (index == 3) return;
                  if (widget.onNavigate != null) {
                    widget.onNavigate!(index);
                  } else if (index == 0) {
                    Navigator.of(context).maybePop();
                  }
                },
              ),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: SizedBox(
        width: 176,
        height: 40,
        child: FloatingActionButton.extended(
          onPressed: _addDeal,
          backgroundColor: const Color(0xFF1768F2),
          foregroundColor: Colors.white,
          elevation: 4,
          shape: const StadiumBorder(),
          label: const Text(
            'Add Deal',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              return ListView(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 90),
                children: [
                  _DealsPipelineHero(
                    key: const ValueKey('pipeline_hero'),
                    onTap: () => setState(() => _selectedStage = 'all'),
                  ),
                  const SizedBox(height: 13),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _metricsStrip(
                      totalDeals: _deals.length,
                      wonCount: wonCount,
                      inProgressCount: inProgressCount,
                      lostCount: lostCount,
                      totalValue: totalValue,
                    ),
                  ),
                  if (!wide) ...[
                    const SizedBox(height: 14),
                    _stageSwitcher(
                      totalDeals: _deals.length,
                      wonCount: wonCount,
                      inProgressCount: inProgressCount,
                      lostCount: lostCount,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        _DealToolbarButton(
                          icon: Icons.format_list_numbered_rounded,
                          tooltip: _sortByValueDescending
                              ? 'Sort by value, highest first'
                              : 'Sort by value, lowest first',
                          onTap: () => setState(
                            () => _sortByValueDescending =
                                !_sortByValueDescending,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: TextField(
                              controller: _search,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText: 'Search deals by name, customer...',
                                prefixIcon:
                                    const FtAppIcon(Icons.search_rounded),
                                prefixIconConstraints: const BoxConstraints(
                                  minWidth: 42,
                                  minHeight: 46,
                                ),
                                suffixIcon: PopupMenuButton<String>(
                                  tooltip: 'Filter deals',
                                  padding: EdgeInsets.zero,
                                  icon: const FtAppIcon(
                                    Icons.filter_alt_outlined,
                                    color: _crmScreenBlue,
                                    size: 20,
                                  ),
                                  onSelected: (value) => setState(
                                    () => _selectedStage = value,
                                  ),
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'all',
                                      child: Text('All deals'),
                                    ),
                                    PopupMenuItem(
                                      value: 'won',
                                      child: Text('Won'),
                                    ),
                                    PopupMenuItem(
                                      value: 'in_progress',
                                      child: Text('In Progress'),
                                    ),
                                    PopupMenuItem(
                                      value: 'lost',
                                      child: Text('Lost'),
                                    ),
                                  ],
                                ),
                                suffixIconConstraints: const BoxConstraints(
                                  minWidth: 42,
                                  minHeight: 46,
                                ),
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(13),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE0E7F1),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(13),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE0E7F1),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(13),
                                  borderSide: const BorderSide(
                                    color: _crmScreenBlue,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (wide)
                    _stageBoard(boardDeals)
                  else ...[
                    if (filtered.isEmpty)
                      const FtEmptyState(
                        icon: Icons.handshake_outlined,
                        title: 'No deals here yet',
                        message:
                            'No deals match this stage or search. Try another filter.',
                      )
                    else
                      for (final deal in filtered)
                        _DealPipelineCard(
                          deal: deal,
                          onTap: () => _showDeal(deal),
                        ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _metricsStrip({
    required int totalDeals,
    required int wonCount,
    required int inProgressCount,
    required int lostCount,
    required double totalValue,
  }) {
    final tiles = <Widget>[
      _PipelineMetric(
        key: const ValueKey('pipeline_metric_total'),
        label: 'Total Deals',
        value: '$totalDeals',
        icon: Icons.layers_rounded,
        color: _crmScreenBlue,
        background: Colors.white,
        selected: _selectedStage == 'all',
        onTap: () => setState(() => _selectedStage = 'all'),
      ),
      _PipelineMetric(
        key: const ValueKey('pipeline_metric_won'),
        label: 'Won',
        value: '$wonCount',
        icon: Icons.emoji_events_rounded,
        color: const Color(0xFF168A42),
        background: const Color(0xFFE8F7EA),
        selected: _selectedStage == 'won',
        onTap: () => setState(() => _selectedStage = 'won'),
      ),
      _PipelineMetric(
        key: const ValueKey('pipeline_metric_in_progress'),
        label: 'In Progress',
        value: '$inProgressCount',
        icon: Icons.schedule_rounded,
        color: const Color(0xFFEA7A00),
        background: const Color(0xFFFFF4D9),
        selected: _selectedStage == 'in_progress',
        onTap: () => setState(() => _selectedStage = 'in_progress'),
      ),
      _PipelineMetric(
        key: const ValueKey('pipeline_metric_lost'),
        label: 'Lost',
        value: '$lostCount',
        icon: Icons.cancel_rounded,
        color: const Color(0xFFD61F45),
        background: const Color(0xFFFFE9ED),
        selected: _selectedStage == 'lost',
        onTap: () => setState(() => _selectedStage = 'lost'),
      ),
      _PipelineMetric(
        key: const ValueKey('pipeline_metric_value'),
        label: 'Deal Value',
        value: '₹${((totalValue / 10000).floor() / 10).toStringAsFixed(1)} L',
        icon: Icons.paid_rounded,
        color: _crmScreenBlue,
        background: Colors.white,
        selected: _selectedStage == 'all',
        onTap: () => setState(() {
          _selectedStage = 'all';
          _sortByValueDescending = true;
        }),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < 760) {
          return Row(
            children: [
              for (var index = 0; index < tiles.length; index++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: index == tiles.length - 1 ? 0 : 4,
                    ),
                    child: tiles[index],
                  ),
                ),
            ],
          );
        }
        const columns = 5;
        const gap = 10.0;
        final tileWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in tiles) SizedBox(width: tileWidth, child: tile),
          ],
        );
      },
    );
  }

  Widget _stageSwitcher({
    required int totalDeals,
    required int wonCount,
    required int inProgressCount,
    required int lostCount,
  }) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            _DealFilterPill(
              label: 'All Deals',
              count: totalDeals,
              selected: _selectedStage == 'all',
              onTap: () => setState(() => _selectedStage = 'all'),
            ),
            const SizedBox(width: 8),
            _DealFilterPill(
              label: 'Won',
              count: wonCount,
              selected: _selectedStage == 'won',
              onTap: () => setState(() => _selectedStage = 'won'),
            ),
            const SizedBox(width: 8),
            _DealFilterPill(
              label: 'In Progress',
              count: inProgressCount,
              selected: _selectedStage == 'in_progress',
              onTap: () => setState(() => _selectedStage = 'in_progress'),
            ),
            const SizedBox(width: 8),
            _DealFilterPill(
              label: 'Lost',
              count: lostCount,
              selected: _selectedStage == 'lost',
              onTap: () => setState(() => _selectedStage = 'lost'),
            ),
          ],
        ),
      );

  Widget _stageBoard(List<_DealPreview> deals) {
    const stages = ['prospecting', 'proposal', 'negotiation', 'won', 'lost'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < stages.length; index++) ...[
            if (index > 0) const SizedBox(width: 12),
            _stageColumn(
              stages[index],
              deals.where((deal) => deal.stage == stages[index]).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stageColumn(String stage, List<_DealPreview> deals) {
    final visual = _stageVisual(stage);
    return SizedBox(
      width: 260,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(FtTheme.cardRadius),
          border: Border.all(color: _crmScreenBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                FtIconSurface(
                  icon: visual.icon,
                  size: 30,
                  iconSize: 16,
                  radius: 10,
                  color: visual.color,
                  background: visual.soft,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    visual.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: visual.soft,
                    borderRadius: BorderRadius.circular(FtTheme.pillRadius),
                  ),
                  child: Text(
                    '${deals.length}',
                    style: TextStyle(
                      color: visual.color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (deals.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  'No deals',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12),
                ),
              )
            else
              for (final deal in deals)
                _DealPipelineCard(deal: deal, onTap: () => _showDeal(deal)),
          ],
        ),
      ),
    );
  }
}

class _DealsProfileMenuButton extends StatelessWidget {
  const _DealsProfileMenuButton({
    required this.displayName,
    required this.onOpenProfile,
  });

  final String displayName;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final name = displayName.trim();
    final initial = name.isEmpty ? 'R' : name[0].toUpperCase();
    return PopupMenuButton<String>(
      tooltip: 'Profile menu',
      onSelected: (value) {
        if (value == 'profile') onOpenProfile();
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'profile',
          child: ListTile(
            leading: FtAppIcon(Icons.person_outline_rounded),
            title: Text('Profile'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: CircleAvatar(
          radius: 16,
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: _crmScreenBlue,
          child: Text(
            initial,
            style: const TextStyle(
              color: _crmScreenBlue,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _DealsPipelineHero extends StatelessWidget {
  const _DealsPipelineHero({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: _crmScreenBorder),
    );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: shape,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Container(
          height: 73,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 45,
                height: 45,
                decoration: BoxDecoration(
                  color: _crmScreenBlueSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const FtAppIcon(
                  Icons.handshake_rounded,
                  color: _crmScreenBlue,
                  size: 26,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 208,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Deals Pipeline',
                          style: TextStyle(
                            color: _crmScreenInk,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Manage opportunities, track progress\nand close deals faster.',
                          maxLines: 2,
                          style: TextStyle(
                            color: _crmScreenMuted,
                            fontSize: 11,
                            height: 1.15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const SizedBox(
                width: 48,
                height: 48,
                child: _DealGrowthArtwork(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DealGrowthArtwork extends StatelessWidget {
  const _DealGrowthArtwork();

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: _crmScreenBlueSoft,
          shape: BoxShape.circle,
        ),
        child: const FtAppIcon(
          Icons.bar_chart_rounded,
          color: _crmScreenBlue,
          size: 26,
        ),
      );
}

class _PipelineMetric extends StatelessWidget {
  const _PipelineMetric({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.background,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color background;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(11);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          height: 75,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
          decoration: BoxDecoration(
            color: background,
            borderRadius: radius,
            border: Border.all(
              color: selected ? color : _crmScreenBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FtAppIcon(icon, color: color, size: 16),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _crmScreenInk,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DealFilterPill extends StatelessWidget {
  const _DealFilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? _crmScreenBlueSoft : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? _crmScreenBlue : _crmScreenBorder,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              '$label ($count)',
              style: TextStyle(
                color: selected ? _crmScreenBlue : Colors.black,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      );
}

class _DealToolbarButton extends StatelessWidget {
  const _DealToolbarButton({
    required this.icon,
    this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(
          width: 36,
          height: 36,
          child: FtAppIcon(icon, color: _crmScreenBlue, size: 20),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class _DealPipelineCard extends StatelessWidget {
  const _DealPipelineCard({required this.deal, required this.onTap});

  final _DealPreview deal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isWon = deal.stage == 'won';
    final isLost = deal.stage == 'lost';
    final progress = isWon
        ? 1.0
        : isLost
            ? .3
            : .6;
    final progressColor = isWon
        ? const Color(0xFF16A34A)
        : isLost
            ? const Color(0xFFE11D48)
            : _crmScreenBlue;
    final footer = isWon
        ? 'Closed: ${deal.expectedClose}'
        : isLost
            ? deal.nextStep
            : 'Next Follow-up: ${deal.expectedClose}';
    final amount = _formatIndianDealValue(deal.value);
    final percent = (progress * 100).round();

    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE3E9F2)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 7, 7),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DealIcon(deal.stage),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          deal.company,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _crmScreenInk,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          deal.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF46536B),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const FtAppIcon(
                              Icons.location_on_outlined,
                              size: 16,
                              color: Color(0xFF3D4B63),
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                deal.location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF3D4B63),
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  SizedBox(
                    width: 96,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _DealStatusChip(deal.stage),
                        const SizedBox(height: 9),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Flexible(
                              child: Text(
                                amount,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _crmScreenInk,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            const FtAppIcon(
                              Icons.chevron_right_rounded,
                              color: _crmScreenInk,
                              size: 22,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor: const Color(0xFFE3E7EE),
                        valueColor: AlwaysStoppedAnimation(progressColor),
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    '$percent%',
                    style: const TextStyle(
                      color: Color(0xFF3F4A5E),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              const Divider(height: 14, color: Color(0xFFE8ECF2)),
              Row(
                children: [
                  const FtAppIcon(
                    Icons.calendar_month_outlined,
                    size: 15,
                    color: Color(0xFF354158),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      footer,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF354158),
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const FtAppIcon(
                    Icons.person_outline_rounded,
                    size: 15,
                    color: Color(0xFF354158),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Owner: ${deal.owner}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Color(0xFF354158),
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatIndianDealValue(double value) {
  final digits = value.round().toString();
  if (digits.length <= 3) return '₹$digits';
  var leadingDigits = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (leadingDigits.length > 2) {
    groups.insert(0, leadingDigits.substring(leadingDigits.length - 2));
    leadingDigits = leadingDigits.substring(0, leadingDigits.length - 2);
  }
  groups.insert(0, leadingDigits);
  return '₹${groups.join(',')},${digits.substring(digits.length - 3)}';
}

class _DealIcon extends StatelessWidget {
  const _DealIcon(this.stage);

  final String stage;

  @override
  Widget build(BuildContext context) {
    final isWon = stage == 'won';
    final isLost = stage == 'lost';
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: isWon
            ? const Color(0xFFE8F7EA)
            : isLost
                ? const Color(0xFFF2EAFE)
                : const Color(0xFFFFF1DF),
        shape: BoxShape.circle,
      ),
      child: FtAppIcon(
        isWon
            ? Icons.laptop_chromebook_rounded
            : isLost
                ? Icons.cloud_outlined
                : Icons.apartment_rounded,
        color: isWon
            ? const Color(0xFF168A42)
            : isLost
                ? const Color(0xFF9333EA)
                : const Color(0xFFEA7A00),
        size: 27,
      ),
    );
  }
}

class _DealStatusChip extends StatelessWidget {
  const _DealStatusChip(this.stage);

  final String stage;

  @override
  Widget build(BuildContext context) {
    final isWon = stage == 'won';
    final isLost = stage == 'lost';
    final label = isWon
        ? 'Won'
        : isLost
            ? 'Lost'
            : 'In Progress';
    final color = isWon
        ? const Color(0xFF12A478)
        : isLost
            ? const Color(0xFFE11D48)
            : _crmScreenBlue;
    final background = isWon
        ? const Color(0xFFE8F7F1)
        : isLost
            ? const Color(0xFFFFE8EC)
            : _crmScreenBlueSoft;
    final icon = isWon
        ? Icons.emoji_events_rounded
        : isLost
            ? Icons.cancel_rounded
            : Icons.schedule_rounded;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FtAppIcon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DealEditorPage extends StatefulWidget {
  const _DealEditorPage({this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<_DealEditorPage> createState() => _DealEditorPageState();
}

class _DealEditorPageState extends State<_DealEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _contact = TextEditingController();
  final _value = TextEditingController();
  final _expectedCloseText = TextEditingController();
  final _probability = TextEditingController(text: '10');
  final _tags = TextEditingController();
  final _notes = TextEditingController();
  final _selectedProducts = <String>{};

  String? _company;
  String? _team;
  String? _source;
  String? _priority;
  String _owner = 'Rekha';
  String _stage = 'prospecting';
  DateTime? _expectedClose;

  static const _stageOptions = [
    ('prospecting', 'Cold'),
    ('proposal', 'Warm'),
    ('negotiation', 'Hot'),
    ('won', 'Won'),
    ('lost', 'Lost'),
  ];

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _contact.dispose();
    _value.dispose();
    _expectedCloseText.dispose();
    _probability.dispose();
    _tags.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fields = [
      _DealEditorField(
        icon: Icons.work_outline_rounded,
        label: 'Deal Name *',
        child: _textInput(
          controller: _name,
          hint: 'Enter deal name',
          validator: _required,
          key: const ValueKey('deal_name'),
        ),
      ),
      _DealEditorField(
        icon: Icons.description_outlined,
        label: 'Short Description',
        child: _textInput(
          controller: _description,
          hint: 'e.g. Multi-product Deal',
        ),
      ),
      _DealEditorField(
        icon: Icons.business_outlined,
        label: 'Client / Company *',
        child: _dropdownInput(
          value: _company,
          hint: 'Select company',
          options: {
            ..._dealReportStore.map((deal) => deal.company),
            'Other',
          }.toList(),
          validator: (value) => value == null ? 'Required' : null,
          onChanged: (value) => setState(() => _company = value),
          key: const ValueKey('deal_company'),
        ),
      ),
      _DealEditorField(
        icon: Icons.person_outline_rounded,
        label: 'Contact',
        child: _textInput(
          controller: _contact,
          hint: 'Select contact',
          suffixIcon: const FtAppIcon(Icons.keyboard_arrow_down_rounded),
        ),
      ),
      _DealEditorField(
        icon: Icons.groups_2_outlined,
        label: 'Owner',
        child: _dropdownInput(
          value: _owner,
          hint: 'Select owner',
          options: const ['Rekha', 'You'],
          onChanged: (value) {
            if (value != null) setState(() => _owner = value);
          },
        ),
      ),
      _DealEditorField(
        icon: Icons.groups_outlined,
        label: 'Team',
        child: _textInput(
          hint: 'Select team',
          suffixIcon: const FtAppIcon(Icons.keyboard_arrow_down_rounded),
          onChanged: (value) => _team = value,
        ),
      ),
      _DealEditorField(
        icon: Icons.layers_outlined,
        label: 'Stage *',
        child: _dropdownInput(
          value: _stage,
          hint: 'Select stage',
          options: _stageOptions.map((option) => option.$1).toList(),
          displayValues: _stageOptions.map((option) => option.$2).toList(),
          onChanged: (value) {
            if (value != null) setState(() => _stage = value);
          },
          key: const ValueKey('deal_stage'),
        ),
      ),
      _DealEditorField(
        icon: Icons.currency_rupee_rounded,
        label: 'Deal Value (₹)',
        child: _textInput(
          controller: _value,
          hint: 'Enter deal value',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (value) {
            if (value == null || value.trim().isEmpty) return null;
            final amount = double.tryParse(value.trim());
            return amount == null || !amount.isFinite || amount < 0
                ? 'Enter a valid value'
                : null;
          },
        ),
      ),
      _DealEditorField(
        icon: Icons.calendar_month_outlined,
        label: 'Expected Close Date',
        child: _textInput(
          controller: _expectedCloseText,
          hint: 'dd - mm - yyyy',
          readOnly: true,
          suffixIcon: IconButton(
            tooltip: 'Choose expected close date',
            padding: EdgeInsets.zero,
            onPressed: _pickExpectedClose,
            icon: const FtAppIcon(Icons.calendar_month_outlined, size: 18),
          ),
          onTap: _pickExpectedClose,
        ),
      ),
      _DealEditorField(
        icon: Icons.share_outlined,
        label: 'Source',
        child: _dropdownInput(
          value: _source,
          hint: 'Select source',
          options: const ['Referral', 'Website', 'Email', 'Cold call'],
          onChanged: (value) => setState(() => _source = value),
        ),
      ),
      _DealEditorField(
        icon: Icons.percent_rounded,
        label: 'Probability (%)',
        child: _textInput(
          controller: _probability,
          hint: '10',
          keyboardType: TextInputType.number,
          validator: (value) {
            final number = int.tryParse(value?.trim() ?? '');
            return number == null || number < 0 || number > 100
                ? 'Enter 0–100'
                : null;
          },
        ),
      ),
      _DealEditorField(
        icon: Icons.flag_outlined,
        label: 'Priority',
        child: _dropdownInput(
          value: _priority,
          hint: 'Select priority',
          options: const ['Low', 'Medium', 'High'],
          onChanged: (value) => setState(() => _priority = value),
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 620;
            final rows = <Widget>[];
            for (var index = 0; index < fields.length; index++) {
              if (wide && index.isEven && index + 1 < fields.length) {
                rows.add(
                  Row(
                    children: [
                      Expanded(child: fields[index]),
                      const SizedBox(width: 24),
                      Expanded(child: fields[index + 1]),
                    ],
                  ),
                );
                index++;
              } else {
                rows.add(fields[index]);
              }
              rows.add(const SizedBox(height: 10));
            }
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  _header(context),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: rows,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _productsSection(),
                        const SizedBox(height: 8),
                        _textSection(
                          icon: Icons.sell_outlined,
                          label: 'Tags (comma separated)',
                          child: _textInput(
                            controller: _tags,
                            hint: 'Enter tags (e.g. Enterprise, Renewal)',
                          ),
                        ),
                        const SizedBox(height: 8),
                        _textSection(
                          icon: Icons.notes_rounded,
                          label: 'Notes',
                          child: TextFormField(
                            controller: _notes,
                            minLines: 2,
                            maxLines: 3,
                            decoration: _inputDecoration('Enter notes...'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _footer(context),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final displayName = widget.onOpenProfile == null
        ? 'Rekha Patil'
        : FtSupabase.user?.email ?? 'Rekha Patil';
    final initial =
        displayName.trim().isEmpty ? 'R' : displayName.trim()[0].toUpperCase();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 3, 16, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).pop(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            icon: FtAppIcon(
              Icons.arrow_back_rounded,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add Deal',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'Add a new sales opportunity.',
                  style: TextStyle(
                    color: _crmScreenMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: widget.onOpenProfile,
            child: CircleAvatar(
              radius: 24,
              backgroundColor: Theme.of(context).colorScheme.surface,
              foregroundColor: _crmScreenBlue,
              child: Text(
                initial,
                style: const TextStyle(
                  color: _crmScreenBlue,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _textInput({
    TextEditingController? controller,
    required String hint,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    Widget? suffixIcon,
    bool readOnly = false,
    VoidCallback? onTap,
    ValueChanged<String>? onChanged,
    Key? key,
  }) =>
      SizedBox(
        height: 36,
        child: TextFormField(
          key: key,
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          readOnly: readOnly,
          onTap: onTap,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 13, color: Color(0xFF202A3D)),
          decoration: _inputDecoration(hint, suffixIcon: suffixIcon),
        ),
      );

  Widget _dropdownInput({
    required String? value,
    required String hint,
    required List<String> options,
    required ValueChanged<String?> onChanged,
    String? Function(String?)? validator,
    List<String>? displayValues,
    Key? key,
  }) =>
      SizedBox(
        height: 36,
        child: DropdownButtonFormField<String>(
          key: key,
          initialValue: value,
          isExpanded: true,
          icon: const FtAppIcon(Icons.keyboard_arrow_down_rounded, size: 18),
          validator: validator,
          onChanged: onChanged,
          hint: Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis),
          style: const TextStyle(fontSize: 13, color: Color(0xFF202A3D)),
          decoration: _inputDecoration(hint),
          items: [
            for (var index = 0; index < options.length; index++)
              DropdownMenuItem(
                value: options[index],
                child: Text(
                  displayValues == null ? options[index] : displayValues[index],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      );

  InputDecoration _inputDecoration(String hint, {Widget? suffixIcon}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF687287), fontSize: 13),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        suffixIcon: suffixIcon,
        suffixIconConstraints:
            const BoxConstraints(minWidth: 32, minHeight: 32),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDCE2EC)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDCE2EC)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _crmScreenBlue, width: 1.4),
        ),
        errorStyle: const TextStyle(fontSize: 10, height: 1),
      );

  Widget _productsSection() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: _sectionDecoration(),
        child: Row(
          children: [
            const _DealEditorIcon(icon: Icons.view_in_ar_outlined),
            const SizedBox(width: 8),
            Text(
              'Products',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final product in const ['ATS', 'CRM', 'HRM']) ...[
                      if (product != 'ATS') const SizedBox(width: 6),
                      _ProductChoice(
                        label: product,
                        selected: _selectedProducts.contains(product),
                        onTap: () {
                          setState(() {
                            if (!_selectedProducts.add(product)) {
                              _selectedProducts.remove(product);
                            }
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _textSection({
    required IconData icon,
    required String label,
    required Widget child,
  }) =>
      Container(
        padding: const EdgeInsets.all(8),
        decoration: _sectionDecoration(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DealEditorIcon(icon: icon),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  child,
                ],
              ),
            ),
          ],
        ),
      );

  BoxDecoration _sectionDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5EAF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080D2448),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      );

  Widget _footer(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _crmScreenBlue,
                    side: const BorderSide(color: _crmScreenBlue, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 44,
                child: FilledButton.icon(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _crmScreenBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const FtAppIcon(Icons.check_circle_rounded, size: 18),
                  label: const Text(
                    'Create Deal',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  Future<void> _pickExpectedClose() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _expectedClose ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 20),
    );
    if (selected != null) {
      setState(() {
        _expectedClose = selected;
        _expectedCloseText.text = _dateLabel;
      });
    }
  }

  String get _dateLabel {
    final date = _expectedClose!;
    return '${date.day.toString().padLeft(2, '0')} - '
        '${date.month.toString().padLeft(2, '0')} - ${date.year}';
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final company = _company;
    if (company == null) return;
    final amount = double.tryParse(_value.text.trim()) ?? 0;
    Navigator.of(context).pop(
      _DealPreview(
        name: _name.text.trim(),
        company: company,
        stage: _stage,
        value: amount,
        owner: _owner,
        expectedClose: _expectedClose == null ? 'Not set' : _dateLabel,
        nextStep: _description.text.trim().isEmpty
            ? 'Add a next step'
            : _description.text.trim(),
        description: _description.text.trim(),
        contact: _contact.text.trim(),
        team: _team?.trim() ?? '',
        source: _source ?? '',
        priority: _priority ?? '',
        probability: int.parse(_probability.text.trim()),
        products: List.unmodifiable(_selectedProducts),
        tags: _tags.text.trim(),
        notes: _notes.text.trim(),
        preview: true,
      ),
    );
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;
}

class _DealEditorField extends StatelessWidget {
  const _DealEditorField({
    required this.icon,
    required this.label,
    required this.child,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DealEditorIcon(icon: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 1, bottom: 3),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
        ],
      );
}

class _DealEditorIcon extends StatelessWidget {
  const _DealEditorIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: _crmScreenBlueSoft,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: FtAppIcon(icon, color: _crmScreenBlue, size: 16),
      );
}

class _ProductChoice extends StatelessWidget {
  const _ProductChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? _crmScreenBlueSoft : Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            constraints: const BoxConstraints(minWidth: 48),
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: selected ? _crmScreenBlue : _crmScreenBorder,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? _crmScreenBlue : _crmScreenInk,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
}

class _DealPreview {
  const _DealPreview({
    required this.name,
    required this.company,
    required this.stage,
    required this.value,
    required this.owner,
    required this.expectedClose,
    required this.nextStep,
    this.description = '',
    this.contact = '',
    this.team = '',
    this.source = '',
    this.priority = '',
    this.probability = 10,
    this.products = const [],
    this.tags = '',
    this.notes = '',
    this.location = 'Pune, Maharashtra',
    this.preview = true,
  });

  final String name;
  final String company;
  final String stage;
  final double value;
  final String owner;
  final String expectedClose;
  final String nextStep;
  final String description;
  final String contact;
  final String team;
  final String source;
  final String priority;
  final int probability;
  final List<String> products;
  final String tags;
  final String notes;
  final String location;
  final bool preview;
}

class DealReportRecord {
  const DealReportRecord({
    required this.name,
    required this.company,
    required this.stage,
    required this.value,
    required this.expectedClose,
    required this.location,
  });

  final String name;
  final String company;
  final String stage;
  final double value;
  final String expectedClose;
  final String location;
}

List<DealReportRecord> getDealReportRecords() => _dealReportStore
    .map(
      (deal) => DealReportRecord(
        name: deal.name,
        company: deal.company,
        stage: deal.stage,
        value: deal.value,
        expectedClose: deal.expectedClose,
        location: deal.location,
      ),
    )
    .toList();

const _dealPreviews = [
  _DealPreview(
    name: 'Premium Software Package',
    company: 'TechVista Solutions',
    stage: 'won',
    value: 250000,
    owner: 'Rekha Patil',
    expectedClose: '28 Nov 2026',
    nextStep: 'Deal closed',
    location: 'Bengaluru, Karnataka',
  ),
  _DealPreview(
    name: 'Enterprise Solution',
    company: 'GrowthCorp Ltd',
    stage: 'proposal',
    value: 160000,
    owner: 'Rekha Patil',
    expectedClose: '10 Dec 2026',
    nextStep: 'Next follow-up',
    location: 'Mumbai, Maharashtra',
  ),
  _DealPreview(
    name: 'Cloud Services',
    company: 'Nova Enterprises',
    stage: 'lost',
    value: 95000,
    owner: 'Rekha Patil',
    expectedClose: '28 Nov 2026',
    nextStep: 'Reason: Budget constraints',
  ),
];

final List<_DealPreview> _dealReportStore = List.of(_dealPreviews);

/// Consistent colour / iconography for every pipeline stage.
({Color color, Color soft, IconData icon, String label}) _stageVisual(
  String stage,
) =>
    switch (stage) {
      'prospecting' => (
          color: FtTheme.info,
          soft: FtTheme.infoSoft,
          icon: Icons.auto_awesome_rounded,
          label: 'New',
        ),
      'proposal' => (
          color: FtTheme.violet,
          soft: FtTheme.violetSoft,
          icon: Icons.description_rounded,
          label: 'Proposal',
        ),
      'negotiation' => (
          color: FtTheme.warning,
          soft: FtTheme.warningSoft,
          icon: Icons.handshake_rounded,
          label: 'Negotiation',
        ),
      'won' => (
          color: FtTheme.success,
          soft: FtTheme.successSoft,
          icon: Icons.emoji_events_rounded,
          label: 'Closed / Won',
        ),
      'lost' => (
          color: FtTheme.danger,
          soft: FtTheme.dangerSoft,
          icon: Icons.cancel_rounded,
          label: 'Lost',
        ),
      _ => (
          color: FtTheme.emerald,
          soft: FtTheme.emeraldSoft,
          icon: Icons.circle_rounded,
          label: stage,
        ),
    };

FtBadgeTone _stageTone(String stage) => switch (stage) {
      'prospecting' => FtBadgeTone.info,
      'proposal' => FtBadgeTone.violet,
      'negotiation' => FtBadgeTone.warning,
      'won' => FtBadgeTone.success,
      'lost' => FtBadgeTone.danger,
      _ => FtBadgeTone.brand,
    };

String _dealStageLabel(String stage) => switch (stage) {
      'prospecting' => 'Prospecting',
      'proposal' => 'Proposal',
      'negotiation' => 'Negotiation',
      'won' => 'Won',
      'lost' => 'Lost',
      _ => stage,
    };

class PayslipsPage extends StatefulWidget {
  const PayslipsPage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<PayslipsPage> createState() => _PayslipsPageState();
}

class _PayslipsPageState extends State<PayslipsPage> {
  String _selectedYear = 'All';
  String? _downloadingId;
  String? _error;

  Future<void> _downloadPreview(_PayslipPreview payslip) async {
    setState(() {
      _downloadingId = payslip.id;
      _error = null;
    });
    try {
      final path = await FileSaver.instance.saveAs(
        name: 'fieldtrack-payslip-preview-${payslip.month}-${payslip.year}',
        bytes: Uint8List.fromList(
          utf8.encode(
            'FieldTrack preview payslip,${payslip.month} ${payslip.year}\n'
            'NOTICE,Preview only - not an actual payroll record\n'
            'Basic salary,${payslip.basicSalary}\n'
            'Housing allowance,${payslip.housingAllowance}\n'
            'Other allowances,${payslip.otherAllowances}\n'
            'Total earnings,${payslip.totalEarnings}\n'
            'Deductions,${payslip.deductions}\n'
            'Net salary,${payslip.netSalary}\n',
          ),
        ),
        fileExtension: 'csv',
        mimeType: MimeType.csv,
        dialogTitle: 'Save preview payslip · ${payslip.month} ${payslip.year}',
      );
      if (!mounted) return;
      if (path == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payslip download cancelled.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${payslip.month} ${payslip.year} preview downloaded as CSV.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Download failed: $error');
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visiblePayslips = _previewPayslips
        .where(
          (payslip) =>
              _selectedYear == 'All' ||
              payslip.year.toString() == _selectedYear,
        )
        .toList();
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Colors.black,
        iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        titleSpacing: 0,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FtAppIcon(
              Icons.location_on_rounded,
              color: Color(0xFF1768F2),
              size: 28,
            ),
            SizedBox(width: 7),
            Text(
              'Payslips',
              style: TextStyle(
                color: Color(0xFF1768F2),
                fontSize: 18,
                fontWeight: FontWeight.w800,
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
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
              avatarBackgroundColor: const Color(0xFFE5F0FF),
              avatarForegroundColor: const Color(0xFF1768F2),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 26),
        children: [
          const _HrmHeroCard(
            icon: Icons.receipt_long_rounded,
            title: 'Payslips',
            subtitle: 'Your salary details at your fingertips',
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE6EEFF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBFD3F8)),
            ),
            child: const Row(
              children: [
                FtAppIcon(Icons.info_outline_rounded, color: Color(0xFF1768F2)),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Payroll data is not connected to this account. Preview payslips are examples.',
                    style: TextStyle(
                      color: Color(0xFF243B69),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final year in const ['All', '2025', '2024', '2023'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(year),
                      selected: _selectedYear == year,
                      showCheckmark: false,
                      selectedColor: const Color(0xFF1768F2),
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      labelStyle: TextStyle(
                        color: _selectedYear == year
                            ? Colors.white
                            : const Color(0xFF10214A),
                        fontWeight: FontWeight.w800,
                      ),
                      side: BorderSide(
                        color: _selectedYear == year
                            ? const Color(0xFF1768F2)
                            : const Color(0xFFDCE6FB),
                      ),
                      onSelected: (_) => setState(() => _selectedYear = year),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(color: Color(0xFFB91C1C)),
            ),
          ],
          if (visiblePayslips.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: FtCard(
                child: Text(
                  'No preview payslips are available for this year.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF60708E)),
                ),
              ),
            )
          else
            for (var index = 0; index < visiblePayslips.length; index++) ...[
              _PayslipCard(
                payslip: visiblePayslips[index],
                isLatest: index == 0 && _selectedYear == 'All',
                downloading: _downloadingId == visiblePayslips[index].id,
                onDownload: () => _downloadPreview(visiblePayslips[index]),
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFDCE6FB)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x100B4DB3),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                const FtAppIcon(
                  Icons.support_agent_rounded,
                  color: Color(0xFF1768F2),
                  size: 28,
                ),
                SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Need Help?',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Contact HR for assistance',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF53627A),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 100,
                  child: OutlinedButton.icon(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Please contact your HR administrator for assistance.',
                        ),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1768F2),
                      visualDensity: VisualDensity.compact,
                      side: const BorderSide(color: Color(0xFF8DB3F4)),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                    ),
                    icon:
                        const FtAppIcon(Icons.chevron_right_rounded, size: 17),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Contact HR'),
                    ),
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

class _PayslipCard extends StatelessWidget {
  const _PayslipCard({
    required this.payslip,
    required this.isLatest,
    required this.downloading,
    required this.onDownload,
  });

  final _PayslipPreview payslip;
  final bool isLatest;
  final bool downloading;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCE6FB)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x100B4DB3),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isLatest)
                          Container(
                            margin: const EdgeInsets.only(bottom: 5),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD9F6DF),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FtAppIcon(
                                  Icons.bolt_rounded,
                                  color: Color(0xFF15803D),
                                  size: 14,
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'Latest',
                                  style: TextStyle(
                                    color: Color(0xFF15803D),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Text(
                          '${payslip.month} ${payslip.year}',
                          style: const TextStyle(
                            color: Color(0xFF10214A),
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Row(
                          children: [
                            FtAppIcon(
                              Icons.calendar_month_rounded,
                              color: Color(0xFF60708E),
                              size: 15,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Salary month',
                              style: TextStyle(
                                color: Color(0xFF60708E),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _payslipCurrency(payslip.netSalary),
                      style: const TextStyle(
                        color: Color(0xFF174FAE),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(
                children: [
                  const FtAppIcon(
                    Icons.calendar_month_rounded,
                    color: Color(0xFF1768F2),
                    size: 17,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Issued: ${payslip.issuedOn}',
                      style: const TextStyle(
                        color: Color(0xFF60708E),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: downloading ? null : onDownload,
                  icon: downloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const FtAppIcon(Icons.download_rounded, size: 17),
                  label: Text(downloading ? 'Preparing…' : 'Download'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1768F2),
                    side: const BorderSide(color: Color(0xFF1768F2)),
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size.fromHeight(42),
                  ),
                ),
              ),
            ),
            Theme(
              data: Theme.of(context).copyWith(
                dividerColor: const Color(0xFFE3EAF8),
                colorScheme: Theme.of(context).colorScheme.copyWith(
                      primary: const Color(0xFF1768F2),
                    ),
              ),
              child: Material(
                color: Colors.transparent,
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  title: const Text(
                    'Salary breakdown',
                    style: TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  children: [
                    _PayslipLine(
                      label: 'Basic salary',
                      value: _payslipCurrency(payslip.basicSalary),
                    ),
                    _PayslipLine(
                      label: 'Housing allowance',
                      value: _payslipCurrency(payslip.housingAllowance),
                    ),
                    _PayslipLine(
                      label: 'Other allowances',
                      value: _payslipCurrency(payslip.otherAllowances),
                    ),
                    const Divider(height: 18),
                    _PayslipLine(
                      label: 'Total earnings',
                      value: _payslipCurrency(payslip.totalEarnings),
                      strong: true,
                    ),
                    _PayslipLine(
                      label: 'Deductions',
                      value: _payslipCurrency(payslip.deductions),
                    ),
                    const Divider(height: 18),
                    _PayslipLine(
                      label: 'Net salary',
                      value: _payslipCurrency(payslip.netSalary),
                      strong: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class _PayslipLine extends StatelessWidget {
  const _PayslipLine({
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: strong ? FtTheme.slate900 : FtTheme.slate700,
                  fontWeight: strong ? FontWeight.w800 : FontWeight.normal,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color:
                    strong ? const Color(0xFF1768F2) : const Color(0xFF10214A),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class _HrmBrandTitle extends StatelessWidget {
  const _HrmBrandTitle();

  @override
  Widget build(BuildContext context) => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FtAppIcon(
            Icons.location_on_rounded,
            size: 28,
            color: Color(0xFF1768F2),
          ),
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

class _HrmHeroCard extends StatelessWidget {
  const _HrmHeroCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFDCE6FB)),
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
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F0FF),
                borderRadius: BorderRadius.circular(15),
              ),
              child: FtAppIcon(icon, color: const Color(0xFF1768F2), size: 28),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF60708E),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _PayslipPreview {
  const _PayslipPreview({
    required this.id,
    required this.month,
    required this.year,
    required this.issuedOn,
    required this.basicSalary,
    required this.housingAllowance,
    required this.otherAllowances,
    required this.deductions,
  });

  final String id;
  final String month;
  final int year;
  final String issuedOn;
  final int basicSalary;
  final int housingAllowance;
  final int otherAllowances;
  final int deductions;

  int get totalEarnings => basicSalary + housingAllowance + otherAllowances;
  int get netSalary => totalEarnings - deductions;
}

const _previewPayslips = [
  _PayslipPreview(
    id: 'nov-2025',
    month: 'Nov',
    year: 2025,
    issuedOn: '28 Nov 2025',
    basicSalary: 57000,
    housingAllowance: 15000,
    otherAllowances: 12000,
    deductions: 5500,
  ),
  _PayslipPreview(
    id: 'oct-2025',
    month: 'Oct',
    year: 2025,
    issuedOn: '31 Oct 2025',
    basicSalary: 57000,
    housingAllowance: 15000,
    otherAllowances: 12000,
    deductions: 5500,
  ),
  _PayslipPreview(
    id: 'sep-2025',
    month: 'Sep',
    year: 2025,
    issuedOn: '30 Sep 2025',
    basicSalary: 55000,
    housingAllowance: 15000,
    otherAllowances: 12000,
    deductions: 5800,
  ),
];

String _payslipCurrency(int value) => '₹${value.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    )}';
