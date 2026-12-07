import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:ft_core/ft_core.dart';
import 'package:ft_face/ft_face.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:latlong2/latlong.dart';

import '../config/app_config.dart';
import '../attendance/work_photo_check_out_page.dart';
import '../face/face_enroll_page.dart';
import '../face/face_checkin_page.dart';
import '../home/app_shell.dart';
import '../employee/invite_employee_page.dart';
import '../employee/manage_worksites_page.dart';
import '../location/live_location_page.dart';
import '../location/manager_live_map_page.dart';
import '../location/live_location_tracker.dart';
import '../modules/clients_page.dart';
import '../modules/crm_hrm_pages.dart';
import '../modules/leads_page.dart';
import '../modules/lists_pages.dart';
import '../modules/quotation_page.dart';
import '../modules/reports_pages.dart';
import '../profile/profile_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.onSignedOut});

  final VoidCallback onSignedOut;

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
          onOpenLiveTracking: () => unawaited(_openLiveLocation()),
          onReplaceFace: _replaceFaceRegistration,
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

  Future<void> _registerFaceAndCheckIn({
    required String name,
    required String employeeCode,
    required bool requireBlink,
  }) async {
    if (!_faceServiceReady()) return;
    final registered = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FaceEnrollPage(
          faceApi: _faceApi,
          displayName: name,
        ),
      ),
    );
    if (!mounted) return;
    if (registered != true) {
      await _refresh();
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Face registration completed. Opening check-in...'),
      ),
    );
    await _openCheckInPage(
      name: name,
      employeeCode: employeeCode,
      requireBlink: requireBlink,
    );
  }

  Future<void> _replaceFaceRegistration() async {
    if (!_faceServiceReady()) return;
    final replace = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Replace face registration?'),
        content: const Text(
          'Your current face template will be removed before you register again. '
          'If you cancel or registration fails, you will need to register before '
          'checking in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (replace != true || !mounted) return;

    final revoked = await _faceApi.revoke();
    if (!mounted) return;
    final revokeError = revoked.when<String?>(
      ok: (_) => null,
      err: (message) => message,
    );
    if (revokeError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Could not replace face registration: $revokeError')),
      );
      return;
    }

    await _registerFaceAndCheckIn(
      name: _profile?.fullName ?? _profile?.email ?? '',
      employeeCode: _profile?.employeeCode ?? '',
      requireBlink:
          AppConfig.shouldRequireCheckInBlink(_face?.requireBlinkDefault),
    );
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
          _openModulePage(HrmPage(onOpenProfile: openProfile)),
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
    final trackingPoint = _liveTracker.latest;
    final trackingLabel = switch (_liveTracker.state) {
      LiveTrackingState.live => 'LIVE',
      LiveTrackingState.waitingForFix => 'WAITING',
      LiveTrackingState.blocked => 'BLOCKED',
      LiveTrackingState.uploadFailed => 'SYNC ERROR',
      LiveTrackingState.sharingOff => 'OFF',
      LiveTrackingState.needShift => 'NOT STARTED',
      LiveTrackingState.off => 'OFF',
    };
    final trackingDetail = switch (_liveTracker.state) {
      LiveTrackingState.live when trackingPoint != null =>
        'Last GPS fix · ${trackingPoint.lat.toStringAsFixed(5)}, '
            '${trackingPoint.lng.toStringAsFixed(5)}',
      LiveTrackingState.live => 'Live location sharing is active.',
      LiveTrackingState.waitingForFix => 'Waiting for your first GPS fix.',
      LiveTrackingState.blocked =>
        _liveTracker.error ?? 'Allow location access to resume tracking.',
      LiveTrackingState.uploadFailed =>
        _liveTracker.error ?? 'Your latest GPS fix could not be synced.',
      LiveTrackingState.sharingOff =>
        'Turn on location sharing in Profile to resume.',
      LiveTrackingState.needShift => 'Check in to start live location sharing.',
      LiveTrackingState.off => 'Location sharing starts during your shift.',
    };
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
              : 'Register face first, then Check in.',
      onRegister: !faceStatusAvailable
          ? null
          : () async {
              await _registerFaceAndCheckIn(
                name: name,
                employeeCode: code,
                requireBlink: requireCheckInBlink,
              );
            },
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

    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        toolbarHeight: 72,
        backgroundColor: isMobile ? Colors.white : const Color(0xFF10275C),
        foregroundColor: isMobile ? FtTheme.slate900 : Colors.white,
        leading: const Padding(
          padding: EdgeInsets.only(left: 14),
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: FtTheme.emeraldSoft,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.location_on_rounded,
                  color: FtTheme.emeraldDark,
                  size: 25,
                ),
              ),
            ),
          ),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Fildo',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
            ),
            Text(
              'by OnTym',
              style: TextStyle(fontSize: 11, color: FtTheme.slate700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const NotificationsPage(),
              ),
            ),
            icon: const Icon(Icons.notifications_none),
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
                  leading: Icon(Icons.person_outline),
                  title: Text('Profile'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'sign_out',
                child: ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Sign out'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: CircleAvatar(
                radius: 21,
                backgroundColor:
                    isMobile ? FtTheme.emerald : const Color(0xFF7C5CE7),
                child: Text(
                  name.isEmpty ? 'E' : name.substring(0, 1).toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE2EAFF),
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
          await navigator.push(MaterialPageRoute(builder: (_) => route));
          if (mounted) await _refresh();
        },
        destinations: isMobile
            ? const [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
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
                    selectedIcon: Icon(Icons.home),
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
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (isMobile) ...[
              const SizedBox(height: 8),
              _MobileWelcomeCard(
                name: _profile?.fullName?.trim().isNotEmpty == true
                    ? _profile!.fullName!.trim().split(RegExp(r'\s+')).first
                    : 'there',
                role: roleLabel,
                greeting: _greeting(),
                checkedIn: checkedIn,
                checkInLabel: _checkInLabel,
                trackingLive: _liveTracker.isLive,
                attendanceActions: faceActionStrip,
              ),
              const SizedBox(height: 14),
              _HomeQuickActions(
                onAddLead: openLeads,
                onStartVisit: openVisits,
                onNewQuote: openQuotations,
                onCreateDeal: openDeals,
              ),
              const SizedBox(height: 18),
            ],
            if (!isMobile)
              FtCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: FtTheme.emeraldSoft,
                      foregroundColor: FtTheme.emeraldDark,
                      child: Text(
                        name.isEmpty ? 'E' : name.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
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
                            style: const TextStyle(
                              color: FtTheme.slate700,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: FtTheme.navy,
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
                    FtStatusChip(
                      label: checkedIn ? 'ON FIELD' : 'OFF FIELD',
                      ok: checkedIn,
                    ),
                  ],
                ),
              ),
            if (!isMobile) const SizedBox(height: 14),
            if (!isMobile)
              FtCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Face verification & check-in',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        FtStatusChip(
                          label: !faceStatusAvailable
                              ? 'Face status unavailable'
                              : enrolled
                                  ? 'Face ready'
                                  : 'Setup needed',
                          ok: enrolled,
                        ),
                      ],
                    ),
                    if (code.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        code,
                        style: const TextStyle(
                          color: FtTheme.slate700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    faceActionStrip,
                  ],
                ),
              ),
            if (!isMobile) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your modules',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => unawaited(_openModulePage(
                      MoreModulesPage(
                        modules: moreModules,
                        onOpenProfile: openProfile,
                      ),
                    )),
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _DashboardShortcutGrid(
                shortcuts: [
                  _DashboardShortcut(
                    label: 'Leads',
                    icon: Icons.business_center_outlined,
                    onTap: openLeads,
                  ),
                  _DashboardShortcut(
                    label: 'Clients',
                    icon: Icons.groups_2_outlined,
                    onTap: openClients,
                  ),
                  _DashboardShortcut(
                    label: 'Visits',
                    icon: Icons.route_outlined,
                    onTap: openVisits,
                  ),
                  _DashboardShortcut(
                    label: 'Quotations',
                    icon: Icons.request_quote_outlined,
                    onTap: openQuotations,
                  ),
                  _DashboardShortcut(
                    label: 'HRM',
                    icon: Icons.calendar_month_outlined,
                    onTap: openHrm,
                  ),
                  _DashboardShortcut(
                    label: 'Tasks',
                    icon: Icons.task_alt_outlined,
                    onTap: openTasks,
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            if (isMobile)
              _TodaySummaryCard(
                loading: _summaryLoading,
                leadCount:
                    _summaryError == null ? '${_leadSummary.length}' : '—',
                visitCount:
                    _summaryError == null ? '${_todayVisits.length}' : '—',
                quoteCount:
                    _summaryError == null ? '${_quotationSummary.length}' : '—',
                hasError: _summaryError != null,
                onViewDetails: openCrm,
              ),
            if (isMobile) const SizedBox(height: 14),
            if (!isMobile)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Today’s summary',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  Chip(
                    avatar: const Icon(Icons.calendar_month, size: 18),
                    label: Text(
                      MaterialLocalizations.of(context)
                          .formatMediumDate(DateTime.now()),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ],
              ),
            if (!isMobile) const SizedBox(height: 10),
            if (!isMobile)
              GridView.count(
                crossAxisCount: isMobile ? 2 : 4,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: isMobile ? 1.3 : 1.55,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _HomeMetricCard(
                    icon: Icons.fact_check_outlined,
                    label: 'Attendance',
                    accent: const Color(0xFF2563EB),
                    value: _attendanceLabel,
                    detail: _today?.isCheckedIn == true
                        ? 'Shift in progress'
                        : 'Today’s status',
                  ),
                  _HomeMetricCard(
                    icon: Icons.schedule,
                    label: 'Hours today',
                    accent: const Color(0xFF1686C9),
                    value: _hoursToday,
                    detail: _today?.checkIn == null
                        ? 'Starts at check-in'
                        : _today?.isCheckedOut == true
                            ? 'Completed shift'
                            : 'Live since check-in',
                  ),
                  _HomeMetricCard(
                    icon: Icons.event_available_outlined,
                    label: 'Leave',
                    accent: const Color(0xFF7C5CE7),
                    value: _pendingLeaveCount?.toString() ?? '—',
                    detail: _leaveError != null
                        ? 'Unable to load'
                        : _pendingLeaveCount == 0
                            ? 'No pending requests'
                            : 'Pending requests',
                    onTap: _openLeave,
                  ),
                  _HomeMetricCard(
                    icon: Icons.login,
                    label: 'Check-in time',
                    accent: const Color(0xFFF59E0B),
                    value: _checkInLabel,
                    detail: _today?.checkIn == null
                        ? 'Not checked in'
                        : 'Local time',
                  ),
                ],
              ),
            if (isMobile)
              _TodayPlanCard(
                visits: _todayVisits,
                loading: _summaryLoading,
                error: _summaryError,
                onViewAll: openVisits,
              ),
            if (isMobile) const SizedBox(height: 12),
            if (!isMobile)
              FtCard(
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: FtTheme.emeraldSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        checkedOut
                            ? Icons.check_circle_outline_rounded
                            : checkedIn
                                ? Icons.work_outline_rounded
                                : Icons.play_arrow_rounded,
                        color: FtTheme.emeraldDark,
                      ),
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
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$planTitle. $planDetail',
                            style: const TextStyle(
                              color: FtTheme.slate700,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (isMobile) ...[
              const SizedBox(height: 12),
              _TrackingBanner(
                status: trackingLabel,
                detail: trackingDetail,
                onTap: _openLiveLocation,
                child: trackingPoint == null
                    ? null
                    : _DashboardMapPreview(
                        latitude: trackingPoint.lat,
                        longitude: trackingPoint.lng,
                      ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              FtCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, color: Color(0xFFB45309)),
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
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: FtTheme.emeraldSoft,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            shortcut.icon,
                            color: FtTheme.emeraldDark,
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          shortcut.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: FtTheme.slate900,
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

class _DashboardMapPreview extends StatelessWidget {
  const _DashboardMapPreview({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    final location = LatLng(latitude, longitude);
    return ClipRRect(
      borderRadius: BorderRadius.circular(FtTheme.controlRadius),
      child: SizedBox(
        height: 150,
        child: FlutterMap(
          options: MapOptions(initialCenter: location, initialZoom: 14),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'app.fieldtrack.employee',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: location,
                  width: 42,
                  height: 42,
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: FtTheme.emeraldDark,
                    size: 38,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileWelcomeCard extends StatelessWidget {
  const _MobileWelcomeCard({
    required this.name,
    required this.role,
    required this.greeting,
    required this.checkedIn,
    required this.checkInLabel,
    required this.trackingLive,
    required this.attendanceActions,
  });

  final String name;
  final String role;
  final String greeting;
  final bool checkedIn;
  final String checkInLabel;
  final bool trackingLive;
  final Widget attendanceActions;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Stack(
          children: [
            Positioned(
              right: 0,
              top: 2,
              child: Icon(
                Icons.location_on_rounded,
                size: 42,
                color: Colors.white.withValues(alpha: .42),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Good ${_capitalize(greeting)}, $name 👋',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  role,
                  style: const TextStyle(
                    color: Color(0xFFE0EAFF),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A102744),
                        blurRadius: 16,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: FtTheme.successSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: FtTheme.success,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  checkedIn
                                      ? 'You’re Checked In'
                                      : 'Ready to check in',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF15803D),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  checkedIn
                                      ? 'Since $checkInLabel'
                                      : trackingLive
                                          ? 'Location is available'
                                          : 'Face verification required',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: FtTheme.slate700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          attendanceActions,
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
        icon: Icons.people_alt_outlined,
        color: const Color(0xFFDBEAFE),
        foreground: const Color(0xFF1D4ED8),
        onTap: onAddLead,
      ),
      (
        label: 'Start Visit',
        icon: Icons.location_on_outlined,
        color: const Color(0xFFEDE9FE),
        foreground: const Color(0xFF7C3AED),
        onTap: onStartVisit,
      ),
      (
        label: 'New Quote',
        icon: Icons.description_outlined,
        color: const Color(0xFFFEF3C7),
        foreground: const Color(0xFFD97706),
        onTap: onNewQuote,
      ),
      (
        label: 'Create Deal',
        icon: Icons.handshake_outlined,
        color: const Color(0xFFDCFCE7),
        foreground: const Color(0xFF16A34A),
        onTap: onCreateDeal,
      ),
    ];
    return SizedBox(
      height: 100,
      child: Row(
        children: [
          for (var index = 0; index < actions.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: _HomeQuickActionTile(
                label: actions[index].label,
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
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: foreground, size: 24),
                const SizedBox(height: 7),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FtTheme.slate900,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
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
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Today’s Summary',
                    style: TextStyle(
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
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _SummaryValue(
                    label: 'Leads',
                    value: loading ? '…' : leadCount,
                    icon: Icons.people_alt_outlined,
                    tint: const Color(0xFFDBEAFE),
                    foreground: const Color(0xFF1D4ED8),
                  ),
                ),
                const _SummaryDivider(),
                Expanded(
                  child: _SummaryValue(
                    label: 'Visits',
                    value: loading ? '…' : visitCount,
                    icon: Icons.location_on_outlined,
                    tint: const Color(0xFFEDE9FE),
                    foreground: const Color(0xFF7C3AED),
                  ),
                ),
                const _SummaryDivider(),
                Expanded(
                  child: _SummaryValue(
                    label: 'Quotes',
                    value: loading ? '…' : quoteCount,
                    icon: Icons.description_outlined,
                    tint: const Color(0xFFFEF3C7),
                    foreground: const Color(0xFFD97706),
                  ),
                ),
                const _SummaryDivider(),
                const Expanded(
                  child: _SummaryValue(
                    label: 'Deals',
                    value: '—',
                    icon: Icons.handshake_outlined,
                    tint: Color(0xFFDCFCE7),
                    foreground: Color(0xFF16A34A),
                  ),
                ),
              ],
            ),
            if (hasError) ...[
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Some CRM totals could not be loaded.',
                  style: TextStyle(color: FtTheme.slate700, fontSize: 11),
                ),
              ),
            ],
          ],
        ),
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
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: foreground, size: 18),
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
                  style: const TextStyle(
                    fontSize: 10,
                    color: FtTheme.slate700,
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
        height: 42,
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
    return FtCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Today’s Plan (${loading ? '…' : visits.length})',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewAll,
                child: const Text('View All →'),
              ),
            ],
          ),
          if (loading && visits.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (visits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                error == null
                    ? 'No customer visits recorded today.'
                    : 'Today’s visits are unavailable.',
                style: const TextStyle(color: FtTheme.slate700),
              ),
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 72,
                        child: Text(
                          _formatHomeClock(visit.checkIn),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 22,
                        height: 58,
                        child: Column(
                          children: [
                            Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: completed
                                    ? const Color(0xFF2563EB)
                                    : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF2563EB),
                                  width: 2,
                                ),
                              ),
                              child: completed
                                  ? const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 12,
                                    )
                                  : null,
                            ),
                            if (index < visibleVisits.length - 1)
                              Expanded(
                                child: Center(
                                  child: Container(
                                    width: 2,
                                    color: const Color(0xFFD8E2F2),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              visit.distributorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              'Customer visit · $place',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: FtTheme.slate700,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: completed
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          completed ? 'Completed' : 'In progress',
                          style: TextStyle(
                            color: completed
                                ? const Color(0xFF15803D)
                                : const Color(0xFF0369A1),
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
    );
  }
}

class _TrackingBanner extends StatelessWidget {
  const _TrackingBanner({
    required this.status,
    required this.detail,
    required this.onTap,
    this.child,
  });

  final String status;
  final String detail;
  final VoidCallback onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF3FF),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Icon(
                            Icons.route_rounded,
                            color: Color(0xFF93B9F5),
                            size: 32,
                          ),
                          Positioned(
                            right: 7,
                            top: 4,
                            child: Icon(
                              Icons.location_on_rounded,
                              color: status == 'LIVE'
                                  ? FtTheme.success
                                  : FtTheme.emerald,
                              size: 25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Field Tracking, Simplified',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: status == 'LIVE'
                                      ? FtTheme.success
                                      : const Color(0xFF94A3B8),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  detail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: FtTheme.slate700,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: FtTheme.emerald,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                  ],
                ),
                if (child != null) ...[
                  const SizedBox(height: 10),
                  child!,
                ],
              ],
            ),
          ),
        ),
      );
}

String _capitalize(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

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
      color: Colors.white,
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
                    child: Icon(icon, size: 22, color: accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: FtTheme.slate700,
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
                      color: FtTheme.slate900,
                    ),
              ),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: FtTheme.slate700, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
