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
  const HrmPage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) => _ModuleHubPage(
        title: 'HRM',
        subtitle: 'Your attendance, leave and payslips in one place.',
        onOpenProfile: onOpenProfile,
        sections: [
          _HubSection(
            title: 'Attendance',
            detail: 'Your daily times and attendance records',
            icon: Icons.calendar_month_outlined,
            page: EmployeeAttendancePage(onOpenProfile: onOpenProfile),
          ),
          _HubSection(
            title: 'Leave',
            detail: 'Requests and available balance information',
            icon: Icons.beach_access_outlined,
            page: LeavePage(onOpenProfile: onOpenProfile),
          ),
          _HubSection(
            title: 'Payslips',
            detail: 'Download your monthly payslips',
            icon: Icons.receipt_long_outlined,
            page: PayslipsPage(onOpenProfile: onOpenProfile),
          ),
        ],
      );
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
        backgroundColor: FtTheme.slate50,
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
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FtCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: FtTheme.slate700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (var index = 0; index < sections.length; index++) ...[
                    if (index > 0) const SizedBox(height: 10),
                    _HubSectionTile(section: sections[index]),
                  ],
                ],
              ),
            ),
          ],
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
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => section.page),
          ),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FtTheme.border),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: FtTheme.emeraldSoft,
                  foregroundColor: FtTheme.emeraldDark,
                  child: Icon(section.icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.title,
                        style: const TextStyle(
                          color: FtTheme.slate900,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        section.detail,
                        style: const TextStyle(
                          color: FtTheme.slate700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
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
  static const _stages = [
    (id: 'prospecting', label: 'Prospecting'),
    (id: 'proposal', label: 'Proposal'),
    (id: 'negotiation', label: 'Negotiation'),
    (id: 'won', label: 'Won'),
    (id: 'lost', label: 'Lost'),
  ];

  final _search = TextEditingController();
  final List<_DealPreview> _deals = _dealReportStore;
  String _selectedStage = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _addDeal() async {
    final deal = await showDialog<_DealPreview>(
      context: context,
      builder: (context) => const _DealEditorDialog(),
    );
    if (deal == null || !mounted) return;
    setState(() => _deals.insert(0, deal));
  }

  Future<void> _showDeal(_DealPreview deal) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(deal.name),
        content: Column(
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
            const SizedBox(height: 8),
            Text(
              'Value · ₹${deal.value.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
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
    }).toList();
    final previewOnly = _deals.every((deal) => deal.preview);
    final wonCount = _deals.where((deal) => deal.stage == 'won').length;
    final inProgressCount = _deals
        .where((deal) =>
            ['prospecting', 'proposal', 'negotiation'].contains(deal.stage))
        .length;
    final lostCount = _deals.where((deal) => deal.stage == 'lost').length;
    final totalValue = _deals.fold<double>(0, (sum, deal) => sum + deal.value);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF10214A),
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Deals & Pipeline',
              style: TextStyle(
                color: Color(0xFF10214A),
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              'Track your deals and close more business',
              style: TextStyle(
                color: Color(0xFF60708E),
                fontSize: 11,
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
              selectedIndex: 3,
              onDestinationSelected: (index) {
                if (index == 3) return;
                if (widget.onNavigate != null) {
                  widget.onNavigate!(index);
                } else if (index == 0) {
                  Navigator.of(context).maybePop();
                }
              },
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: SizedBox(
        width: 190,
        child: FloatingActionButton.extended(
          onPressed: _addDeal,
          backgroundColor: const Color(0xFF1454D1),
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'Add Deal',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 100),
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE1E7F2)),
                ),
                child: Row(
                  children: [
                    _PipelineMetric(
                        'Total', '${_deals.length}', const Color(0xFF1454D1)),
                    _PipelineMetric(
                        'Won', '$wonCount', const Color(0xFF12A478)),
                    _PipelineMetric('In Progress', '$inProgressCount',
                        const Color(0xFFF97316)),
                    _PipelineMetric(
                        'Lost', '$lostCount', const Color(0xFFE11D48)),
                    _PipelineMetric(
                      'Value',
                      '₹${(totalValue / 100000).toStringAsFixed(1)}L',
                      const Color(0xFF7C3AED),
                    ),
                  ],
                ),
              ),
              if (previewOnly) const SizedBox.shrink(),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final filter in const [
                    (id: 'all', label: 'All Deals'),
                    (id: 'won', label: 'Won'),
                    (id: 'in_progress', label: 'In Progress'),
                    (id: 'lost', label: 'Lost'),
                  ])
                    ChoiceChip(
                      label: Text(filter.label),
                      selected: _selectedStage == filter.id,
                      selectedColor: const Color(0xFF1454D1),
                      labelStyle: TextStyle(
                        color: _selectedStage == filter.id
                            ? Colors.white
                            : const Color(0xFF263B66),
                        fontWeight: FontWeight.w800,
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedStage = filter.id),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search deals...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Filter deals',
                    onPressed: () {
                      setState(() => _selectedStage =
                          _selectedStage == 'all' ? 'in_progress' : 'all');
                    },
                    icon: const Icon(
                      Icons.filter_alt_rounded,
                      color: Color(0xFF1454D1),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final deal in filtered)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFD9E3F2)),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _showDeal(deal),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                      child: Row(
                        children: [
                          _DealIcon(deal.stage),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  deal.company,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF10214A),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  deal.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF60708E),
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.location_on_outlined,
                                      size: 13,
                                      color: Color(0xFF60708E),
                                    ),
                                    const SizedBox(width: 3),
                                    Expanded(
                                      child: Text(
                                        deal.location,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF60708E),
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                if (deal.stage == 'won')
                                  Container(
                                    height: 3,
                                    width: 150,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF12A478),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  )
                                else
                                  Container(
                                    height: 3,
                                    width: 150,
                                    decoration: BoxDecoration(
                                      color: deal.stage == 'lost'
                                          ? const Color(0xFFE11D48)
                                          : const Color(0xFF1454D1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _DealStatusChip(deal.stage),
                              const SizedBox(height: 8),
                              Text(
                                '₹${deal.value.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (match) => '${match[1]},')}',
                                style: const TextStyle(
                                  color: Color(0xFF10214A),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                deal.stage == 'won'
                                    ? 'Closed on ${deal.expectedClose}'
                                    : deal.stage == 'lost'
                                        ? deal.nextStep
                                        : deal.nextStep,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  color: Color(0xFF60708E),
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFF10214A),
                            size: 22,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (filtered.isEmpty)
                const FtCard(
                  child: Text(
                    'No deals match this stage or search.',
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PipelineMetric extends StatelessWidget {
  const _PipelineMetric(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
}

class _DealIcon extends StatelessWidget {
  const _DealIcon(this.stage);

  final String stage;

  @override
  Widget build(BuildContext context) {
    final isWon = stage == 'won';
    final isLost = stage == 'lost';
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: isWon
            ? const Color(0xFFE8F7F1)
            : isLost
                ? const Color(0xFFF2EAFE)
                : const Color(0xFFFFEEE3),
        shape: BoxShape.circle,
      ),
      child: Icon(
        isWon
            ? Icons.emoji_events_rounded
            : isLost
                ? Icons.all_inclusive_rounded
                : Icons.insert_chart_rounded,
        color: isWon
            ? const Color(0xFF12A478)
            : isLost
                ? const Color(0xFF9333EA)
                : const Color(0xFFF97316),
        size: 32,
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
            : const Color(0xFF1454D1);
    final background = isWon
        ? const Color(0xFFE8F7F1)
        : isLost
            ? const Color(0xFFFFE8EC)
            : const Color(0xFFE8F0FF);
    final icon = isWon
        ? Icons.emoji_events_rounded
        : isLost
            ? Icons.cancel_rounded
            : Icons.schedule_rounded;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _DealEditorDialog extends StatefulWidget {
  const _DealEditorDialog();

  @override
  State<_DealEditorDialog> createState() => _DealEditorDialogState();
}

class _DealEditorDialogState extends State<_DealEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _company = TextEditingController();
  final _value = TextEditingController();
  String _stage = 'prospecting';

  @override
  void dispose() {
    _name.dispose();
    _company.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add preview deal'),
        content: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FtStatusChip(label: 'LOCAL ONLY · NOT SAVED', ok: false),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Deal name'),
                  validator: _required,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _company,
                  decoration: const InputDecoration(labelText: 'Company'),
                  validator: _required,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _value,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Deal value (₹)',
                  ),
                  validator: (value) {
                    final amount = double.tryParse(value?.trim() ?? '');
                    return amount == null || !amount.isFinite || amount < 0
                        ? 'Enter a valid value'
                        : null;
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _stage,
                  decoration: const InputDecoration(labelText: 'Stage'),
                  items: _DealsPageState._stages
                      .map(
                        (stage) => DropdownMenuItem(
                          value: stage.id,
                          child: Text(stage.label),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _stage = value);
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              Navigator.of(context).pop(
                _DealPreview(
                  name: _name.text.trim(),
                  company: _company.text.trim(),
                  stage: _stage,
                  value: double.parse(_value.text.trim()),
                  owner: 'You',
                  expectedClose: 'Not set',
                  nextStep: 'Add a next step',
                  preview: true,
                ),
              );
            },
            child: const Text('Add locally'),
          ),
        ],
      );

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;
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
    owner: 'You',
    expectedClose: '28 Nov 2026',
    nextStep: 'Deal closed',
    location: 'Bengaluru, Karnataka',
  ),
  _DealPreview(
    name: 'Enterprise Solution',
    company: 'GrowthCorp Ltd',
    stage: 'proposal',
    value: 160000,
    owner: 'You',
    expectedClose: '30 Nov 2026',
    nextStep: 'Next follow-up',
    location: 'Mumbai, Maharashtra',
  ),
  _DealPreview(
    name: 'Cloud Services',
    company: 'Nova Enterprises',
    stage: 'lost',
    value: 95000,
    owner: 'You',
    expectedClose: '28 Nov 2026',
    nextStep: 'Reason: Budget constraints',
  ),
];

final List<_DealPreview> _dealReportStore = List.of(_dealPreviews);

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
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B4DB3),
        foregroundColor: Colors.white,
        title: const _HrmBrandTitle(),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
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
              color: const Color(0xFFFFF7E6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFE2A8)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded, color: Color(0xFF9A6700)),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Preview examples only. Payroll data is not connected to this account.',
                    style: TextStyle(
                      color: Color(0xFF785500),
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
                      selectedColor: const Color(0xFF0B4DB3),
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        color: _selectedYear == year
                            ? Colors.white
                            : const Color(0xFF10214A),
                        fontWeight: FontWeight.w800,
                      ),
                      side: BorderSide(
                        color: _selectedYear == year
                            ? const Color(0xFF0B4DB3)
                            : const Color(0xFFDCE6FB),
                      ),
                      onSelected: (_) => setState(() => _selectedYear = year),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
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
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE6EEFF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              children: [
                Icon(Icons.lock_outline_rounded, color: Color(0xFF1454D1)),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Payroll files are private. Connected payslips will be available here when your HR team enables payroll data.',
                    style: TextStyle(
                      color: Color(0xFF243B69),
                      fontSize: 12,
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
          color: Colors.white,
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
                            child: const Text(
                              '★ Latest · Preview',
                              style: TextStyle(
                                color: Color(0xFF15803D),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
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
                        const Text(
                          'Salary month · Preview only',
                          style: TextStyle(
                            color: Color(0xFF60708E),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _payslipCurrency(payslip.netSalary),
                    style: const TextStyle(
                      color: Color(0xFF10214A),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: Color(0xFF1454D1),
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
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF16A34A),
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Preview',
                    style: TextStyle(
                      color: Color(0xFF15803D),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: downloading ? null : onDownload,
                  icon: downloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_rounded, size: 17),
                  label: Text(downloading ? 'Preparing…' : 'Download'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1454D1),
                    side: const BorderSide(color: Color(0xFFB8CCF7)),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ),
            Theme(
              data: Theme.of(context).copyWith(
                dividerColor: const Color(0xFFE3EAF8),
                colorScheme: Theme.of(context).colorScheme.copyWith(
                      primary: const Color(0xFF1454D1),
                    ),
              ),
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
                    strong ? const Color(0xFF0B4DB3) : const Color(0xFF10214A),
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
          color: Colors.white,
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
              child: Icon(icon, color: const Color(0xFF0B4DB3), size: 28),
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
