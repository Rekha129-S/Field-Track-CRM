import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../home/app_shell.dart';
import 'fieldtrack_action_button.dart';
import 'lists_pages.dart';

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

  Future<void> _emailLead(String? email) async {
    final address = email?.trim() ?? '';
    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No email address is saved for this lead.')),
      );
      return;
    }
    final opened = await launchUrl(
      Uri(scheme: 'mailto', path: address),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open an email app.')),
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
        label: 'All',
      ),
      (
        id: 'new',
        label: 'New',
      ),
      (
        id: 'in_progress',
        label: 'In Progress',
      ),
      (
        id: 'converted',
        label: 'Converted',
      ),
    ];

    return Scaffold(
      backgroundColor: FtTheme.page,
      appBar: AppBar(
        toolbarHeight: 72,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: FtTheme.slate900,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: FtAppIcon(
            Icons.arrow_back_rounded,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        titleSpacing: 18,
        scrolledUnderElevation: 0,
        title: const FtBrandLockup(),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const NotificationsPage(),
              ),
            ),
            icon: const _LeadNotificationIcon(),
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Row(
              children: [
                const FtIconSurface(
                  icon: Icons.insights_rounded,
                  size: 44,
                  iconSize: 23,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Leads',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.w800,
                              fontSize: 24,
                              letterSpacing: -0.4,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Manage and track your leads efficiently',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
            child: FtSegmentedControl<String>(
              value: _statusFilter,
              compact: true,
              items: [
                for (final filter in statusFilters)
                  FtSegment(
                    value: filter.id,
                    label: '${filter.label} · ${statusCounts[filter.id] ?? 0}',
                    icon: _statusFilterIcon(filter.id),
                  ),
              ],
              onChanged: (value) => setState(() {
                _statusFilter = value;
                _advancedStatus = 'all';
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: FtSearchField(
                    controller: _search,
                    hintText: 'Search leads by name, company...',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                _LeadToolbarButton(
                  tooltip: 'Filter leads',
                  icon: Icons.filter_alt_outlined,
                  onPressed: _showFilters,
                ),
                const SizedBox(width: 8),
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
                  child: const _LeadToolbarButton(
                    tooltip: 'Sort or export leads',
                    icon: Icons.tune_rounded,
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
                  icon: const FtAppIcon(Icons.filter_alt_off_rounded, size: 18),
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
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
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
                          onEmail: () => _emailLead(lead.email),
                        ),
                      ),
                    )
                  else ...[
                    Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Lead details · swipe horizontally',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: _leadTableWidth,
                        child: FtCard(
                          padding: EdgeInsets.zero,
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
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FieldTrackActionButton(
        label: 'Add Lead',
        onPressed: _createLead,
      ),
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
      backgroundColor: FtTheme.page,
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
        icon: const FtAppIcon(Icons.add_comment_rounded),
        label: const Text('Follow-up'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          FtHeroCard(
            eyebrow: 'Lead',
            title: _lead.companyName,
            subtitle: _lead.contactName.isEmpty
                ? 'Contact not set'
                : _lead.contactName,
            trailing: CircleAvatar(
              radius: 24,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              child: Text(
                _initials(_lead.companyName),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ),
            child: Row(
              children: [
                _LeadStatusChip(status: _lead.status),
                const SizedBox(width: 8),
                if (_lead.source.isNotEmpty)
                  FtBadge(
                    label: _lead.source,
                    tone: FtBadgeTone.neutral,
                    icon: Icons.source_outlined,
                    dense: true,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FtInfoTile(
            icon: Icons.person_outline_rounded,
            title: _lead.contactName.isEmpty ? 'Not set' : _lead.contactName,
            subtitle: 'Contact',
          ),
          const SizedBox(height: 8),
          FtInfoTile(
            icon: Icons.mail_outline_rounded,
            title: _lead.email ?? 'Not set',
            subtitle: 'Email',
          ),
          const SizedBox(height: 8),
          FtInfoTile(
            icon: Icons.phone_outlined,
            title: _lead.phone ?? 'Not set',
            subtitle: 'Phone',
          ),
          const SizedBox(height: 8),
          FtInfoTile(
            icon: Icons.source_outlined,
            title: _lead.source.isEmpty ? 'Not set' : _lead.source,
            subtitle: 'Source',
          ),
          const SizedBox(height: 8),
          FtInfoTile(
            icon: Icons.person_pin_circle_outlined,
            title: _employeeName(_lead.assignedTo),
            subtitle: 'Assigned to',
          ),
          if (_lead.nextFollowUpAt != null) ...[
            const SizedBox(height: 8),
            FtInfoTile(
              icon: Icons.event_available_outlined,
              title: _formatDate(_lead.nextFollowUpAt!),
              subtitle: 'Next follow-up',
            ),
          ],
          if (_lead.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            FtSectionCard(
              title: 'Notes',
              icon: Icons.notes_rounded,
              child: Text(
                _lead.notes,
                style: const TextStyle(height: 1.45),
              ),
            ),
          ],
          const SizedBox(height: 12),
          FtSectionCard(
            title: 'Manage lead',
            icon: Icons.tune_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                icon: const FtAppIcon(Icons.refresh_rounded),
              ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) _ErrorCard(message: _error!),
          if (!_loading && _error == null && _followUps.isEmpty)
            const FtEmptyState(
              icon: Icons.history_rounded,
              title: 'No follow-ups recorded yet.',
            ),
          ..._followUps.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FtCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FtIconSurface(
                      icon: Icons.history_rounded,
                      size: 38,
                      iconSize: 19,
                      radius: 12,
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
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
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

  Widget _statusField() => DropdownButtonFormField<String>(
        initialValue: _status,
        decoration: const InputDecoration(
          prefixIcon: FtAppIcon(Icons.flag_outlined),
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
      );

  Widget _fieldLabel(String label) => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 6),
        child: Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FtTheme.page,
      appBar: AppBar(
        toolbarHeight: 62,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: FtTheme.navy,
        scrolledUnderElevation: 0,
        title: Text(
          'Create Lead',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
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
            const FtHeroCard(
              eyebrow: 'New lead',
              title: 'Add a New Lead',
              subtitle: 'Capture a business opportunity and track it in CRM.',
              trailing: FtIconSurface(
                icon: Icons.person_add_alt_1_rounded,
                size: 48,
                iconSize: 24,
                color: Colors.white,
                background: Color(0x33FFFFFF),
              ),
            ),
            const SizedBox(height: 14),
            FtSectionCard(
              title: 'Client Information',
              icon: Icons.business_center_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Company / Client Name *'),
                  TextFormField(
                    controller: _company,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'Enter company or client name',
                      prefixIcon: FtAppIcon(Icons.business_outlined),
                    ),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                            ? 'Enter a company or client name'
                            : null,
                  ),
                  const SizedBox(height: 14),
                  _fieldLabel('Contact Person'),
                  TextFormField(
                    controller: _contact,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'Enter contact name',
                      prefixIcon: FtAppIcon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const FtFieldLabel(text: 'Phone'),
                            TextFormField(
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                hintText: 'Enter phone number',
                                hintStyle: TextStyle(fontSize: 12),
                                prefixIcon: FtAppIcon(Icons.phone_outlined),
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
                            const FtFieldLabel(text: 'Email'),
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                hintText: 'Enter email address',
                                hintStyle: TextStyle(fontSize: 12),
                                prefixIcon:
                                    FtAppIcon(Icons.mail_outline_rounded),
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
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FtSectionCard(
              title: 'Lead Details',
              icon: Icons.track_changes_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FtFieldLabel(text: 'Lead Source'),
                  TextFormField(
                    controller: _source,
                    decoration: const InputDecoration(
                      hintText: 'Enter lead source',
                      prefixIcon: FtAppIcon(Icons.campaign_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (widget.canAssign)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FtFieldLabel(text: 'Status'),
                              _statusField(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FtFieldLabel(text: 'Assign to'),
                              DropdownButtonFormField<String>(
                                initialValue: _assignedTo,
                                decoration: const InputDecoration(
                                  prefixIcon: FtAppIcon(
                                    Icons.assignment_ind_outlined,
                                  ),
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
                          ),
                        ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FtFieldLabel(text: 'Status'),
                        _statusField(),
                      ],
                    ),
                  const SizedBox(height: 14),
                  const FtFieldLabel(text: 'Notes'),
                  TextFormField(
                    controller: _notes,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      hintText: 'Add brief notes about the lead (optional)',
                      alignLabelWithHint: true,
                      prefixIcon: FtAppIcon(Icons.notes_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Color(0x1517233A),
                blurRadius: 12,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const FtAppIcon(Icons.save_rounded),
            label: Text(_saving ? 'Saving…' : 'Save Lead'),
          ),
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
      backgroundColor: FtTheme.page,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: FtTheme.navy,
        scrolledUnderElevation: 0,
        title: const Text('Add follow-up'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FtSectionCard(
              title: 'Follow-up details',
              icon: Icons.history_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FtFieldLabel(text: 'Activity'),
                  DropdownButtonFormField<String>(
                    initialValue: _activityType,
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
                  const SizedBox(height: 14),
                  const FtFieldLabel(text: 'Outcome / notes', required: true),
                  TextFormField(
                    controller: _notes,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText: 'Describe the outcome of this follow-up',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                            ? 'Add follow-up notes'
                            : null,
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const FtAppIcon(Icons.event_available_rounded),
                    label: Text(
                      _nextFollowUp == null
                          ? 'Schedule next follow-up'
                          : 'Next: ${_formatDate(_nextFollowUp!.toIso8601String())}',
                    ),
                  ),
                  if (_nextFollowUp != null) ...[
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () => setState(() => _nextFollowUp = null),
                      child: const Text('Clear reminder'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const FtAppIcon(Icons.save_rounded),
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
        child: FtAppIcon(icon, color: FtTheme.emeraldDark),
      );
}

class _LeadStatusFilterCard extends StatelessWidget {
  const _LeadStatusFilterCard({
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
  Widget build(BuildContext context) => ChoiceChip(
        selected: selected,
        onSelected: (_) => onTap(),
        label: Text('$label ($count)'),
        labelStyle: TextStyle(
          color: selected ? Colors.white : const Color(0xFF101A35),
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
        selectedColor: FtTheme.emerald,
        backgroundColor: Theme.of(context).colorScheme.surface,
        side: BorderSide(
          color: selected ? FtTheme.emerald : const Color(0xFFE1E8F2),
        ),
        shape: const StadiumBorder(),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
        elevation: selected ? 2 : 0,
        shadowColor: const Color(0x332563EB),
      );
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
    required this.onEmail,
  });

  final LeadItem lead;
  final String location;
  final bool allowContact;
  final VoidCallback onOpen;
  final VoidCallback? onFollowUp;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;
  final VoidCallback onEmail;

  @override
  Widget build(BuildContext context) {
    final contact = lead.contactName.trim();
    final hasLocation = location != 'Not recorded';
    final phoneAvailable =
        allowContact && lead.phone?.trim().isNotEmpty == true;
    final dateValue = lead.nextFollowUpAt ?? lead.updatedAt;
    final dateLabel =
        lead.nextFollowUpAt == null ? 'Updated' : 'Next follow-up';
    final emailAvailable =
        allowContact && lead.email?.trim().isNotEmpty == true;

    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 2,
      shadowColor: const Color(0x142B4C7E),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE7EDF6)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const FtAppIcon(
                  Icons.business_rounded,
                  color: const Color(0xFF007BFF),
                  size: 29,
                ),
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
                              color: Color(0xFF111A31),
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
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
                            icon: FtAppIcon(
                              Icons.more_vert_rounded,
                              color: Theme.of(context).colorScheme.onSurface,
                              size: 21,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 9,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _LeadInlineInfo(
                          icon: Icons.person_outline_rounded,
                          text: contact.isEmpty
                              ? 'Contact not recorded'
                              : contact,
                        ),
                        if (hasLocation)
                          _LeadInlineInfo(
                            icon: Icons.location_on_outlined,
                            text: location,
                          ),
                      ],
                    ),
                    if (lead.source.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          FtAppIcon(
                            Icons.work_outline_rounded,
                            color: Theme.of(context).colorScheme.onSurface,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Source:',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F1FF),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                lead.source.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: FtTheme.emeraldDark,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        FtAppIcon(
                          Icons.calendar_today_outlined,
                          size: 14,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            '$dateLabel: ${_formatDate(dateValue)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        _LeadContactButton(
                          label: 'Call',
                          icon: Icons.call_rounded,
                          color: const Color(0xFF007BFF),
                          enabled: phoneAvailable,
                          onPressed: onCall,
                        ),
                        const SizedBox(width: 4),
                        _LeadContactButton(
                          label: 'WhatsApp',
                          icon: Icons.chat_rounded,
                          color: const Color(0xFF16A34A),
                          enabled: phoneAvailable,
                          onPressed: onWhatsApp,
                        ),
                        const SizedBox(width: 4),
                        _LeadContactButton(
                          label: 'Email',
                          icon: Icons.mail_outline_rounded,
                          color: const Color(0xFF007BFF),
                          enabled: emailAvailable,
                          disabledHint: 'no email address',
                          onPressed: onEmail,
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
    this.disabledHint = 'no phone number',
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback onPressed;
  final String disabledHint;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 34,
        height: 34,
        child: IconButton(
          tooltip: enabled ? label : '$label unavailable: $disabledHint',
          onPressed: enabled ? onPressed : null,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            foregroundColor: color,
            backgroundColor: Theme.of(context).colorScheme.surface,
            side:
                BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          icon: FtAppIcon(icon, size: 19),
        ),
      );
}

class _LeadInlineInfo extends StatelessWidget {
  const _LeadInlineInfo({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FtAppIcon(icon, size: 16, color: FtTheme.navy),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.52,
            ),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF263652),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
}

class _LeadToolbarButton extends StatelessWidget {
  const _LeadToolbarButton({
    required this.tooltip,
    required this.icon,
    this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE0E8F4)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x102B4C7E),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: FtAppIcon(icon,
                  color: Theme.of(context).colorScheme.onSurface, size: 24),
            ),
          ),
        ),
      );
}

class _LeadNotificationIcon extends StatelessWidget {
  const _LeadNotificationIcon();

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          const FtAppIcon(Icons.notifications_none_rounded),
          Positioned(
            right: -1,
            top: 0,
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFFE11D48),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      );
}

class _LeadsHeaderWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height * 0.76)
      ..cubicTo(
        size.width * 0.22,
        size.height * 0.76,
        size.width * 0.31,
        size.height * 0.96,
        size.width * 0.51,
        size.height * 0.88,
      )
      ..cubicTo(
        size.width * 0.70,
        size.height * 0.81,
        size.width * 0.83,
        size.height * 0.61,
        size.width,
        size.height * 0.70,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant _LeadsHeaderWaveClipper oldClipper) => false;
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
            FtAppIcon(icon, size: 19, color: FtTheme.slate700),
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
            const FtAppIcon(Icons.error_outline_rounded,
                color: Color(0xFFB91C1C)),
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
  const _EmptyLeadsState({required this.hasSearch});

  final bool hasSearch;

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
                    icon: const FtAppIcon(Icons.more_vert_rounded, size: 20),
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

IconData _statusFilterIcon(String status) => switch (status) {
      'all' => Icons.list_alt_rounded,
      'new' => Icons.fiber_new_rounded,
      'in_progress' => Icons.schedule_rounded,
      'converted' => Icons.check_circle_outline_rounded,
      _ => Icons.circle_outlined,
    };

String _initials(String value) {
  final parts = value
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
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
