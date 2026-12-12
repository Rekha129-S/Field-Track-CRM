import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_face/ft_face.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

import '../config/app_config.dart';
import '../attendance/work_photo_check_out_page.dart';
import '../face/face_checkin_page.dart';
import '../face/face_service_http_client.dart';
import '../home/app_shell.dart';
import '../employee/invite_employee_page.dart';
import '../employee/manage_worksites_page.dart';
import '../location/live_location_page.dart';
import '../location/manager_live_map_page.dart';
import '../location/live_location_tracker.dart';
import '../localization/employee_strings.dart';
import '../modules/clients_page.dart';
import '../modules/crm_hrm_pages.dart';
import '../modules/leads_page.dart';
import '../modules/lists_pages.dart';
import '../modules/quotation_page.dart';
import '../modules/reports_pages.dart';
import '../profile/profile_page.dart';

const Color _homeBlue = Color(0xFF168DF4);

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.onSignedOut,
    required this.onThemePreferenceChanged,
    required this.onLanguagePreferenceChanged,
  });

  final VoidCallback onSignedOut;
  final ValueChanged<String> onThemePreferenceChanged;
  final ValueChanged<String> onLanguagePreferenceChanged;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  EmployeeProfile? _profile;
  DailyAttendance? _today;
  FaceStatus? _face;
  List<LeaveItem> _leaveItems = [];
  List<LeadItem> _leadSummary = [];
  List<VisitItem> _todayVisits = [];
  List<QuotationItem> _quotationSummary = [];
  String? _error;
  String? _leaveError;
  String? _summaryError;
  bool _loading = true;
  bool _leaveLoading = true;
  bool _summaryLoading = true;
  Timer? _clockTimer;
  final LiveLocationTracker _liveTracker = LiveLocationTracker();

  late final FaceApiClient _faceApi = FaceApiClient(
    baseUrl: AppConfig.faceVerifyUrl,
    getAccessToken: () async => FtSupabase.accessToken,
    refreshAccessToken: () async =>
        (await FtSupabase.client.auth.refreshSession()).session?.accessToken,
    httpClient: createFaceServiceHttpClient(),
  );

  @override
  void initState() {
    super.initState();
    _liveTracker.addListener(() {
      if (mounted) setState(() {});
    });
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    _refresh();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _liveTracker.dispose();
    super.dispose();
  }

  void _syncLiveTracking() {
    _liveTracker.syncShiftAndSharing(
      onShift: _today?.isCheckedIn == true,
      locationSharing: _profile?.locationSharing ?? true,
    );
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _leaveLoading = true;
      _error = null;
      _leaveError = null;
    });
    final profile = await ProfileRepository().fetchMine();
    final today = await AttendanceRepository().fetchToday();
    final leave = await LeaveRepository().listMine();
    final faceProblem = AppConfig.faceServiceProblem;
    final face = faceProblem == null
        ? await _faceApi.status()
        : FtErr<FaceStatus>(faceProblem);

    if (!mounted) return;
    setState(() {
      _loading = false;
      profile.when(
        ok: (p) => _profile = p,
        err: (m) => _error = m,
      );
      today.when(
        ok: (a) => _today = a,
        err: (m) => _error = (_error == null) ? m : '$_error\n$m',
      );
      leave.when(
        ok: (items) {
          _leaveItems = items;
          _leaveLoading = false;
        },
        err: (m) {
          _leaveItems = [];
          _leaveLoading = false;
          _leaveError = m;
          _error = (_error == null)
              ? 'Could not load leave requests: $m'
              : '$_error\nCould not load leave requests: $m';
        },
      );
      face.when(
        ok: (f) => _face = f,
        err: (m) {
          // Face service may be down during local scaffold — show soft warning.
          _face = null;
          _error = (_error == null)
              ? 'Face service unavailable: $m'
              : '$_error\nFace service unavailable: $m';
        },
      );
    });
    _syncLiveTracking();
    unawaited(_loadHomeSummary());
  }

  Future<void> _loadHomeSummary() async {
    if (mounted) {
      setState(() {
        _summaryLoading = true;
        _summaryError = null;
      });
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final leadsFuture = LeadsRepository().list();
    final visitsFuture = VisitsRepository().listMine(
      fromDate: today,
      toDate: today,
      limit: 100,
    );
    final quotationsFuture = QuotationsRepository().listMine(limit: 100);
    final leads = await leadsFuture;
    final visits = await visitsFuture;
    final quotations = await quotationsFuture;
    if (!mounted) return;

    final errors = <String>[];
    setState(() {
      leads.when(
        ok: (items) => _leadSummary = items,
        err: errors.add,
      );
      visits.when(
        ok: (items) => _todayVisits = items,
        err: errors.add,
      );
      quotations.when(
        ok: (items) => _quotationSummary = items,
        err: errors.add,
      );
      _summaryLoading = false;
      _summaryError = errors.isEmpty ? null : errors.join('\n');
    });
  }

  String get _attendanceLabel {
    final attendance = _today;
    if (attendance == null) return _loading ? '—' : 'Not started';
    if (attendance.isCheckedOut) return 'Complete';
    if (attendance.isCheckedIn) return 'In progress';
    final status = attendance.status.trim();
    if (status.isEmpty) return 'Unknown';
    return status[0].toUpperCase() + status.substring(1);
  }

  String get _hoursToday {
    final checkIn = _parseAttendanceTime(_today?.checkIn);
    if (checkIn == null) return '—';
    final end = _parseAttendanceTime(_today?.checkOut) ?? DateTime.now();
    final duration = end.difference(checkIn);
    final safeDuration = duration.isNegative ? Duration.zero : duration;
    final hours = safeDuration.inHours.toString().padLeft(2, '0');
    final minutes = (safeDuration.inMinutes % 60).toString().padLeft(2, '0');
    return '${hours}h ${minutes}m';
  }

  String get _checkInLabel => _formatClock(_today?.checkIn);

  int? get _pendingLeaveCount {
    if (_leaveLoading || _leaveError != null) return null;
    return _leaveItems
        .where((item) => item.status.toLowerCase() == 'pending')
        .length;
  }

  DateTime? _parseAttendanceTime(String? value) {
    if (value == null) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  String _formatClock(String? value) {
    final time = _parseAttendanceTime(value);
    if (time == null) return '—';
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${time.hour < 12 ? 'AM' : 'PM'}';
  }

  Future<void> _openLeave() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LeavePage(
          onOpenProfile: () => unawaited(_openProfile()),
        ),
      ),
    );
    await _refresh();
  }

  Future<void> _openModulePage(Widget page) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => page),
    );
    if (mounted) await _refresh();
  }

  Future<void> _openLiveLocation({bool checkedInNow = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LiveLocationPage(
          tracker: _liveTracker,
          onShift: checkedInNow || _today?.isCheckedIn == true,
          profile: _profile,
        ),
      ),
    );
    await _refresh();
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfilePage(
          profile: _profile,
          face: _face,
          onThemePreferenceChanged: widget.onThemePreferenceChanged,
          onLanguagePreferenceChanged: widget.onLanguagePreferenceChanged,
          onOpenLiveTracking: () => unawaited(_openLiveLocation()),
          onOpenNotifications: () => unawaited(
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const NotificationsPage(),
              ),
            ),
          ),
          onSignOut: () {
            Navigator.of(context).pop();
            _signOut();
          },
        ),
      ),
    );
    await _refresh();
  }

  bool _faceServiceReady() {
    final problem = AppConfig.faceServiceProblem;
    if (problem == null) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Face service is not configured: $problem')),
    );
    return false;
  }

  Future<void> _signOut() async {
    _liveTracker.syncShiftAndSharing(onShift: false, locationSharing: false);
    await FtSupabase.signOut();
    widget.onSignedOut();
  }

  Future<void> _openCheckOut() async {
    final attendance = _today;
    if (attendance == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WorkPhotoCheckOutPage(
          attendanceId: attendance.id,
          displayName: _profile?.fullName ?? _profile?.email ?? 'Employee',
        ),
      ),
    );
    await _refresh();
  }

  Future<void> _openCheckInPage({
    required String name,
    required String employeeCode,
    required bool requireBlink,
  }) async {
    if (!_faceServiceReady()) return;
    final checkedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FaceCheckInPage(
          faceApi: _faceApi,
          displayName: name,
          employeeCode: employeeCode,
          requireBlink: requireBlink,
        ),
      ),
    );
    if (!mounted) return;
    await _refresh();
    if (checkedIn != true || !mounted) return;
    await _openLiveLocation(checkedInNow: true);
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final name = _profile?.fullName ?? _profile?.email ?? 'Employee';
    final code = _profile?.employeeCode ?? '';
    final enrolled = _face?.enrolled == true;
    final faceStatusAvailable = _face != null;
    final role = FtSupabase.user?.appMetadata['fieldtrack_role'];
    final canViewLiveEmployees = role == 'manager' || role == 'admin';
    final roleLabel = role == 'manager'
        ? 'Field Manager'
        : role == 'admin'
            ? 'Administrator'
            : 'Field Executive';
    final requireCheckInBlink =
        AppConfig.shouldRequireCheckInBlink(_face?.requireBlinkDefault);
    void openProfile() => unawaited(_openProfile());
    void openClients() => unawaited(
          _openModulePage(ClientsPage(onOpenProfile: openProfile)),
        );
    void openQuotations() => unawaited(
          _openModulePage(QuotationCreatorPage(onOpenProfile: openProfile)),
        );
    late final ValueChanged<int> navigateFromDeals;
    late final ValueChanged<int> navigateFromLeads;
    late final ValueChanged<int> navigateFromMore;
    void openDeals() => unawaited(
          _openModulePage(
            DealsPage(
              onOpenProfile: openProfile,
              onNavigate: navigateFromDeals,
            ),
          ),
        );
    void openCrm() => unawaited(
          _openModulePage(
            CrmHubPage(
              onOpenProfile: openProfile,
              attendanceId: _today?.id,
              onNavigate: navigateFromLeads,
            ),
          ),
        );
    late final ValueChanged<int> navigateFromVisits;
    late final ValueChanged<int> navigateFromVisitsPage;
    void openVisits() => unawaited(
          _openModulePage(
            VisitsPage(
              attendanceId: _today?.id,
              onOpenProfile: openProfile,
              onNavigate: navigateFromVisits,
              onModuleNavigate: navigateFromVisitsPage,
            ),
          ),
        );

    void openHrm() => unawaited(
          _openModulePage(
            HrmPage(
              onOpenProfile: openProfile,
              onOpenEmployees: canViewLiveEmployees
                  ? () => unawaited(
                        _openModulePage(const ManagerLiveMapPage()),
                      )
                  : null,
            ),
          ),
        );
    void openTasks() => unawaited(_openModulePage(const TasksPage()));
    final checkedIn = _today?.isCheckedIn == true;
    final checkedOut = _today?.isCheckedOut == true;
    final planTitle = checkedOut
        ? 'Your shift is complete'
        : checkedIn
            ? 'Your workday is in progress'
            : 'Start your workday';
    final planDetail = checkedOut
        ? 'Today’s attendance has been checked out.'
        : checkedIn
            ? 'Your attendance is active. Visits and tasks are available when needed.'
            : 'Complete face verification and check in to start today’s attendance.';
    final faceActionStrip = FaceActionStrip(
      enrolled: enrolled,
      statusAvailable: faceStatusAvailable,
      checkedIn: _today?.isCheckedIn == true,
      statusLabel: _today == null
          ? 'Not started'
          : _today!.isCheckedOut
              ? 'Checked out'
              : _today!.isPresent
                  ? 'Present'
                  : _today!.status,
      statusOk: _today?.isPresent == true,
      subtitle: !faceStatusAvailable
          ? 'Face-service status is unavailable. Your saved registration is '
              'unchanged; retry when the service is reachable.'
          : enrolled
              ? name
              : 'Ask your administrator to register your face before check-in.',
      onRetry: faceStatusAvailable ? null : () => unawaited(_refresh()),
      onCheckIn: !faceStatusAvailable || !enrolled || _today?.checkIn != null
          ? null
          : () => _openCheckInPage(
                name: name,
                employeeCode: code,
                requireBlink: requireCheckInBlink,
              ),
      onCheckOut: _today?.isCheckedIn == true ? _openCheckOut : null,
      compact: isMobile,
    );
    final moreModules = <ModuleChip>[
      ModuleChip(
        id: 'clients',
        label: 'Clients',
        detail: 'Customer profiles and locations',
        icon: Icons.groups_2_rounded,
        onTap: openClients,
      ),
      ModuleChip(
        id: 'quotations',
        label: 'Quotations',
        detail: 'Create and review quotations',
        icon: Icons.request_quote_rounded,
        onTap: openQuotations,
      ),
      ModuleChip(
        id: 'deals',
        label: 'Deals',
        detail: 'Sales pipeline and next steps',
        icon: Icons.handshake_rounded,
        onTap: openDeals,
      ),
      ModuleChip(
        id: 'hrm',
        label: 'HRM',
        detail: 'Attendance, leave and payslips',
        icon: Icons.badge_outlined,
        onTap: openHrm,
      ),
      ModuleChip(
        id: 'expenses',
        label: 'Expenses',
        detail: 'Claims and approval status',
        icon: Icons.receipt_long_rounded,
        onTap: () => unawaited(
          _openModulePage(
            ExpensesPage(
              attendanceId: _today?.id,
              expenseDate: _today?.workDate,
              onOpenProfile: openProfile,
            ),
          ),
        ),
      ),
      ModuleChip(
        id: 'reports',
        label: 'Reports',
        detail: 'Your work summaries',
        icon: Icons.bar_chart_rounded,
        onTap: () => unawaited(
          _openModulePage(ReportsPage(onOpenProfile: openProfile)),
        ),
      ),
      if (!isMobile)
        ModuleChip(
          id: 'visits',
          label: 'Visits',
          detail: 'Customer visit history and check-out',
          icon: Icons.route_rounded,
          onTap: openVisits,
        ),
      if (isMobile)
        ModuleChip(
          id: 'live_gps',
          label: 'Live GPS',
          detail: 'Location sharing during your shift',
          icon: Icons.location_on_rounded,
          onTap: () => unawaited(_openLiveLocation()),
        ),
      ModuleChip(
        id: 'alerts',
        label: 'Alerts',
        detail: 'Notifications and activity alerts',
        icon: Icons.notifications_active_rounded,
        onTap: () => unawaited(_openModulePage(const NotificationsPage())),
      ),
      ModuleChip(
        id: 'tasks',
        label: 'Tasks',
        detail: 'Assigned work and due dates',
        icon: Icons.task_alt_rounded,
        onTap: () => unawaited(_openModulePage(const TasksPage())),
      ),
      if (canViewLiveEmployees) ...[
        ModuleChip(
          id: 'add_employee',
          label: 'Add employee',
          detail: 'Invite a team member',
          icon: Icons.person_add_alt_1_rounded,
          onTap: () => unawaited(
            _openModulePage(InviteEmployeePage(faceApi: _faceApi)),
          ),
        ),
        ModuleChip(
          id: 'live_employees',
          label: 'Live employees',
          detail: 'Team locations and working status',
          icon: Icons.groups_rounded,
          onTap: () => unawaited(_openModulePage(const ManagerLiveMapPage())),
        ),
        ModuleChip(
          id: 'manage_worksites',
          label: 'Worksites',
          detail: 'Manage attendance geofences',
          icon: Icons.fence_rounded,
          onTap: () => unawaited(_openModulePage(const ManageWorkSitesPage())),
        ),
      ],
    ];
    Future<void> showMoreModules() async {
      final selectedModule = await showModalBottomSheet<ModuleChip>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => MoreModulesBottomSheet(
          modules: moreModules,
          onOpenProfile: openProfile,
        ),
      );
      if (!mounted || selectedModule == null) return;
      selectedModule.onTap();
    }

    void openMore() => unawaited(showMoreModules());
    void openLeads() => unawaited(
          _openModulePage(
            LeadsPage(
              onOpenProfile: openProfile,
              onNavigate: navigateFromLeads,
            ),
          ),
        );

    void navigateToMainModule(int index) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      switch (index) {
        case 0:
          break;
        case 1:
          openLeads();
          break;
        case 2:
          openVisits();
          break;
        case 3:
          openDeals();
          break;
        case 4:
          openMore();
          break;
      }
    }

    navigateFromLeads = navigateToMainModule;
    navigateFromVisits = navigateToMainModule;
    navigateFromVisitsPage = navigateToMainModule;
    navigateFromDeals = navigateToMainModule;
    navigateFromMore = navigateToMainModule;

    final firstName = name.trim().split(RegExp(r'\s+')).first;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: isMobile ? 64 : 68,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        automaticallyImplyLeading: false,
        leading: isMobile
            ? null
            : Padding(
                padding: EdgeInsets.only(left: 14),
                child: Center(
                  child: FtIconSurface(
                    icon: Icons.location_on_rounded,
                    size: 40,
                    iconSize: 24,
                    radius: 12,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
        title: isMobile ? const _HomeBrandLockup() : const FtBrandTitle(),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const NotificationsPage(),
              ),
            ),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  color: Theme.of(context).colorScheme.onSurface,
                  size: 25,
                ),
                Positioned(
                  right: -2,
                  top: -1,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEF4444),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Profile menu',
            onSelected: (selection) {
              if (selection == 'profile') {
                unawaited(_openProfile());
              } else if (selection == 'sign_out') {
                unawaited(_signOut());
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  leading: FtAppIcon(Icons.person_outline),
                  title: Text('Profile'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'sign_out',
                child: ListTile(
                  leading: FtAppIcon(Icons.logout),
                  title: Text('Sign out'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: CircleAvatar(
                radius: isMobile ? 18 : 21,
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? Theme.of(context).colorScheme.surfaceContainerHighest
                    : const Color(0xFFE5F0FF),
                child: Text(
                  name.isEmpty ? 'E' : name.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: isMobile
              ? const EdgeInsets.fromLTRB(12, 4, 12, 8)
              : EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(isMobile ? 25 : 0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(isMobile ? 25 : 0),
                border: isMobile
                    ? Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      )
                    : Border(
                        top: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                boxShadow: isMobile
                    ? const [
                        BoxShadow(
                          color: Color(0x1A2B5B9A),
                          blurRadius: 18,
                          offset: Offset(0, 5),
                        ),
                      ]
                    : const [],
              ),
              child: NavigationBarTheme(
                data: NavigationBarThemeData(
                  indicatorColor:
                      Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF263B5B)
                          : const Color(0xFFDCEBFF),
                  labelTextStyle: WidgetStateProperty.resolveWith((states) {
                    final selected = states.contains(WidgetState.selected);
                    return TextStyle(
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    );
                  }),
                  iconTheme: WidgetStateProperty.resolveWith((states) {
                    final selected = states.contains(WidgetState.selected);
                    return IconThemeData(
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 23,
                    );
                  }),
                ),
                child: NavigationBar(
                  height: isMobile ? 72 : 68,
                  selectedIndex: 0,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  onDestinationSelected: (i) async {
                    final navigator = Navigator.of(context);
                    Widget? page;
                    switch (i) {
                      case 1:
                        if (isMobile) {
                          openLeads();
                          return;
                        } else {
                          page = LeadsPage(
                            onOpenProfile: openProfile,
                            onNavigate: navigateFromLeads,
                          );
                        }
                        break;
                      case 2:
                        if (isMobile) {
                          openVisits();
                          return;
                        }
                        await _openLiveLocation();
                        return;
                      case 3:
                        if (isMobile) {
                          openDeals();
                          return;
                        }
                        page = MoreModulesPage(
                          modules: moreModules,
                          onOpenProfile: openProfile,
                          onNavigate: navigateFromMore,
                        );
                        break;
                      case 4:
                        if (isMobile) {
                          openMore();
                          return;
                        }
                        page = MoreModulesPage(
                          modules: moreModules,
                          onOpenProfile: openProfile,
                          onNavigate: navigateFromMore,
                        );
                        break;
                    }
                    if (page == null) return;
                    final route = page;
                    await navigator
                        .push(MaterialPageRoute(builder: (_) => route));
                    if (mounted) await _refresh();
                  },
                  destinations: isMobile
                      ? const [
                          NavigationDestination(
                              icon: Icon(Icons.home_outlined),
                              selectedIcon: Icon(Icons.home_rounded),
                              label: 'Home'),
                          NavigationDestination(
                              icon: Icon(Icons.people_outline_rounded),
                              selectedIcon: Icon(Icons.people_rounded),
                              label: 'Leads'),
                          NavigationDestination(
                              icon: Icon(Icons.place_outlined),
                              selectedIcon: Icon(Icons.place_rounded),
                              label: 'Visits'),
                          NavigationDestination(
                              icon: Icon(Icons.handshake_outlined),
                              selectedIcon: Icon(Icons.handshake_rounded),
                              label: 'Deals'),
                          NavigationDestination(
                              icon: Icon(Icons.grid_view_outlined),
                              selectedIcon: Icon(Icons.grid_view_rounded),
                              label: 'More'),
                        ]
                      : const [
                          NavigationDestination(
                              icon: Icon(Icons.home_outlined),
                              selectedIcon: Icon(Icons.home_rounded),
                              label: 'Home'),
                          NavigationDestination(
                              icon: Icon(Icons.business_center_outlined),
                              selectedIcon: Icon(Icons.business_center_rounded),
                              label: 'Leads'),
                          NavigationDestination(
                              icon: Icon(Icons.location_on_outlined),
                              selectedIcon: Icon(Icons.location_on_rounded),
                              label: 'Live Map'),
                          NavigationDestination(
                              icon: Icon(Icons.more_horiz),
                              selectedIcon: Icon(Icons.more_horiz_rounded),
                              label: 'More'),
                        ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: isMobile
              ? const EdgeInsets.fromLTRB(8, 8, 8, 20)
              : const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (isMobile) ...[
              _MobileDashboardGreeting(
                firstName: firstName,
                roleLabel: roleLabel,
                greeting: _greeting(),
              ),
              const SizedBox(height: 12),
              _HomeCardShadow(
                child: _MobileWelcomeCard(
                  checkedIn: checkedIn,
                  checkInLabel: _checkInLabel,
                  trackingLive: _liveTracker.isLive,
                  attendanceActions: faceActionStrip,
                ),
              ),
              const SizedBox(height: 10),
              _HomeQuickActions(
                onAddLead: openLeads,
                onStartVisit: openVisits,
                onNewQuote: openQuotations,
                onCreateDeal: openDeals,
              ),
              const SizedBox(height: 10),
            ],
            if (!isMobile)
              FtCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: const Color(0xFFE5F0FF),
                      foregroundColor: const Color(0xFF1768F2),
                      child: Text(
                        name.isEmpty ? 'E' : name.substring(0, 1).toUpperCase(),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Good ${_greeting()}',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (code.isNotEmpty)
                            Text(
                              'Employee ID · $code',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: FtTheme.slate700),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FtBadge(
                      label: checkedIn ? 'ON FIELD' : 'OFF FIELD',
                      tone:
                          checkedIn ? FtBadgeTone.success : FtBadgeTone.neutral,
                      icon: checkedIn
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                    ),
                  ],
                ),
              ),
            if (!isMobile) const SizedBox(height: 14),
            if (!isMobile)
              FtSectionCard(
                title: 'Face verification & check-in',
                icon: Icons.face_retouching_natural_rounded,
                subtitle: code.isNotEmpty ? code : null,
                action: FtBadge(
                  label: !faceStatusAvailable
                      ? 'Face status unavailable'
                      : enrolled
                          ? 'Face ready'
                          : 'Setup needed',
                  tone: !faceStatusAvailable
                      ? FtBadgeTone.neutral
                      : enrolled
                          ? FtBadgeTone.success
                          : FtBadgeTone.warning,
                  icon: !faceStatusAvailable
                      ? Icons.cloud_off_rounded
                      : enrolled
                          ? Icons.verified_rounded
                          : Icons.pending_rounded,
                ),
                child: faceActionStrip,
              ),
            if (!isMobile) ...[
              const SizedBox(height: 18),
              FtSectionHeading(
                title: 'Your modules',
                action: TextButton(
                  onPressed: () => unawaited(_openModulePage(
                    MoreModulesPage(
                      modules: moreModules,
                      onOpenProfile: openProfile,
                    ),
                  )),
                  child: const Text('View all'),
                ),
              ),
              const SizedBox(height: 12),
              _DashboardShortcutGrid(
                shortcuts: [
                  _DashboardShortcut(
                    label: 'Leads',
                    icon: Icons.business_center_rounded,
                    onTap: openLeads,
                  ),
                  _DashboardShortcut(
                    label: 'Clients',
                    icon: Icons.groups_2_rounded,
                    onTap: openClients,
                  ),
                  _DashboardShortcut(
                    label: 'Visits',
                    icon: Icons.route_rounded,
                    onTap: openVisits,
                  ),
                  _DashboardShortcut(
                    label: 'Quotations',
                    icon: Icons.request_quote_rounded,
                    onTap: openQuotations,
                  ),
                  _DashboardShortcut(
                    label: 'HRM',
                    icon: Icons.calendar_month_rounded,
                    onTap: openHrm,
                  ),
                  _DashboardShortcut(
                    label: 'Tasks',
                    icon: Icons.task_alt_rounded,
                    onTap: openTasks,
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            if (isMobile)
              _HomeCardShadow(
                child: _TodaySummaryCard(
                  loading: _summaryLoading,
                  leadCount:
                      _summaryError == null ? '${_leadSummary.length}' : '—',
                  visitCount:
                      _summaryError == null ? '${_todayVisits.length}' : '—',
                  quoteCount: _summaryError == null
                      ? '${_quotationSummary.length}'
                      : '—',
                  hasError: _summaryError != null,
                  onViewDetails: openCrm,
                ),
              ),
            if (isMobile) const SizedBox(height: 14),
            if (!isMobile)
              FtSectionHeading(
                title: 'Today’s summary',
                action: FtBadge(
                  label: MaterialLocalizations.of(context)
                      .formatMediumDate(DateTime.now()),
                  tone: FtBadgeTone.neutral,
                  icon: Icons.calendar_month_rounded,
                ),
              ),
            if (!isMobile) const SizedBox(height: 12),
            if (!isMobile)
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 1040
                      ? 4
                      : constraints.maxWidth >= 720
                          ? 3
                          : 2;
                  final tiles = <Widget>[
                    FtMetricTile(
                      icon: Icons.fact_check_rounded,
                      label: 'Attendance',
                      accent: const Color(0xFF2563EB),
                      value: _attendanceLabel,
                      detail: _today?.isCheckedIn == true
                          ? 'Shift in progress'
                          : 'Today’s status',
                    ),
                    FtMetricTile(
                      icon: Icons.schedule_rounded,
                      label: 'Hours today',
                      accent: const Color(0xFF0D9488),
                      value: _hoursToday,
                      detail: _today?.checkIn == null
                          ? 'Starts at check-in'
                          : _today?.isCheckedOut == true
                              ? 'Completed shift'
                              : 'Live since check-in',
                    ),
                    FtMetricTile(
                      icon: Icons.event_available_rounded,
                      label: 'Leave',
                      accent: FtTheme.violet,
                      value: _pendingLeaveCount?.toString() ?? '—',
                      detail: _leaveError != null
                          ? 'Unable to load'
                          : _pendingLeaveCount == 0
                              ? 'No pending requests'
                              : 'Pending requests',
                      onTap: _openLeave,
                    ),
                    FtMetricTile(
                      icon: Icons.login_rounded,
                      label: 'Check-in time',
                      accent: FtTheme.warning,
                      value: _checkInLabel,
                      detail: _today?.checkIn == null
                          ? 'Not checked in'
                          : 'Local time',
                    ),
                  ];
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: tiles.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: 152,
                    ),
                    itemBuilder: (context, index) => tiles[index],
                  );
                },
              ),
            if (isMobile)
              _TodayPlanCard(
                visits: _todayVisits,
                loading: _summaryLoading,
                error: _summaryError,
                onViewAll: openVisits,
              ),
            if (isMobile) const SizedBox(height: 14),
            if (!isMobile)
              FtCard(
                child: Row(
                  children: [
                    FtIconSurface(
                      icon: checkedOut
                          ? Icons.check_circle_rounded
                          : checkedIn
                              ? Icons.work_rounded
                              : Icons.play_arrow_rounded,
                      size: 44,
                      iconSize: 24,
                      radius: 14,
                      color: FtTheme.emeraldDark,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Today’s plan',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$planTitle. $planDetail',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              FtCard(
                accentColor: FtTheme.warning,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FtAppIcon(Icons.info_outline_rounded,
                        color: Color(0xFFB45309)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                            color: Color(0xFF92400E), height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'morning';
    if (hour < 17) return 'afternoon';
    return 'evening';
  }
}

class _DashboardShortcut {
  const _DashboardShortcut({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class _DashboardShortcutGrid extends StatelessWidget {
  const _DashboardShortcutGrid({required this.shortcuts});

  final List<_DashboardShortcut> shortcuts;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900
              ? 6
              : constraints.maxWidth >= 600
                  ? 4
                  : 3;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: shortcuts.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: constraints.maxWidth < 360 ? .95 : 1.08,
            ),
            itemBuilder: (context, index) {
              final shortcut = shortcuts[index];
              return Card(
                margin: EdgeInsets.zero,
                child: InkWell(
                  borderRadius: BorderRadius.circular(FtTheme.cardRadius),
                  onTap: shortcut.onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FtIconSurface(
                          icon: shortcut.icon,
                          size: 40,
                          iconSize: 22,
                          radius: 13,
                          color: FtTheme.emeraldDark,
                        ),
                        const SizedBox(height: 7),
                        Text(
                          shortcut.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      );
}

class _HomeCardShadow extends StatelessWidget {
  const _HomeCardShadow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1B4D7BBD),
              blurRadius: 18,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: child,
      );
}

class _HomeBrandLockup extends StatelessWidget {
  const _HomeBrandLockup();

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _homeBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.location_on_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Fildo',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 21,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'by OnTym',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      );
}

class _MobileDashboardGreeting extends StatelessWidget {
  const _MobileDashboardGreeting({
    required this.firstName,
    required this.roleLabel,
    required this.greeting,
  });

  final String firstName;
  final String roleLabel;
  final String greeting;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 90,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _DashboardGreetingPainter()),
            ),
            Positioned(
              left: 5,
              top: 20,
              width: MediaQuery.sizeOf(context).width * .61,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Good ${_capitalize(greeting)}, '
                    '${_capitalize(firstName.toLowerCase())} 👋',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 20,
                      height: 1.08,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.45,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          roleLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Positioned(
              right: 41,
              top: 7,
              child: Icon(
                Icons.location_on_rounded,
                color: _homeBlue,
                size: 62,
              ),
            ),
          ],
        ),
      );

  String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}

class _DashboardGreetingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF9FCFF), Color(0xFFE7F2FF)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, background);

    final skyline = Paint()..color = const Color(0xFFCFE3FA);
    final buildings = [
      Rect.fromLTWH(size.width * .58, size.height * .57, 21, size.height * .43),
      Rect.fromLTWH(size.width * .65, size.height * .38, 28, size.height * .62),
      Rect.fromLTWH(size.width * .75, size.height * .52, 19, size.height * .48),
      Rect.fromLTWH(size.width * .84, size.height * .31, 31, size.height * .69),
      Rect.fromLTWH(size.width * .95, size.height * .48, 23, size.height * .52),
    ];
    for (final building in buildings) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(building, const Radius.circular(4)),
        skyline,
      );
    }

    final terrain = ui.Path()
      ..moveTo(size.width * .37, size.height)
      ..quadraticBezierTo(
        size.width * .58,
        size.height * .58,
        size.width * .76,
        size.height * .86,
      )
      ..quadraticBezierTo(
        size.width * .88,
        size.height * .98,
        size.width,
        size.height * .63,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(terrain, Paint()..color = const Color(0xFFD8EAFF));

    final route = ui.Path()
      ..moveTo(size.width * .48, size.height * .85)
      ..cubicTo(
        size.width * .67,
        size.height * .55,
        size.width * .77,
        size.height * 1.02,
        size.width * .95,
        size.height * .68,
      );
    canvas.drawPath(
      route,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _DashboardGreetingPainter oldDelegate) => false;
}

class _MobileWelcomeCard extends StatelessWidget {
  const _MobileWelcomeCard({
    required this.checkedIn,
    required this.checkInLabel,
    required this.trackingLive,
    required this.attendanceActions,
  });

  final bool checkedIn;
  final String checkInLabel;
  final bool trackingLive;
  final Widget attendanceActions;

  @override
  Widget build(BuildContext context) => FtCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const _DashboardIconBadge(
              icon: Icons.center_focus_strong_rounded,
              size: 48,
              iconSize: 30,
              radius: 14,
              color: Color(0xFF14B86C),
              background: Color(0xFFE5F9EF),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    checkedIn ? 'You are Checked In' : 'Ready to Check In',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    checkedIn
                        ? 'Since $checkInLabel'
                        : trackingLive
                            ? 'Location is available'
                            : 'Face verification required',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 1,
              height: 48,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: FtTheme.border,
            ),
            attendanceActions,
          ],
        ),
      );
}

class _HomeQuickActions extends StatelessWidget {
  const _HomeQuickActions({
    required this.onAddLead,
    required this.onStartVisit,
    required this.onNewQuote,
    required this.onCreateDeal,
  });

  final VoidCallback onAddLead;
  final VoidCallback onStartVisit;
  final VoidCallback onNewQuote;
  final VoidCallback onCreateDeal;

  @override
  Widget build(BuildContext context) {
    final actions = [
      (
        label: 'Add Lead',
        icon: Icons.people_alt_rounded,
        color: const Color(0xFFDBEAFE),
        foreground: const Color(0xFF1D4ED8),
        onTap: onAddLead,
      ),
      (
        label: 'Start Visit',
        icon: Icons.location_on_rounded,
        color: const Color(0xFFEDE9FE),
        foreground: const Color(0xFF7C3AED),
        onTap: onStartVisit,
      ),
      (
        label: 'New Quote',
        icon: Icons.description_rounded,
        color: const Color(0xFFFEF3C7),
        foreground: const Color(0xFFD97706),
        onTap: onNewQuote,
      ),
      (
        label: 'Create Deal',
        icon: Icons.handshake_rounded,
        color: const Color(0xFFDCFCE7),
        foreground: const Color(0xFF16A34A),
        onTap: onCreateDeal,
      ),
    ];
    return SizedBox(
      width: double.infinity,
      height: 84,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < actions.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: _HomeQuickActionTile(
                label: employeeText(context, actions[index].label),
                icon: actions[index].icon,
                color: actions[index].color,
                foreground: actions[index].foreground,
                onTap: actions[index].onTap,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HomeQuickActionTile extends StatelessWidget {
  const _HomeQuickActionTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.foreground,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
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
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: SizedBox.expand(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: 17, color: foreground),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _TodaySummaryCard extends StatelessWidget {
  const _TodaySummaryCard({
    required this.loading,
    required this.leadCount,
    required this.visitCount,
    required this.quoteCount,
    required this.hasError,
    required this.onViewDetails,
  });

  final bool loading;
  final String leadCount;
  final String visitCount;
  final String quoteCount;
  final bool hasError;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) => FtCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              children: [
                const _DashboardIconBadge(
                  icon: Icons.bar_chart_rounded,
                  size: 32,
                  iconSize: 22,
                  radius: 13,
                  color: _homeBlue,
                  background: Color(0xFFE1EFFF),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    employeeText(context, 'Today’s Summary'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onViewDetails,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                  label: const Text('View Details'),
                  style: TextButton.styleFrom(
                    foregroundColor: _homeBlue,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SummaryValue(
                    label: 'Leads',
                    value: loading ? '…' : leadCount,
                    icon: Icons.people_alt_rounded,
                    tint: const Color(0xFFE3F2FF),
                    foreground: const Color(0xFF168DF4),
                  ),
                ),
                const _SummaryDivider(),
                Expanded(
                  child: _SummaryValue(
                    label: 'Visits',
                    value: loading ? '…' : visitCount,
                    icon: Icons.location_on_rounded,
                    tint: const Color(0xFFF0E9FF),
                    foreground: const Color(0xFF7C3AED),
                  ),
                ),
                const _SummaryDivider(),
                Expanded(
                  child: _SummaryValue(
                    label: 'Quotes',
                    value: loading ? '…' : quoteCount,
                    icon: Icons.description_rounded,
                    tint: const Color(0xFFFFF3D8),
                    foreground: const Color(0xFFF2A900),
                  ),
                ),
                const _SummaryDivider(),
                const Expanded(
                  child: _SummaryValue(
                    label: 'Deals',
                    value: '0',
                    icon: Icons.handshake_rounded,
                    tint: Color(0xFFE4F9ED),
                    foreground: Color(0xFF20B96B),
                  ),
                ),
              ],
            ),
            if (hasError) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Some CRM totals could not be loaded.',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11),
                ),
              ),
            ],
          ],
        ),
      );
}

class _DashboardIconBadge extends StatelessWidget {
  const _DashboardIconBadge({
    required this.icon,
    required this.size,
    required this.iconSize,
    required this.radius,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final double radius;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(radius),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: iconSize, color: color),
      );
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.foreground,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          _DashboardIconBadge(
            icon: icon,
            size: 30,
            iconSize: 20,
            radius: 10,
            color: foreground,
            background: tint,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

class _SummaryDivider extends StatelessWidget {
  const _SummaryDivider();

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 36,
        color: FtTheme.border,
        margin: const EdgeInsets.symmetric(horizontal: 4),
      );
}

class _TodayPlanCard extends StatelessWidget {
  const _TodayPlanCard({
    required this.visits,
    required this.loading,
    required this.error,
    required this.onViewAll,
  });

  final List<VisitItem> visits;
  final bool loading;
  final String? error;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final ordered = [...visits]..sort((first, second) {
        final firstTime = DateTime.tryParse(first.checkIn);
        final secondTime = DateTime.tryParse(second.checkIn);
        if (firstTime == null || secondTime == null) return 0;
        return firstTime.compareTo(secondTime);
      });
    final visibleVisits = ordered.take(3).toList();
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF168DF4), Color(0xFF5575F7)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x333C72D9),
            blurRadius: 18,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    color: _homeBlue,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    '${employeeText(context, 'Today’s Plan')} (${loading ? '…' : visits.length})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onViewAll,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('View All'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (loading && visits.isEmpty)
              const Padding(
                padding: EdgeInsets.all(22),
                child: Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              )
            else if (visits.isEmpty)
              _EmptyTodayPlan(
                hasError: error != null,
                onPlanVisit: onViewAll,
              )
            else
              ...List.generate(visibleVisits.length, (index) {
                final visit = visibleVisits[index];
                final completed = visit.checkOut != null;
                final place = visit.toPlaceName.trim().isNotEmpty
                    ? visit.toPlaceName.trim()
                    : visit.toPlaceAddress.trim().isNotEmpty
                        ? visit.toPlaceAddress.trim()
                        : visit.distributorName;
                return InkWell(
                  onTap: onViewAll,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 66,
                          child: Text(
                            _formatHomeClock(visit.checkIn),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 20,
                          height: 56,
                          child: Column(
                            children: [
                              Container(
                                width: 17,
                                height: 17,
                                decoration: BoxDecoration(
                                  color: completed
                                      ? Colors.white
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: completed
                                    ? const FtAppIcon(
                                        Icons.check,
                                        color: FtTheme.emerald,
                                        size: 12,
                                      )
                                    : null,
                              ),
                              if (index < visibleVisits.length - 1)
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 2,
                                      color:
                                          Colors.white.withValues(alpha: .55),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                visit.distributorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Customer visit · $place',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .84),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            completed ? 'Completed' : 'In progress',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _EmptyTodayPlan extends StatelessWidget {
  const _EmptyTodayPlan({
    required this.hasError,
    required this.onPlanVisit,
  });

  final bool hasError;
  final VoidCallback onPlanVisit;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 90,
        child: Row(
          children: [
            const Expanded(
              child: Center(child: _PlanIllustration()),
            ),
            Container(
              width: 1,
              height: 82,
              color: Colors.white.withValues(alpha: .45),
            ),
            const SizedBox(width: 13),
            Expanded(
              flex: 2,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasError
                        ? 'Today’s visits are unavailable.'
                        : 'No customer visits recorded today.',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: onPlanVisit,
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      foregroundColor: _homeBlue,
                      minimumSize: const Size.fromHeight(38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 21),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Plan a Visit',
                        maxLines: 1,
                        style: TextStyle(fontWeight: FontWeight.w800),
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

class _PlanIllustration extends StatelessWidget {
  const _PlanIllustration();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 110,
        height: 90,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              bottom: 4,
              child: Container(
                width: 88,
                height: 62,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33334A8B),
                      blurRadius: 8,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
            const Positioned(
              top: 2,
              child: Icon(
                Icons.event_note_rounded,
                color: Color(0xFF168DF4),
                size: 62,
              ),
            ),
            const Positioned(
              right: 2,
              bottom: 0,
              child: Icon(
                Icons.calendar_month_rounded,
                color: Color(0xFF9BCBFF),
                size: 42,
              ),
            ),
            const Positioned(
              left: 2,
              bottom: 13,
              child: Icon(
                Icons.eco_rounded,
                color: Color(0xFF72E1A3),
                size: 22,
              ),
            ),
          ],
        ),
      );
}

String _formatHomeClock(String value) {
  final time = DateTime.tryParse(value)?.toLocal();
  if (time == null) return value;
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${time.hour < 12 ? 'AM' : 'PM'}';
}

class _HomeMetricCard extends StatelessWidget {
  const _HomeMetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    this.accent = FtTheme.emerald,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FtTheme.cardRadius),
      side: const BorderSide(color: FtTheme.border),
    );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: shape,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: FtAppIcon(icon, size: 22, color: accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
              ),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
