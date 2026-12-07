import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../home/app_shell.dart';
import 'lists_pages.dart';
import 'premium_form_ui.dart';

class LeadsPage extends StatefulWidget {
  const LeadsPage({
    super.key,
    this.onOpenProfile,
    this.onNavigate,
  });

  final VoidCallback? onOpenProfile;
  final ValueChanged<int>? onNavigate;

  @override
  State<LeadsPage> createState() => _LeadsPageState();
}

class _LeadsPageState extends State<LeadsPage> {
  final LeadsRepository _repository = LeadsRepository();
  final TextEditingController _search = TextEditingController();
  List<LeadItem> _leads = [];
  List<LeadEmployee> _employees = [];
  String? _error;
  String _statusFilter = 'all';
  String _advancedStatus = 'all';
  String _ownerFilter = 'all';
  bool _sortNewestFirst = true;
  bool _loading = true;
  bool _canAssign = false;

  @override
  void initState() {
    super.initState();
    final role = FtSupabase.user?.appMetadata['fieldtrack_role'];
    _canAssign = role == 'manager' || role == 'admin';
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _repository.list();
    if (!mounted) return;
    result.when(
      ok: (items) => setState(() {
        _leads = items;
        _loading = false;
      }),
      err: (message) => setState(() {
        _error = message;
        _loading = false;
      }),
    );
    if (_canAssign) {
      final employees = await _repository.listEmployees();
      if (!mounted) return;
      employees.when(
        ok: (items) => setState(() => _employees = items),
        err: (message) => setState(() => _error = message),
      );
    }
  }

  Future<void> _createLead() async {
    final saved = await Navigator.of(context).push<LeadItem>(
      MaterialPageRoute(
        builder: (_) => LeadEditorPage(
          canAssign: _canAssign,
          employees: _employees,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (saved != null && mounted) await _load();
  }

  Future<void> _openLead(LeadItem lead) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LeadProfilePage(
          lead: lead,
          canAssign: _canAssign,
          employees: _employees,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _addFollowUpFor(LeadItem lead) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LeadFollowUpPage(leadId: lead.id),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _contactLead(String? phone, {required bool whatsapp}) async {
    final value = phone?.trim() ?? '';
    if (value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No phone number is saved for this lead.')),
      );
      return;
    }
    final number = value.replaceAll(RegExp(r'\D'), '');
    if (whatsapp && number.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('This phone number is not valid for WhatsApp.')),
      );
      return;
    }
    final uri = whatsapp
        ? Uri.https('wa.me', '/$number')
        : Uri(scheme: 'tel', path: value);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            whatsapp
                ? 'Could not open WhatsApp for this phone number.'
                : 'Could not open the phone app for this number.',
          ),
        ),
      );
    }
  }

  Future<void> _showFilters() async {
    var status = _advancedStatus;
    var owner = _ownerFilter;
    final filters = await showModalBottomSheet<_LeadFilterSelection>(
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
                  'Filter leads',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All statuses')),
                    DropdownMenuItem(value: 'new', child: Text('New')),
                    DropdownMenuItem(
                        value: 'contacted', child: Text('Contacted')),
                    DropdownMenuItem(
                        value: 'qualified', child: Text('Qualified')),
                    DropdownMenuItem(value: 'won', child: Text('Converted')),
                    DropdownMenuItem(value: 'lost', child: Text('Lost')),
                  ],
                  onChanged: (value) =>
                      updateSheet(() => status = value ?? 'all'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: owner,
                  decoration: const InputDecoration(labelText: 'Owner'),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('All owners'),
                    ),
                    ..._employees.map(
                      (employee) => DropdownMenuItem(
                        value: employee.id,
                        child: Text(employee.label),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      updateSheet(() => owner = value ?? 'all'),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(
                        const _LeadFilterSelection(status: 'all', owner: 'all'),
                      ),
                      child: const Text('Clear'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.of(sheetContext).pop(
                        _LeadFilterSelection(status: status, owner: owner),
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
      _advancedStatus = filters.status;
      _ownerFilter = filters.owner;
      _statusFilter = switch (filters.status) {
        'new' => 'new',
        'contacted' || 'qualified' => 'in_progress',
        'won' => 'converted',
        _ => 'all',
      };
    });
  }

  Future<void> _exportLeads(List<LeadItem> leads,
      {required bool preview}) async {
    final rows = <List<String>>[
      ['Lead Name', 'Company', 'Location', 'Status', 'Owner'],
      for (final lead in leads)
        [
          lead.contactName,
          lead.companyName,
          _previewLeadLocations[lead.id] ?? 'Not recorded',
          _leadStatusLabel(lead.status),
          _ownerFor(lead, preview: preview),
        ],
    ];
    final csv = rows.map((row) => row.map(_escapeCsv).join(',')).join('\r\n');
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          preview
              ? 'Preview CSV copied. These examples are not saved to Supabase.'
              : 'Filtered lead CSV copied. Paste it into a spreadsheet.',
        ),
      ),
    );
  }

  Future<void> _showPreviewLead(LeadItem lead) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(lead.companyName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FtStatusChip(label: 'PREVIEW ONLY', ok: false),
            const SizedBox(height: 12),
            _LeadDetailRow(
              icon: Icons.person_outline_rounded,
              label: 'Lead name',
              value: lead.contactName,
            ),
            _LeadDetailRow(
              icon: Icons.place_outlined,
              label: 'Location',
              value: _previewLeadLocations[lead.id] ?? 'Not recorded',
            ),
            _LeadDetailRow(
              icon: Icons.flag_outlined,
              label: 'Status',
              value: _leadStatusLabel(lead.status),
            ),
          ],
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

  String _ownerFor(LeadItem lead, {required bool preview}) {
    if (preview && lead.id.startsWith('preview-')) return 'You · Preview';
    if (lead.assignedTo == null) return 'Unassigned';
    if (lead.assignedTo == FtSupabase.user?.id) return 'You';
    return _employeeFor(lead.assignedTo)?.label ?? 'Assigned employee';
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final query = _search.text.trim().toLowerCase();
    final preview = !_loading && _leads.isEmpty;
    final sourceLeads = preview ? _previewLeads : _leads;
    final visible = filterLeads(
      sourceLeads,
      query: query,
      status: _statusFilter,
    ).where((lead) {
      final matchesAdvancedStatus =
          _advancedStatus == 'all' || lead.status == _advancedStatus;
      final matchesOwner =
          _ownerFilter == 'all' || lead.assignedTo == _ownerFilter;
      return matchesAdvancedStatus && matchesOwner;
    }).toList();
    visible.sort((first, second) {
      final firstDate = DateTime.tryParse(first.updatedAt);
      final secondDate = DateTime.tryParse(second.updatedAt);
      if (firstDate == null || secondDate == null) return 0;
      return _sortNewestFirst
          ? secondDate.compareTo(firstDate)
          : firstDate.compareTo(secondDate);
    });
    final statusCounts = <String, int>{
      'all': sourceLeads.length,
      'new': sourceLeads.where((lead) => lead.status == 'new').length,
      'in_progress': sourceLeads
          .where((lead) =>
              lead.status == 'contacted' || lead.status == 'qualified')
          .length,
      'converted': sourceLeads
          .where((lead) => lead.status == 'won' || lead.status == 'converted')
          .length,
      'lost': sourceLeads.where((lead) => lead.status == 'lost').length,
    };
    const statusFilters = [
      (
        id: 'all',
        label: 'All Leads',
        icon: Icons.people_alt_rounded,
        color: Color(0xFF2563EB),
      ),
      (
        id: 'new',
        label: 'New',
        icon: Icons.auto_awesome_rounded,
        color: Color(0xFF3B82F6),
      ),
      (
        id: 'in_progress',
        label: 'In Progress',
        icon: Icons.schedule_rounded,
        color: Color(0xFFD97706),
      ),
      (
        id: 'converted',
        label: 'Converted',
        icon: Icons.check_circle_rounded,
        color: Color(0xFF16A34A),
      ),
      (
        id: 'lost',
        label: 'Lost',
        icon: Icons.cancel_rounded,
        color: Color(0xFFDC2626),
      ),
    ];

    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        toolbarHeight: 72,
        backgroundColor: Colors.white,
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
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Leads',
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  color: FtTheme.slate900,
                                  fontWeight: FontWeight.w900,
                                ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Manage and track your leads on the go',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: FtTheme.slate700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _createLead,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text('Add Lead'),
                ),
              ],
            ),
          ),
          if (isMobile)
            SizedBox(
              height: 108,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 3,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: statusFilters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 7),
                itemBuilder: (context, index) {
                  final filter = statusFilters[index];
                  return _LeadStatusFilterCard(
                    label: filter.label,
                    count: statusCounts[filter.id] ?? 0,
                    icon: filter.icon,
                    color: filter.color,
                    selected: _statusFilter == filter.id,
                    onTap: () => setState(() {
                      _statusFilter = filter.id;
                      _advancedStatus = 'all';
                    }),
                  );
                },
              ),
            )
          else
            SizedBox(
              height: 70,
              child: ListView.separated(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                scrollDirection: Axis.horizontal,
                itemCount: statusFilters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final filter = statusFilters[index];
                  return FtCountFilterCard(
                    label: filter.label,
                    count: statusCounts[filter.id] ?? 0,
                    selected: _statusFilter == filter.id,
                    onTap: () => setState(() {
                      _statusFilter = filter.id;
                      _advancedStatus = 'all';
                    }),
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search leads by name, company...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _search.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  tooltip: 'Filter leads',
                  onPressed: _showFilters,
                  icon: const Icon(Icons.filter_list_rounded),
                ),
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  tooltip: 'Sort or export leads',
                  onSelected: (selection) {
                    if (selection == 'export') {
                      _exportLeads(visible, preview: preview);
                    } else {
                      setState(() => _sortNewestFirst = selection == 'newest');
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'newest',
                      child: Text('Newest first'),
                    ),
                    const PopupMenuItem(
                      value: 'oldest',
                      child: Text('Oldest first'),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'export',
                      child: Text('Export filtered CSV'),
                    ),
                  ],
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: FtTheme.emeraldSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.swap_vert_rounded,
                      color: FtTheme.emeraldDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_ownerFilter != 'all' || _advancedStatus != 'all')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() {
                    _ownerFilter = 'all';
                    _advancedStatus = 'all';
                    _statusFilter = 'all';
                  }),
                  icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                  label: const Text('Clear filters'),
                ),
              ),
            ),
          if (_loading && _leads.isEmpty)
            const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  if (preview)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: FtStatusChip(
                        label: 'PREVIEW EXAMPLES · NOT SAVED',
                        ok: false,
                      ),
                    ),
                  if (_error != null) _ErrorCard(message: _error!),
                  if (visible.isEmpty)
                    _EmptyLeadsState(
                      hasSearch: query.isNotEmpty ||
                          _statusFilter != 'all' ||
                          _ownerFilter != 'all',
                      onCreate: _createLead,
                    )
                  else if (isMobile)
                    ...visible.map(
                      (lead) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _LeadMobileCard(
                          lead: lead,
                          location:
                              _previewLeadLocations[lead.id] ?? 'Not recorded',
                          allowContact: !preview,
                          onOpen: () => preview
                              ? _showPreviewLead(lead)
                              : _openLead(lead),
                          onFollowUp:
                              preview ? null : () => _addFollowUpFor(lead),
                          onCall: () => _contactLead(
                            lead.phone,
                            whatsapp: false,
                          ),
                          onWhatsApp: () => _contactLead(
                            lead.phone,
                            whatsapp: true,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Lead details · swipe horizontally',
                        style: TextStyle(
                          color: FtTheme.slate700,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: _leadTableWidth,
                        child: Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const _LeadTableHeader(),
                              ...visible.map(
                                (lead) => _LeadTableRow(
                                  lead: lead,
                                  location: _previewLeadLocations[lead.id] ??
                                      'Not recorded',
                                  owner: _ownerFor(lead, preview: preview),
                                  preview: preview,
                                  onOpen: () => preview
                                      ? _showPreviewLead(lead)
                                      : _openLead(lead),
                                  onDetails: () => preview
                                      ? _showPreviewLead(lead)
                                      : _openLead(lead),
                                  onFollowUp: preview
                                      ? null
                                      : () => _addFollowUpFor(lead),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: isMobile
          ? FieldTrackMainNavigationBar(
              selectedIndex: 1,
              onDestinationSelected: (index) {
                if (index == 1) return;
                final onNavigate = widget.onNavigate;
                if (onNavigate != null) {
                  onNavigate(index);
                } else if (index == 0) {
                  Navigator.of(context).maybePop();
                }
              },
            )
          : null,
    );
  }

  LeadEmployee? _employeeFor(String? id) {
    if (id == null) return null;
    for (final employee in _employees) {
      if (employee.id == id) return employee;
    }
    return null;
  }
}

class LeadProfilePage extends StatefulWidget {
  const LeadProfilePage({
    super.key,
    required this.lead,
    required this.canAssign,
    required this.employees,
    this.onOpenProfile,
  });

  final LeadItem lead;
  final bool canAssign;
  final List<LeadEmployee> employees;
  final VoidCallback? onOpenProfile;

  @override
  State<LeadProfilePage> createState() => _LeadProfilePageState();
}

class _LeadProfilePageState extends State<LeadProfilePage> {
  final LeadsRepository _repository = LeadsRepository();
  late LeadItem _lead = widget.lead;
  List<LeadFollowUpItem> _followUps = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFollowUps();
  }

  Future<void> _loadFollowUps() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _repository.followUps(_lead.id);
    if (!mounted) return;
    result.when(
      ok: (items) => setState(() {
        _followUps = items;
        _loading = false;
      }),
      err: (message) => setState(() {
        _error = message;
        _loading = false;
      }),
    );
  }

  Future<void> _changeStatus(String status) async {
    final result = await _repository.updateStatus(id: _lead.id, status: status);
    if (!mounted) return;
    result.when(
      ok: (lead) => setState(() => _lead = lead),
      err: (message) => _showError(message),
    );
  }

  Future<void> _changeAssignment(String? employeeId) async {
    setState(() => _saving = true);
    final result =
        await _repository.assign(id: _lead.id, employeeId: employeeId);
    if (!mounted) return;
    setState(() => _saving = false);
    result.when(
      ok: (lead) => setState(() => _lead = lead),
      err: (message) => _showError(message),
    );
  }

  Future<void> _addFollowUp() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LeadFollowUpPage(leadId: _lead.id),
      ),
    );
    if (saved == true && mounted) await _loadFollowUps();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _employeeName(String? employeeId) {
    if (employeeId == null) return 'Unassigned';
    for (final employee in widget.employees) {
      if (employee.id == employeeId) {
        return employee.fullName.isEmpty ? employee.email : employee.fullName;
      }
    }
    return employeeId;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: const Text('Lead profile'),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addFollowUp,
        icon: const Icon(Icons.add_comment_rounded),
        label: const Text('Follow-up'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          FtCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _LeadIcon(
                      icon: Icons.business_center_rounded,
                      size: 52,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _lead.companyName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _LeadDetailRow(
                  icon: Icons.person_outline_rounded,
                  label: 'Contact',
                  value:
                      _lead.contactName.isEmpty ? 'Not set' : _lead.contactName,
                ),
                _LeadDetailRow(
                  icon: Icons.email_outlined,
                  label: 'Email',
                  value: _lead.email ?? 'Not set',
                ),
                _LeadDetailRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: _lead.phone ?? 'Not set',
                ),
                _LeadDetailRow(
                  icon: Icons.source_outlined,
                  label: 'Source',
                  value: _lead.source.isEmpty ? 'Not set' : _lead.source,
                ),
                _LeadDetailRow(
                  icon: Icons.person_pin_circle_outlined,
                  label: 'Assigned to',
                  value: _employeeName(_lead.assignedTo),
                ),
                if (_lead.nextFollowUpAt != null)
                  _LeadDetailRow(
                    icon: Icons.event_available_outlined,
                    label: 'Next follow-up',
                    value: _formatDate(_lead.nextFollowUpAt!),
                  ),
                if (_lead.notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    _lead.notes,
                    style: const TextStyle(height: 1.4),
                  ),
                ],
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _lead.status,
                  decoration: const InputDecoration(
                    labelText: 'Lead status',
                    border: OutlineInputBorder(),
                  ),
                  items: _leadStatuses
                      .map((status) => DropdownMenuItem(
                            value: status,
                            child: Text(_title(status)),
                          ))
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null && value != _lead.status) {
                            _changeStatus(value);
                          }
                        },
                ),
                if (widget.canAssign) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _lead.assignedTo,
                    decoration: const InputDecoration(
                      labelText: 'Assign to employee',
                      border: OutlineInputBorder(),
                    ),
                    items: widget.employees
                        .map((employee) => DropdownMenuItem(
                              value: employee.id,
                              child: Text(
                                employee.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: _saving ? null : _changeAssignment,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Follow-up history',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              IconButton(
                tooltip: 'Refresh follow-ups',
                onPressed: _loadFollowUps,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) _ErrorCard(message: _error!),
          if (!_loading && _error == null && _followUps.isEmpty)
            const FtCard(
              child: Text('No follow-ups recorded yet.'),
            ),
          ..._followUps.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FtCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      color: FtTheme.emeraldDark,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _title(item.activityType),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(item.notes),
                          const SizedBox(height: 5),
                          Text(
                            _formatDate(item.createdAt),
                            style: const TextStyle(
                              color: FtTheme.slate700,
                              fontSize: 12,
                            ),
                          ),
                          if (item.nextFollowUpAt != null)
                            Text(
                              'Next: ${_formatDate(item.nextFollowUpAt!)}',
                              style: const TextStyle(
                                color: FtTheme.emeraldDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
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
}

class LeadEditorPage extends StatefulWidget {
  const LeadEditorPage({
    super.key,
    required this.canAssign,
    required this.employees,
    this.onOpenProfile,
  });

  final bool canAssign;
  final List<LeadEmployee> employees;
  final VoidCallback? onOpenProfile;

  @override
  State<LeadEditorPage> createState() => _LeadEditorPageState();
}

class _LeadEditorPageState extends State<LeadEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _company = TextEditingController();
  final _contact = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _source = TextEditingController();
  final _notes = TextEditingController();
  final LeadsRepository _repository = LeadsRepository();
  String? _assignedTo;
  String _status = 'new';
  bool _saving = false;

  @override
  void dispose() {
    _company.dispose();
    _contact.dispose();
    _email.dispose();
    _phone.dispose();
    _source.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final result = await _repository.save(
      companyName: _company.text,
      contactName: _contact.text,
      email: _email.text,
      phone: _phone.text,
      status: _status,
      source: _source.text,
      notes: _notes.text,
      assignedTo: _assignedTo,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    result.when(
      ok: (lead) => Navigator.of(context).pop(lead),
      err: (message) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PremiumFormTheme(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Create lead'),
          actions: [
            if (widget.onOpenProfile != null)
              FtProfileMenuButton(
                displayName: FtSupabase.user?.email ?? 'Employee',
                onOpenProfile: widget.onOpenProfile!,
              ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              const PremiumFormHeader(
                title: 'Create a lead',
                subtitle: 'Capture a new opportunity and its contact details.',
                icon: Icons.person_add_alt_1_rounded,
                badge: 'CRM',
              ),
              const SizedBox(height: 16),
              PremiumSectionCard(
                title: 'Client information',
                subtitle: 'Add the company and primary contact.',
                icon: Icons.business_center_outlined,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _company,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Company / Client *',
                        prefixIcon: Icon(Icons.business_outlined),
                      ),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty)
                              ? 'Enter a company or client name'
                              : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _contact,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Contact name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.mail_outline_rounded),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        if (email.isNotEmpty &&
                            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(email)) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              PremiumSectionCard(
                title: 'Lead details',
                subtitle: 'Track the source, status, and next steps.',
                icon: Icons.track_changes_rounded,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _source,
                      decoration: const InputDecoration(
                        labelText: 'Lead source',
                        prefixIcon: Icon(Icons.campaign_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _status,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        prefixIcon: Icon(Icons.flag_outlined),
                      ),
                      items: _leadStatuses
                          .map((status) => DropdownMenuItem(
                                value: status,
                                child: Text(_title(status)),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _status = value);
                      },
                    ),
                    if (widget.canAssign) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _assignedTo,
                        decoration: const InputDecoration(
                          labelText: 'Assign to',
                          prefixIcon: Icon(Icons.assignment_ind_outlined),
                        ),
                        items: widget.employees
                            .map((employee) => DropdownMenuItem(
                                  value: employee.id,
                                  child: Text(employee.label),
                                ))
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _assignedTo = value),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _notes,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Notes',
                        alignLabelWithHint: true,
                        prefixIcon: Icon(Icons.notes_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: PremiumStickyAction(
          label: 'Save lead',
          icon: Icons.save_rounded,
          onPressed: _saving ? null : _save,
          isLoading: _saving,
        ),
      ),
    );
  }
}

class LeadFollowUpPage extends StatefulWidget {
  const LeadFollowUpPage({super.key, required this.leadId});

  final String leadId;

  @override
  State<LeadFollowUpPage> createState() => _LeadFollowUpPageState();
}

class _LeadFollowUpPageState extends State<LeadFollowUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _notes = TextEditingController();
  final LeadsRepository _repository = LeadsRepository();
  String _activityType = 'call';
  DateTime? _nextFollowUp;
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _nextFollowUp ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (date != null) setState(() => _nextFollowUp = date);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final result = await _repository.addFollowUp(
      leadId: widget.leadId,
      activityType: _activityType,
      notes: _notes.text,
      nextFollowUpAt: _nextFollowUp,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    result.when(
      ok: (_) => Navigator.of(context).pop(true),
      err: (message) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(title: const Text('Add follow-up')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FtCard(
              child: Column(
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Follow-up details',
                      style: TextStyle(
                        color: FtTheme.slate900,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _activityType,
                    decoration: const InputDecoration(labelText: 'Activity'),
                    items: const [
                      DropdownMenuItem(value: 'call', child: Text('Call')),
                      DropdownMenuItem(value: 'email', child: Text('Email')),
                      DropdownMenuItem(
                          value: 'meeting', child: Text('Meeting')),
                      DropdownMenuItem(value: 'note', child: Text('Note')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _activityType = value);
                      }
                    },
                  ),
                  TextFormField(
                    controller: _notes,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'Outcome / notes *',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                            ? 'Add follow-up notes'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_available_rounded),
                    label: Text(
                      _nextFollowUp == null
                          ? 'Schedule next follow-up'
                          : 'Next: ${_formatDate(_nextFollowUp!.toIso8601String())}',
                    ),
                  ),
                  if (_nextFollowUp != null)
                    TextButton(
                      onPressed: () => setState(() => _nextFollowUp = null),
                      child: const Text('Clear reminder'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_saving ? 'Saving…' : 'Save follow-up'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadIcon extends StatelessWidget {
  const _LeadIcon({required this.icon, this.size = 46});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: FtTheme.emeraldSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(icon, color: FtTheme.emeraldDark),
      );
}

class _LeadStatusFilterCard extends StatelessWidget {
  const _LeadStatusFilterCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : color;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 82,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? color : color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : color.withValues(alpha: 0.13),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, size: 19, color: foreground),
              Text(
                '$count',
                style: TextStyle(
                  color: selected ? Colors.white : FtTheme.slate900,
                  fontSize: 20,
                  height: 1,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? Colors.white : FtTheme.slate700,
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeadMobileCard extends StatelessWidget {
  const _LeadMobileCard({
    required this.lead,
    required this.location,
    required this.allowContact,
    required this.onOpen,
    required this.onFollowUp,
    required this.onCall,
    required this.onWhatsApp,
  });

  final LeadItem lead;
  final String location;
  final bool allowContact;
  final VoidCallback onOpen;
  final VoidCallback? onFollowUp;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final accent = _leadAccentColor(lead.status);
    final details = <String>[
      if (lead.contactName.trim().isNotEmpty) lead.contactName.trim(),
      if (location != 'Not recorded') location,
      if (lead.source.trim().isNotEmpty) lead.source.trim(),
    ];
    final phoneAvailable =
        allowContact && lead.phone?.trim().isNotEmpty == true;
    final dateValue = lead.nextFollowUpAt ?? lead.updatedAt;
    final dateLabel =
        lead.nextFollowUpAt == null ? 'Updated' : 'Next follow-up';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: FtTheme.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.business_rounded, color: accent, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lead.companyName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: FtTheme.slate900,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _LeadStatusChip(status: lead.status),
                        SizedBox(
                          width: 30,
                          height: 30,
                          child: PopupMenuButton<String>(
                            tooltip: 'Lead actions',
                            padding: EdgeInsets.zero,
                            onSelected: (action) {
                              if (action == 'details') onOpen();
                              if (action == 'follow_up') onFollowUp?.call();
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: 'details',
                                child: Text('View details'),
                              ),
                              if (onFollowUp != null)
                                const PopupMenuItem(
                                  value: 'follow_up',
                                  child: Text('Add follow-up'),
                                ),
                            ],
                            icon: const Icon(
                              Icons.more_horiz_rounded,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      details.isEmpty
                          ? 'Contact and source not recorded'
                          : details.join('  |  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: FtTheme.slate700,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.event_outlined,
                          size: 15,
                          color: FtTheme.slate700,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '$dateLabel: ${_formatDate(dateValue)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: FtTheme.slate700,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        _LeadContactButton(
                          label: 'Call',
                          icon: Icons.call_rounded,
                          color: const Color(0xFF16A34A),
                          enabled: phoneAvailable,
                          onPressed: onCall,
                        ),
                        const SizedBox(width: 4),
                        _LeadContactButton(
                          label: 'WhatsApp',
                          icon: Icons.chat_rounded,
                          color: const Color(0xFF128C7E),
                          enabled: phoneAvailable,
                          onPressed: onWhatsApp,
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

class _LeadContactButton extends StatelessWidget {
  const _LeadContactButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: enabled ? label : '$label unavailable: no phone number',
        onPressed: enabled ? onPressed : null,
        constraints: const BoxConstraints.tightFor(width: 32, height: 32),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          backgroundColor: color.withValues(alpha: enabled ? 0.1 : 0.05),
          foregroundColor: enabled ? color : FtTheme.slate700,
        ),
        icon: Icon(icon, size: 17),
      );
}

Color _leadAccentColor(String status) => switch (status.toLowerCase()) {
      'won' || 'converted' => const Color(0xFF16A34A),
      'lost' => const Color(0xFFDC2626),
      'contacted' || 'qualified' => const Color(0xFFD97706),
      _ => const Color(0xFF2563EB),
    };

class _LeadStatusChip extends StatelessWidget {
  const _LeadStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = _leadAccentColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        _leadStatusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _LeadDetailRow extends StatelessWidget {
  const _LeadDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 19, color: FtTheme.slate700),
            const SizedBox(width: 10),
            SizedBox(
              width: MediaQuery.sizeOf(context).width < 380 ? 88 : 108,
              child: Text(
                label,
                style: const TextStyle(color: FtTheme.slate700),
              ),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => FtCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded, color: Color(0xFFB91C1C)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Color(0xFF991B1B)),
              ),
            ),
          ],
        ),
      );
}

class _EmptyLeadsState extends StatelessWidget {
  const _EmptyLeadsState({
    required this.hasSearch,
    required this.onCreate,
  });

  final bool hasSearch;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _LeadIcon(icon: Icons.people_alt_outlined, size: 64),
              const SizedBox(height: 12),
              Text(
                hasSearch ? 'No matching leads' : 'No leads yet',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                hasSearch
                    ? 'Try another search.'
                    : 'Create a lead to start tracking customer conversations.',
                textAlign: TextAlign.center,
              ),
              if (!hasSearch) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('Create first lead'),
                ),
              ],
            ],
          ),
        ),
      );
}

const _leadTableWidth = 742.0;
const _leadStatuses = ['new', 'contacted', 'qualified', 'won', 'lost'];
const _previewLeadLocations = {
  'preview-lead-metro': 'Indiranagar, Bengaluru',
  'preview-lead-nova': 'Whitefield, Bengaluru',
};
final _previewLeads = <LeadItem>[
  LeadItem(
    id: 'preview-lead-metro',
    companyName: 'Metro Retail',
    contactName: 'Anita Verma',
    status: 'new',
    source: 'Preview',
    notes: 'Interested in a store visit and product walkthrough.',
    createdBy: 'preview',
    createdAt: '2026-12-01T04:30:00Z',
    updatedAt: '2026-12-01T04:30:00Z',
    email: 'anita@example.invalid',
    phone: '+91 90000 10001',
  ),
  LeadItem(
    id: 'preview-lead-nova',
    companyName: 'Nova Traders',
    contactName: 'Priya Nair',
    status: 'qualified',
    source: 'Preview',
    notes: 'Qualified after an initial product discussion.',
    createdBy: 'preview',
    createdAt: '2026-12-02T05:00:00Z',
    updatedAt: '2026-12-02T05:00:00Z',
    email: 'priya@example.invalid',
    phone: '+91 90000 10002',
  ),
];

class _LeadFilterSelection {
  const _LeadFilterSelection({required this.status, required this.owner});

  final String status;
  final String owner;
}

class _LeadTableHeader extends StatelessWidget {
  const _LeadTableHeader();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: FtTheme.emeraldSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            _LeadTableCell(width: 142, text: 'Lead Name', heading: true),
            _LeadTableCell(width: 150, text: 'Company', heading: true),
            _LeadTableCell(width: 140, text: 'Location', heading: true),
            _LeadTableCell(width: 116, text: 'Status', heading: true),
            _LeadTableCell(width: 142, text: 'Owner', heading: true),
            SizedBox(width: 28),
          ],
        ),
      );
}

class _LeadTableRow extends StatelessWidget {
  const _LeadTableRow({
    required this.lead,
    required this.location,
    required this.owner,
    required this.preview,
    required this.onOpen,
    required this.onDetails,
    required this.onFollowUp,
  });

  final LeadItem lead;
  final String location;
  final String owner;
  final bool preview;
  final VoidCallback onOpen;
  final VoidCallback onDetails;
  final VoidCallback? onFollowUp;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: _leadTableWidth,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: FtTheme.border),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  flex: 142,
                  child: InkWell(
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        lead.contactName.isEmpty ? '—' : lead.contactName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 150,
                  child: InkWell(
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      child: Text(
                        lead.companyName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 140,
                  child: InkWell(
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      child: Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 116,
                  child: _LeadStatusChip(status: lead.status),
                ),
                Expanded(
                  flex: 142,
                  child: InkWell(
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      child: Text(
                        owner,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 28,
                  child: PopupMenuButton<String>(
                    tooltip: 'Lead actions',
                    padding: EdgeInsets.zero,
                    onSelected: (action) {
                      if (action == 'details') onDetails();
                      if (action == 'follow_up') onFollowUp?.call();
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'details',
                        child: Text('View details'),
                      ),
                      if (!preview && onFollowUp != null)
                        const PopupMenuItem(
                          value: 'follow_up',
                          child: Text('Add follow-up'),
                        ),
                    ],
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _LeadTableCell extends StatelessWidget {
  const _LeadTableCell({
    required this.width,
    required this.text,
    this.heading = false,
  });

  final double width;
  final String text;
  final bool heading;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: heading ? FtTheme.navy : FtTheme.slate900,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
}

String _leadStatusLabel(String status) => switch (status.toLowerCase()) {
      'contacted' || 'qualified' => 'In Progress',
      'won' || 'converted' => 'Converted',
      _ => _title(status),
    };

String _escapeCsv(String value) => '"${value.replaceAll('"', '""')}"';

List<LeadItem> filterLeads(
  Iterable<LeadItem> leads, {
  required String query,
  required String status,
}) {
  final normalizedQuery = query.trim().toLowerCase();
  final normalizedStatus = status.toLowerCase();
  return leads.where((lead) {
    final leadStatus = lead.status.toLowerCase();
    final matchesStatus = switch (normalizedStatus) {
      'all' => true,
      'in_progress' => leadStatus == 'contacted' || leadStatus == 'qualified',
      'converted' => leadStatus == 'won' || leadStatus == 'converted',
      _ => leadStatus == normalizedStatus,
    };
    if (!matchesStatus) {
      return false;
    }
    if (normalizedQuery.isEmpty) return true;
    return '${lead.companyName} ${lead.contactName} ${lead.email ?? ''} '
            '${lead.phone ?? ''} ${lead.status} ${lead.source} ${lead.notes}'
        .toLowerCase()
        .contains(normalizedQuery);
  }).toList();
}

String _title(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

String _formatDate(String value) {
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return value;
  final local = date.toIso8601String();
  return '${local.substring(0, 10)} ${local.substring(11, 16)}';
}
