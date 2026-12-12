import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

import 'create_flows.dart';
import 'crm_hrm_pages.dart' show DealReportRecord, getDealReportRecords;
import 'lists_pages.dart' show WorkReportsPage;

const _reportBlue = Color(0xFF1768F2);
const _reportInk = FtTheme.navy;
const _reportMuted = FtTheme.slate700;

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  _ReportData? _data;
  _ReportRange _range = _ReportRange.lastDays(15);
  String? _error;
  bool _loading = true;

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
    final loaded = await _loadReportData();
    if (!mounted) return;
    setState(() {
      _data = loaded;
      _error = loaded.errors.isEmpty ? null : loaded.errors.join('\n');
      _loading = false;
    });
  }

  Future<void> _openRange() async {
    final value = await _chooseReportRange(context, _range);
    if (value != null && mounted) setState(() => _range = value);
  }

  Future<void> _openWorkReports(String action) async {
    if (action == 'create') {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const CreateReportPage()),
      );
    } else {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const WorkReportsPage()),
      );
    }
  }

  Future<void> _downloadOverview() async {
    final data = _data;
    if (data == null) return;
    final leads = _leadsForRange(data.leads, _range);
    final visits = _visitsForRange(data.visits, _range);
    final deals = _dealsForRange(data.deals, _range);
    final rows = [
      ['Report', 'Overview'],
      ['Date range', _range.label],
      ['Leads', '${leads.length}'],
      ['Deals (preview)', '${deals.length}'],
      ['Visits', '${visits.length}'],
      ['Deal value (preview)', _currency(_dealValue(deals))],
    ];
    await _saveCsv(context, 'fieldtrack-overview-report', rows);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final leads =
        data == null ? <LeadItem>[] : _leadsForRange(data.leads, _range);
    final visits =
        data == null ? <VisitItem>[] : _visitsForRange(data.visits, _range);
    final deals = data == null
        ? <DealReportRecord>[]
        : _dealsForRange(data.deals, _range);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Colors.black,
        iconTheme: const IconThemeData(color: FtTheme.emeraldDark),
        elevation: 0,
        surfaceTintColor: Colors.white,
        toolbarHeight: 68,
        titleSpacing: 8,
        leading: IconButton(
          tooltip: 'Back to dashboard',
          onPressed: () {
            Navigator.of(context).maybePop();
          },
          icon: const FtAppIcon(Icons.arrow_back_rounded, color: Colors.black),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reports',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              'Track your performance across leads, deals and visits',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color(0xFF344A77),
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFDCE4F0)),
            ),
            child: IconButton(
              tooltip: 'Download overview',
              onPressed: _loading ? null : _downloadOverview,
              icon: const FtAppIcon(
                Icons.download_rounded,
                color: Color(0xFF1768F2),
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More report actions',
            onSelected: (action) {
              if (action == 'profile') {
                widget.onOpenProfile?.call();
              } else {
                _openWorkReports(action);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'create',
                child: ListTile(
                  leading: FtAppIcon(Icons.add_chart_rounded),
                  title: Text('Create Report'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'saved',
                child: ListTile(
                  leading: FtAppIcon(Icons.folder_open_rounded),
                  title: Text('Saved Reports'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              if (widget.onOpenProfile != null)
                const PopupMenuItem(
                  value: 'profile',
                  child: ListTile(
                    leading: FtAppIcon(Icons.person_outline_rounded),
                    title: Text('Profile'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                children: [
                  const SizedBox(height: 4),
                  _ReportNavBar(
                    selected: 'Overview',
                    onSelect: (tab) =>
                        _openReport(context, tab, widget.onOpenProfile),
                  ),
                  const SizedBox(height: 10),
                  _DateRangeControl(
                    range: _range,
                    onTap: _openRange,
                    showFilterButton: false,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    _ReportNotice(message: _error!, isError: true),
                  ],
                  const SizedBox(height: 10),
                  _OverviewMetricGrid(
                    leads: leads,
                    deals: deals,
                    visits: visits,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _OverviewTrendCard(
                          range: _range,
                          leads: leads,
                          deals: deals,
                          visits: visits,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _OverviewTopResults(
                          deals: deals,
                          onViewDetails: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => DealsReportPage(
                                onOpenProfile: widget.onOpenProfile,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _OverviewVisitSummary(visits: visits)),
                      const SizedBox(width: 10),
                      Expanded(child: _OverviewDealsByStage(deals: deals)),
                    ],
                  ),
                  if (deals.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const _ReportNotice(
                      message:
                          'Deal figures are preview records and are not saved to Supabase.',
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

Future<void> _openReport(
  BuildContext context,
  String tab,
  VoidCallback? onOpenProfile,
) async {
  final page = switch (tab) {
    'Leads' => LeadsReportPage(onOpenProfile: onOpenProfile),
    'Deals' => DealsReportPage(onOpenProfile: onOpenProfile),
    'Visits' => VisitsReportPage(onOpenProfile: onOpenProfile),
    _ => null,
  };
  if (page == null) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => page),
  );
}

class _ReportData {
  const _ReportData({
    required this.leads,
    required this.visits,
    required this.deals,
    required this.errors,
  });

  final List<LeadItem> leads;
  final List<VisitItem> visits;
  final List<DealReportRecord> deals;
  final List<String> errors;
}

Future<_ReportData> _loadReportData() async {
  final leadsResult = await LeadsRepository().list();
  final visitsResult = await VisitsRepository().listMine(limit: 1000);
  var leads = <LeadItem>[];
  var visits = <VisitItem>[];
  final errors = <String>[];
  leadsResult.when(
    ok: (value) => leads = value,
    err: errors.add,
  );
  visitsResult.when(
    ok: (value) => visits = value,
    err: errors.add,
  );
  return _ReportData(
    leads: leads,
    visits: visits,
    deals: getDealReportRecords(),
    errors: errors,
  );
}

class _ReportRange {
  const _ReportRange({
    required this.start,
    required this.end,
    required this.label,
  });

  final DateTime start;
  final DateTime end;
  final String label;

  factory _ReportRange.lastDays(int days) {
    final today = DateTime.now();
    final end = DateTime(today.year, today.month, today.day);
    return _ReportRange(
      start: end.subtract(Duration(days: days - 1)),
      end: end,
      label: days == 7 ? 'Last Week' : 'Last $days Days',
    );
  }

  factory _ReportRange.custom(DateTimeRange range) => _ReportRange(
        start: DateTime(range.start.year, range.start.month, range.start.day),
        end: DateTime(range.end.year, range.end.month, range.end.day),
        label: 'Custom Range',
      );

  int get days => end.difference(start).inDays + 1;

  _ReportRange get previous {
    final priorEnd = start.subtract(const Duration(days: 1));
    final priorStart = priorEnd.subtract(Duration(days: days - 1));
    return _ReportRange(
      start: priorStart,
      end: priorEnd,
      label: 'Previous Period',
    );
  }

  bool contains(DateTime? date) {
    if (date == null) return false;
    final local = date.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }
}

Future<_ReportRange?> _chooseReportRange(
  BuildContext context,
  _ReportRange current,
) async {
  final selection = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text(
              'Report date range',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          for (final option in const [
            ('7', 'Last Week'),
            ('15', 'Last 15 Days'),
            ('30', 'Last 30 Days'),
          ])
            ListTile(
              title: Text(option.$2),
              trailing: current.label ==
                      (option.$1 == '7'
                          ? 'Last Week'
                          : 'Last ${option.$1} Days')
                  ? const FtAppIcon(Icons.check_rounded, color: _reportBlue)
                  : null,
              onTap: () => Navigator.pop(context, option.$1),
            ),
          ListTile(
            leading: const FtAppIcon(Icons.date_range_rounded),
            title: const Text('Custom range'),
            onTap: () => Navigator.pop(context, 'custom'),
          ),
        ],
      ),
    ),
  );
  if (selection == null) return null;
  if (selection != 'custom') {
    return _ReportRange.lastDays(int.parse(selection));
  }
  if (!context.mounted) return null;
  final today = DateTime.now();
  final picked = await showDateRangePicker(
    context: context,
    firstDate: DateTime(today.year - 3),
    lastDate: DateTime(today.year, today.month, today.day),
    initialDateRange: DateTimeRange(start: current.start, end: current.end),
  );
  return picked == null ? null : _ReportRange.custom(picked);
}

class _ReportNavBar extends StatelessWidget {
  const _ReportNavBar({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final tab in const ['Overview', 'Leads', 'Deals', 'Visits'])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Material(
                  color: selected == tab
                      ? const Color(0xFF1680EE)
                      : const Color(0xFFF0F2F7),
                  borderRadius: BorderRadius.circular(24),
                  child: InkWell(
                    onTap: () => onSelect(tab),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      height: 30,
                      alignment: Alignment.center,
                      child: Text(
                        tab,
                        style: TextStyle(
                          color: selected == tab
                              ? Colors.white
                              : const Color(0xFF101A3A),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}

class _DateRangeControl extends StatelessWidget {
  const _DateRangeControl({
    required this.range,
    required this.onTap,
    this.showFilterButton = true,
    this.onFilterTap,
  });

  final _ReportRange range;
  final VoidCallback onTap;
  final bool showFilterButton;
  final VoidCallback? onFilterTap;

  @override
  Widget build(BuildContext context) {
    final control = Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C17365F),
                blurRadius: 7,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              const FtAppIcon(
                Icons.calendar_month_rounded,
                color: Color(0xFF101A3A),
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      range.label,
                      style: const TextStyle(
                        color: Color(0xFF101A3A),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_dateLabel(range.start)} – ${_dateLabel(range.end)}',
                      style: const TextStyle(
                        color: Color(0xFF344A77),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const FtAppIcon(
                Icons.keyboard_arrow_down_rounded,
                color: Color(0xFF101A3A),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
    if (!showFilterButton) return control;
    return Row(
      children: [
        Expanded(child: control),
        const SizedBox(width: 8),
        Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(FtTheme.controlRadius),
          child: InkWell(
            onTap: onFilterTap ?? onTap,
            borderRadius: BorderRadius.circular(FtTheme.controlRadius),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(FtTheme.controlRadius),
                border: Border.all(color: FtTheme.border),
              ),
              child: const FtAppIcon(
                Icons.filter_alt_outlined,
                size: 20,
                color: Color(0xFF1768F2),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewMetricGrid extends StatelessWidget {
  const _OverviewMetricGrid({
    required this.leads,
    required this.deals,
    required this.visits,
  });

  final List<LeadItem> leads;
  final List<DealReportRecord> deals;
  final List<VisitItem> visits;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _OverviewMetric(
        label: 'Leads',
        value: '${leads.length}',
        icon: Icons.people_alt_rounded,
        color: _reportBlue,
      ),
      _OverviewMetric(
        label: 'Deals',
        value: '${deals.length}',
        icon: Icons.handshake_rounded,
        color: FtTheme.violet,
      ),
      _OverviewMetric(
        label: 'Visits',
        value: '${visits.length}',
        icon: Icons.location_on_rounded,
        color: const Color(0xFFF6AE27),
      ),
      _OverviewMetric(
        label: 'Deal Value',
        value: _currency(_dealValue(deals)),
        icon: Icons.currency_rupee_rounded,
        color: const Color(0xFFF6AE27),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 8.0;
        final columns = constraints.maxWidth >= 340 ? cards.length : 2;
        final tileWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final metric in cards)
              SizedBox(
                width: tileWidth,
                child: _OverviewMetricCard(metric: metric),
              ),
          ],
        );
      },
    );
  }
}

class _OverviewMetric {
  const _OverviewMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
}

class _OverviewMetricCard extends StatelessWidget {
  const _OverviewMetricCard({required this.metric});

  final _OverviewMetric metric;

  @override
  Widget build(BuildContext context) => Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5EAF2)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0B17365F),
              blurRadius: 7,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            FtIconSurface(
              icon: metric.icon,
              size: 30,
              iconSize: 16,
              radius: 17,
              color: metric.color,
              background: metric.color.withValues(alpha: 0.12),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metric.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF101A3A),
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      metric.value,
                      style: const TextStyle(
                        color: Color(0xFF101A3A),
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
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

class _OverviewTrendCard extends StatelessWidget {
  const _OverviewTrendCard({
    required this.range,
    required this.leads,
    required this.deals,
    required this.visits,
  });

  final _ReportRange range;
  final List<LeadItem> leads;
  final List<DealReportRecord> deals;
  final List<VisitItem> visits;

  @override
  Widget build(BuildContext context) {
    final series = [
      _TrendSeries('Leads', _reportBlue,
          _dailySeries(leads, range, (item) => item.createdAt)),
      _TrendSeries(
        'Deals',
        const Color(0xFFFFA323),
        _dailySeries(deals, range, (item) => item.expectedClose),
      ),
      _TrendSeries(
        'Visits',
        const Color(0xFFC13DEA),
        _dailySeries(visits, range, (item) => item.checkIn),
      ),
    ];
    return _ReportCard(
      title: 'Performance Trend',
      icon: Icons.show_chart_rounded,
      trailing: const FtAppIcon(
        Icons.info_outline_rounded,
        color: _reportMuted,
        size: 16,
      ),
      child: Column(
        children: [
          _ChartLegend(series: series),
          const SizedBox(height: 4),
          _LineChart(series: series, range: range, compact: true),
        ],
      ),
    );
  }
}

class _OverviewTopResults extends StatelessWidget {
  const _OverviewTopResults({
    required this.deals,
    required this.onViewDetails,
  });

  final List<DealReportRecord> deals;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    return _ReportCard(
      title: 'Top Results',
      icon: Icons.emoji_events_outlined,
      child: SizedBox(
        height: 84,
        child: Align(
          alignment: Alignment.topCenter,
          child: InkWell(
            onTap: onViewDetails,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Color(0xFFD8E8FF),
                      shape: BoxShape.circle,
                    ),
                    child: const FtAppIcon(
                      Icons.star_rounded,
                      color: Color(0xFF1768F2),
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Highest Deals',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFF101A3A),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${deals.length} deals this period',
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverviewVisitSummary extends StatelessWidget {
  const _OverviewVisitSummary({required this.visits});

  final List<VisitItem> visits;

  @override
  Widget build(BuildContext context) {
    final completed =
        visits.where((visit) => visit.checkOut?.isNotEmpty == true).length;
    final inProgress = visits.length - completed;
    return _ReportCard(
      title: 'Visit Summary',
      icon: Icons.location_on_outlined,
      child: Column(
        children: [
          _OverviewVisitRow(
            label: 'Completed',
            value: '$completed',
            icon: Icons.check_circle_outline_rounded,
            color: const Color(0xFF2EAA6B),
          ),
          const Divider(height: 12, color: Color(0xFFE9EEF6)),
          _OverviewVisitRow(
            label: 'In progress',
            value: '$inProgress',
            icon: Icons.schedule_rounded,
            color: const Color(0xFFF6AE27),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                const FtAppIcon(
                  Icons.location_on_rounded,
                  color: _reportBlue,
                  size: 20,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Total Visits',
                    style: TextStyle(
                      color: _reportInk,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${visits.length}',
                  style: const TextStyle(
                    color: _reportInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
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

class _OverviewVisitRow extends StatelessWidget {
  const _OverviewVisitRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          FtAppIcon(icon, color: color, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: _reportInk,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: _reportInk,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
}

class _OverviewDealsByStage extends StatelessWidget {
  const _OverviewDealsByStage({required this.deals});

  final List<DealReportRecord> deals;

  @override
  Widget build(BuildContext context) {
    final counts = _groupCounts(
      deals,
      (deal) => _dealStageLabel(deal.stage),
    );
    const standardStages = ['Prospecting', 'Proposal', 'Negotiation', 'Won'];
    final stages = [
      ...standardStages,
      ...counts.keys.where((stage) => !standardStages.contains(stage)),
    ];
    final maximum = counts.values.fold<int>(
      0,
      (largest, count) => largest > count ? largest : count,
    );
    return _ReportCard(
      title: 'Deals by Stage',
      icon: Icons.bar_chart_rounded,
      child: Column(
        children: [
          for (final stage in stages) ...[
            _OverviewSummaryRow(
              label: stage,
              value: '${counts[stage] ?? 0}',
              color: _reportBlue,
              fraction: maximum == 0 ? 0 : (counts[stage] ?? 0) / maximum,
            ),
            if (stage != stages.last) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _OverviewSummaryRow extends StatelessWidget {
  const _OverviewSummaryRow({
    required this.label,
    required this.value,
    required this.color,
    required this.fraction,
  });

  final String label;
  final String value;
  final Color color;
  final double fraction;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _reportInk,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 5,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                minHeight: 6,
                value: fraction.clamp(0, 1),
                backgroundColor: const Color(0xFFEDF2F8),
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 5),
          SizedBox(
            width: 18,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: _reportInk,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      );
}

enum _ReportKind { leads, deals, visits }

class LeadsReportPage extends StatelessWidget {
  const LeadsReportPage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) => _DetailedReportPage(
        kind: _ReportKind.leads,
        onOpenProfile: onOpenProfile,
      );
}

class DealsReportPage extends StatelessWidget {
  const DealsReportPage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) => _DetailedReportPage(
        kind: _ReportKind.deals,
        onOpenProfile: onOpenProfile,
      );
}

class VisitsReportPage extends StatelessWidget {
  const VisitsReportPage({super.key, this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) => _DetailedReportPage(
        kind: _ReportKind.visits,
        onOpenProfile: onOpenProfile,
      );
}

class _DetailedReportPage extends StatefulWidget {
  const _DetailedReportPage({
    required this.kind,
    this.onOpenProfile,
  });

  final _ReportKind kind;
  final VoidCallback? onOpenProfile;

  @override
  State<_DetailedReportPage> createState() => _DetailedReportPageState();
}

class _DetailedReportPageState extends State<_DetailedReportPage> {
  _ReportData? _data;
  _ReportRange _range = _ReportRange.lastDays(15);
  String _breakdown = 'Summary';
  String? _error;
  bool _loading = true;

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
    final loaded = await _loadReportData();
    if (!mounted) return;
    setState(() {
      _data = loaded;
      _error = loaded.errors.isEmpty ? null : loaded.errors.join('\n');
      _loading = false;
    });
  }

  String get _title => switch (widget.kind) {
        _ReportKind.leads => 'Leads Report',
        _ReportKind.deals => 'Deals Report',
        _ReportKind.visits => 'Visits Report',
      };

  String get _subtitle => switch (widget.kind) {
        _ReportKind.leads => 'Track and analyze your leads performance.',
        _ReportKind.deals => 'Track and analyze your deals performance.',
        _ReportKind.visits => 'Analyze your field visits and performance.',
      };

  IconData get _titleIcon => switch (widget.kind) {
        _ReportKind.leads => Icons.people_alt_rounded,
        _ReportKind.deals => Icons.layers_rounded,
        _ReportKind.visits => Icons.location_on_rounded,
      };

  List<String> get _breakdowns => switch (widget.kind) {
        _ReportKind.leads => const [
            'Summary',
            'By Source',
            'By Status',
            'By Location',
          ],
        _ReportKind.deals => const [
            'Summary',
            'By Stage',
            'By Value',
            'By Client',
            'By Location',
          ],
        _ReportKind.visits => const [
            'Summary',
            'By Visit Type',
            'By Client',
            'By Location',
          ],
      };

  Future<void> _openRange() async {
    final value = await _chooseReportRange(context, _range);
    if (value != null && mounted) setState(() => _range = value);
  }

  Future<void> _openFilters() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Filter report',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            for (final option in _breakdowns)
              ListTile(
                title: Text(option),
                trailing: _breakdown == option
                    ? const FtAppIcon(Icons.check_rounded, color: _reportBlue)
                    : null,
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) setState(() => _breakdown = selected);
  }

  void _showAllLeads(List<LeadItem> leads) {
    final sorted = [...leads]..sort((a, b) {
        final dateA = _parseReportDate(a.createdAt);
        final dateB = _parseReportDate(b.createdAt);
        if (dateA == null) return dateB == null ? 0 : 1;
        if (dateB == null) return -1;
        return dateB.compareTo(dateA);
      });
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.75,
          child: Column(
            children: [
              const ListTile(
                title: Text(
                  'Recent Leads',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: sorted.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, indent: 64),
                  itemBuilder: (context, index) =>
                      _RecentLeadRow(lead: sorted[index]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final leads =
        data == null ? <LeadItem>[] : _leadsForRange(data.leads, _range);
    final deals = data == null
        ? <DealReportRecord>[]
        : _dealsForRange(data.deals, _range);
    final visits =
        data == null ? <VisitItem>[] : _visitsForRange(data.visits, _range);
    final previousLeads = data == null
        ? <LeadItem>[]
        : _leadsForRange(data.leads, _range.previous);
    final metrics = switch (widget.kind) {
      _ReportKind.leads => const <_ReportMetricData>[],
      _ReportKind.deals => _dealMetrics(deals),
      _ReportKind.visits => _visitMetrics(visits),
    };
    final series = switch (widget.kind) {
      _ReportKind.leads => [
          _TrendSeries(
            'Leads',
            _reportBlue,
            _dailySeries(leads, _range, (item) => item.createdAt),
          ),
        ],
      _ReportKind.deals => [
          _TrendSeries(
            'Deals',
            FtTheme.violet,
            _dailySeries(deals, _range, (item) => item.expectedClose),
          ),
        ],
      _ReportKind.visits => [
          _TrendSeries(
            'Visits',
            FtTheme.info,
            _dailySeries(visits, _range, (item) => item.checkIn),
          ),
        ],
    };
    final breakdown = _buildBreakdown(
      kind: widget.kind,
      selected: _breakdown,
      leads: leads,
      deals: deals,
      visits: visits,
    );

    return Scaffold(
      backgroundColor: FtTheme.page,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Colors.black,
        elevation: 0,
        surfaceTintColor: Colors.white,
        toolbarHeight: 72,
        titleSpacing: 8,
        leading: IconButton(
          tooltip: 'Back to Reports',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(Icons.arrow_back_rounded, color: Colors.black),
        ),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: FtAppIcon(_titleIcon, color: _reportBlue, size: 19),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF344A77),
                      fontSize: 9,
                    ),
                  ),
                ],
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  _DateRangeControl(
                    range: _range,
                    onTap: _openRange,
                    onFilterTap: _openFilters,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    _ReportNotice(message: _error!, isError: true),
                  ],
                  if (widget.kind == _ReportKind.deals && deals.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const _ReportNotice(
                      message:
                          'Preview data only. Deals are not yet saved to Supabase.',
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (_breakdown != 'Summary')
                    _ReportCard(
                      title: _breakdown,
                      icon: Icons.filter_list_rounded,
                      child: _BreakdownList(items: breakdown),
                    )
                  else if (widget.kind == _ReportKind.leads) ...[
                    _LeadTotalCard(
                      current: leads.length,
                      previous: previousLeads.length,
                    ),
                    const SizedBox(height: 12),
                    _LeadSourcesCard(leads: leads),
                    const SizedBox(height: 12),
                    _RecentLeadsCard(
                      leads: leads,
                      onViewAll: () => _showAllLeads(leads),
                    ),
                  ] else if (widget.kind == _ReportKind.deals) ...[
                    _ReportMetricGrid(metrics: metrics),
                    const SizedBox(height: 12),
                    _DealStageDonutCard(deals: deals),
                    const SizedBox(height: 12),
                    _ReportCard(
                      title: 'Pipeline Summary',
                      icon: Icons.trending_up_rounded,
                      child: _BreakdownList(
                        items: _buildBreakdown(
                          kind: widget.kind,
                          selected: 'By Stage',
                          leads: leads,
                          deals: deals,
                          visits: visits,
                        ),
                      ),
                    ),
                  ] else ...[
                    _VisitTotalCard(metric: metrics.first),
                    const SizedBox(height: 12),
                    _ReportMetricStrip(metrics: metrics.skip(1).toList()),
                    const SizedBox(height: 12),
                    _ReportCard(
                      title: 'Daily Visits Trend',
                      icon: Icons.show_chart_rounded,
                      child: _BarChart(series: series, range: _range),
                    ),
                    const SizedBox(height: 12),
                    _ReportCard(
                      title: 'Visit Summary',
                      icon: Icons.flag_rounded,
                      child: _BreakdownList(
                        items: _buildBreakdown(
                          kind: widget.kind,
                          selected: 'By Visit Type',
                          leads: leads,
                          deals: deals,
                          visits: visits,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _ReportMetricData {
  const _ReportMetricData({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
}

List<_ReportMetricData> _dealMetrics(List<DealReportRecord> deals) {
  final won = deals.where((deal) => deal.stage.toLowerCase() == 'won').length;
  final lost = deals.where((deal) => deal.stage.toLowerCase() == 'lost').length;
  final active = deals.length - won - lost;
  return [
    _ReportMetricData(
      label: 'Total Deals',
      value: '${deals.length}',
      icon: Icons.handshake_rounded,
      color: _reportBlue,
    ),
    _ReportMetricData(
      label: 'Won',
      value: '$won',
      icon: Icons.check_circle_outline_rounded,
      color: FtTheme.success,
    ),
    _ReportMetricData(
      label: 'In Pipeline',
      value: '$active',
      icon: Icons.insert_chart_outlined_rounded,
      color: FtTheme.warning,
    ),
    _ReportMetricData(
      label: 'Lost',
      value: '$lost',
      icon: Icons.cancel_outlined,
      color: const Color(0xFFE24343),
    ),
  ];
}

List<_ReportMetricData> _visitMetrics(List<VisitItem> visits) {
  final now = DateTime.now();
  final completed = visits.where((visit) => visit.checkOut != null).length;
  final upcoming = visits
      .where((visit) => _parseReportDate(visit.checkIn)?.isAfter(now) ?? false)
      .length;
  final missed = visits
      .where((visit) => const {'missed', 'no_show', 'no-show'}
          .contains((visit.feedback ?? '').toLowerCase()))
      .length;
  return [
    _ReportMetricData(
      label: 'Total Visits',
      value: '${visits.length}',
      icon: Icons.location_on_rounded,
      color: _reportBlue,
    ),
    _ReportMetricData(
      label: 'Completed',
      value: '$completed',
      icon: Icons.check_circle_outline_rounded,
      color: FtTheme.success,
    ),
    _ReportMetricData(
      label: 'Upcoming',
      value: '$upcoming',
      icon: Icons.calendar_month_rounded,
      color: FtTheme.warning,
    ),
    _ReportMetricData(
      label: 'Missed',
      value: '$missed',
      icon: Icons.cancel_outlined,
      color: const Color(0xFFE24343),
    ),
  ];
}

class _ReportMetricStrip extends StatelessWidget {
  const _ReportMetricStrip({required this.metrics});

  final List<_ReportMetricData> metrics;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final metric in metrics)
              Container(
                width: 83,
                height: 74,
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border.all(color: const Color(0xFFE0E8F3)),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0C17365F),
                      blurRadius: 5,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FtAppIcon(metric.icon, color: metric.color, size: 17),
                    const SizedBox(height: 3),
                    Text(
                      metric.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _reportInk,
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        metric.value,
                        style: const TextStyle(
                          color: _reportInk,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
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

class _ReportMetricGrid extends StatelessWidget {
  const _ReportMetricGrid({required this.metrics});

  final List<_ReportMetricData> metrics;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          const gap = 10.0;
          final width = (constraints.maxWidth - gap) / 2;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final metric in metrics)
                SizedBox(
                  width: width,
                  child: Container(
                    height: 58,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: metric.color.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        FtAppIcon(metric.icon, color: metric.color, size: 23),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                metric.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _reportInk,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                metric.value,
                                style: const TextStyle(
                                  color: _reportInk,
                                  fontSize: 17,
                                  height: 1.1,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

class _LeadTotalCard extends StatelessWidget {
  const _LeadTotalCard({required this.current, required this.previous});

  final int current;
  final int previous;

  @override
  Widget build(BuildContext context) {
    final delta = current - previous;
    final deltaColor =
        delta < 0 ? const Color(0xFFDC3D54) : const Color(0xFF13A95B);
    final deltaText = delta == 0
        ? 'No change vs last period'
        : '${delta > 0 ? '+' : ''}$delta vs last period';
    return Container(
      height: 92,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EAF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C17365F),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const FtAppIcon(Icons.groups_rounded, color: _reportBlue, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Total Leads',
                  style: TextStyle(
                    color: _reportInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '$current',
                  style: const TextStyle(
                    color: _reportInk,
                    fontSize: 25,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  deltaText,
                  style: TextStyle(
                    color: deltaColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          FtAppIcon(
            delta < 0 ? Icons.trending_down_rounded : Icons.trending_up_rounded,
            color: deltaColor,
            size: 38,
          ),
        ],
      ),
    );
  }
}

class _LeadSourcesCard extends StatelessWidget {
  const _LeadSourcesCard({required this.leads});

  final List<LeadItem> leads;

  @override
  Widget build(BuildContext context) {
    final counts = _groupCounts(
      leads,
      (lead) => lead.source.trim().isEmpty ? 'Not specified' : lead.source,
    );
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final segments = [
      for (var index = 0; index < entries.length; index++)
        _DonutSegment(
          label: entries[index].key,
          count: entries[index].value,
          color: _reportChartColors[index % _reportChartColors.length],
        ),
    ];
    return _ReportCard(
      title: 'Leads by Source',
      icon: Icons.donut_large_rounded,
      child: Row(
        children: [
          _DonutChart(
            segments: segments,
            centerValue: '${leads.length}',
            centerLabel: 'Total',
          ),
          const SizedBox(width: 14),
          Expanded(
            child: entries.isEmpty
                ? const Text(
                    'No lead source data',
                    style: TextStyle(color: _reportMuted, fontSize: 11),
                  )
                : Column(
                    children: [
                      for (var index = 0;
                          index < entries.take(4).length;
                          index++)
                        _DonutLegendRow(
                          label: entries[index].key,
                          count: entries[index].value,
                          color: segments[index].color,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _RecentLeadsCard extends StatelessWidget {
  const _RecentLeadsCard({
    required this.leads,
    required this.onViewAll,
  });

  final List<LeadItem> leads;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final recent = [...leads]..sort((a, b) {
        final dateA = _parseReportDate(a.createdAt);
        final dateB = _parseReportDate(b.createdAt);
        if (dateA == null) return dateB == null ? 0 : 1;
        if (dateB == null) return -1;
        return dateB.compareTo(dateA);
      });
    final shown = recent.take(3).toList();
    return _ReportCard(
      title: 'Recent Leads',
      icon: Icons.person_search_rounded,
      trailing: TextButton(
        onPressed: onViewAll,
        style: TextButton.styleFrom(
          foregroundColor: _reportBlue,
          padding: EdgeInsets.zero,
          minimumSize: const Size(58, 28),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text(
          'View All →',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
        ),
      ),
      child: shown.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'No leads in this period',
                  style: TextStyle(color: _reportMuted, fontSize: 11),
                ),
              ),
            )
          : Column(
              children: [
                for (var index = 0; index < shown.length; index++) ...[
                  _RecentLeadRow(lead: shown[index]),
                  if (index != shown.length - 1)
                    const Divider(height: 1, indent: 44),
                ],
              ],
            ),
    );
  }
}

class _RecentLeadRow extends StatelessWidget {
  const _RecentLeadRow({required this.lead});

  final LeadItem lead;

  @override
  Widget build(BuildContext context) {
    final name = lead.contactName.trim().isNotEmpty
        ? lead.contactName.trim()
        : lead.companyName.trim();
    final date = _parseReportDate(lead.createdAt);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xFFEAF2FF),
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(
                color: _reportBlue,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'Unnamed lead' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _reportInk,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  lead.source.trim().isEmpty ? 'Not specified' : lead.source,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _reportMuted,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            date == null ? '—' : '${date.day} ${_monthShort(date.month)}',
            style: const TextStyle(
              color: _reportMuted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DealStageDonutCard extends StatelessWidget {
  const _DealStageDonutCard({required this.deals});

  final List<DealReportRecord> deals;

  @override
  Widget build(BuildContext context) {
    const stages = [
      ('Prospecting', Color(0xFF1985F5)),
      ('Proposal', Color(0xFF35C984)),
      ('Negotiation', Color(0xFFFFB31A)),
      ('Won', Color(0xFFF04E95)),
    ];
    final counts = _groupCounts(deals, (deal) => _dealStageLabel(deal.stage));
    final segments = [
      for (final stage in stages)
        _DonutSegment(
          label: stage.$1,
          count: counts[stage.$1] ?? 0,
          color: stage.$2,
        ),
    ];
    return _ReportCard(
      title: 'Deals by Stage',
      icon: Icons.layers_rounded,
      child: Row(
        children: [
          _DonutChart(
            segments: segments,
            centerValue: '${deals.length}',
            centerLabel: 'Deals',
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              children: [
                for (final segment in segments)
                  _DonutLegendRow(
                    label: segment.label,
                    count: segment.count,
                    color: segment.color,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _reportChartColors = [
  Color(0xFF1787F5),
  Color(0xFF9655EE),
  Color(0xFF12C9BC),
  Color(0xFFFFA323),
];

class _DonutSegment {
  const _DonutSegment({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;
}

class _DonutChart extends StatelessWidget {
  const _DonutChart({
    required this.segments,
    required this.centerValue,
    required this.centerLabel,
  });

  final List<_DonutSegment> segments;
  final String centerValue;
  final String centerLabel;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 112,
        height: 112,
        child: CustomPaint(
          painter: _DonutPainter(segments),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerValue,
                  style: const TextStyle(
                    color: _reportInk,
                    fontSize: 20,
                    height: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  centerLabel,
                  style: const TextStyle(
                    color: _reportMuted,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.segments);

  final List<_DonutSegment> segments;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 18.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final total = segments.fold<int>(0, (sum, segment) => sum + segment.count);
    final track = Paint()
      ..color = const Color(0xFFE8EEF7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (total == 0) return;
    var start = -math.pi / 2;
    for (final segment in segments.where((item) => item.count > 0)) {
      final sweep = segment.count / total * math.pi * 2;
      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = strokeWidth;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.segments != segments;
}

class _DonutLegendRow extends StatelessWidget {
  const _DonutLegendRow({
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
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _reportInk,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$count',
              style: const TextStyle(
                color: _reportInk,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
}

class _VisitTotalCard extends StatelessWidget {
  const _VisitTotalCard({required this.metric});

  final _ReportMetricData metric;

  @override
  Widget build(BuildContext context) => Container(
        height: 82,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0864E8), Color(0xFF168EF6)],
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x331A78EA),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const FtAppIcon(
                Icons.show_chart_rounded,
                color: Colors.white,
                size: 27,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    metric.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    metric.value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const FtAppIcon(
              Icons.trending_up_rounded,
              color: Colors.white,
              size: 34,
            ),
          ],
        ),
      );
}

class _TrendSeries {
  const _TrendSeries(this.label, this.color, this.values);

  final String label;
  final Color color;
  final List<double> values;
}

List<double> _dailySeries<T>(
  List<T> items,
  _ReportRange range,
  String? Function(T) dateOf,
) {
  return List.generate(range.days, (index) {
    final target = range.start.add(Duration(days: index));
    return items
        .where((item) {
          final date = _parseReportDate(dateOf(item));
          return date != null &&
              date.year == target.year &&
              date.month == target.month &&
              date.day == target.day;
        })
        .length
        .toDouble();
  });
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.series});

  final List<_TrendSeries> series;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        children: [
          for (final item in series)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: item.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  item.label,
                  style: const TextStyle(
                    color: _reportMuted,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
        ],
      );
}

class _LineChart extends StatelessWidget {
  const _LineChart({
    required this.series,
    required this.range,
    this.compact = false,
  });

  final List<_TrendSeries> series;
  final _ReportRange range;
  final bool compact;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: compact ? 78 : 162,
        width: double.infinity,
        child: CustomPaint(
          painter: _TrendPainter(series: series, range: range),
        ),
      );
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.series, required this.range});

  final List<_TrendSeries> series;
  final _ReportRange range;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 174,
        width: double.infinity,
        child: CustomPaint(
          painter: _TrendPainter(series: series, range: range, bars: true),
        ),
      );
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.series,
    required this.range,
    this.bars = false,
  });

  final List<_TrendSeries> series;
  final _ReportRange range;
  final bool bars;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 28.0;
    const right = 6.0;
    const top = 10.0;
    const bottom = 25.0;
    final plot = Rect.fromLTRB(
      left,
      top,
      math.max(left + 1, size.width - right),
      math.max(top + 1, size.height - bottom),
    );
    final maximum = math.max(
      4.0,
      series.expand((item) => item.values).fold<double>(0, math.max),
    );
    final gridPaint = Paint()
      ..color = const Color(0xFFE8EDF5)
      ..strokeWidth = 1;
    const textStyle = TextStyle(color: _reportMuted, fontSize: 8);

    for (var line = 0; line <= 4; line++) {
      final y = plot.bottom - plot.height * line / 4;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      _paintText(
        canvas,
        '${(maximum * line / 4).round()}',
        Offset(0, y - 5),
        textStyle,
        width: left - 5,
        align: TextAlign.right,
      );
    }

    final pointCount = series.isEmpty
        ? 0
        : series.map((item) => item.values.length).fold<int>(0, math.max);
    if (pointCount == 0) return;

    if (bars) {
      final values = series.first.values;
      final slot = plot.width / values.length;
      for (var index = 0; index < values.length; index++) {
        final height = plot.height * values[index] / maximum;
        final bar = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            plot.left + index * slot + slot * 0.2,
            plot.bottom - height,
            math.max(1, slot * 0.6),
            height,
          ),
          const Radius.circular(2),
        );
        canvas.drawRRect(
          bar,
          Paint()..color = const Color(0xFF5898F5),
        );
      }
    } else {
      for (final item in series) {
        if (item.values.isEmpty) continue;
        final path = Path();
        final points = <Offset>[];
        for (var index = 0; index < item.values.length; index++) {
          final x = item.values.length == 1
              ? plot.center.dx
              : plot.left + plot.width * index / (item.values.length - 1);
          final y = plot.bottom - plot.height * item.values[index] / maximum;
          final point = Offset(x, y);
          points.add(point);
          if (index == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = item.color
            ..strokeWidth = 1.8
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round,
        );
        for (final point in points) {
          canvas.drawCircle(point, 2.2, Paint()..color = item.color);
          canvas.drawCircle(
            point,
            1.1,
            Paint()..color = Colors.white,
          );
        }
      }
    }

    final dateIndexes = <int>{0, pointCount ~/ 2, pointCount - 1};
    for (final index in dateIndexes) {
      final date = range.start.add(Duration(days: index));
      final label = '${date.day.toString().padLeft(2, '0')} '
          '${_monthShort(date.month)}';
      final x = pointCount == 1
          ? plot.center.dx
          : plot.left + plot.width * index / (pointCount - 1);
      _paintText(
        canvas,
        label,
        Offset(x - 24, plot.bottom + 5),
        textStyle,
        width: 48,
        align: TextAlign.center,
      );
    }
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset offset,
    TextStyle style, {
    required double width,
    TextAlign align = TextAlign.left,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 1,
    )..layout(maxWidth: width);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.range != range ||
      oldDelegate.bars != bars;
}

class _BreakdownItem {
  const _BreakdownItem(this.label, this.count);

  final String label;
  final int count;
}

List<_BreakdownItem> _buildBreakdown({
  required _ReportKind kind,
  required String selected,
  required List<LeadItem> leads,
  required List<DealReportRecord> deals,
  required List<VisitItem> visits,
}) {
  Map<String, int> counts;
  if (kind == _ReportKind.leads) {
    counts = switch (selected) {
      'By Source' => _groupCounts(
          leads,
          (lead) =>
              lead.source.trim().isEmpty ? 'Not specified' : lead.source.trim(),
        ),
      'By Status' =>
        _groupCounts(leads, (lead) => _leadStatusLabel(lead.status)),
      'By Location' => {},
      _ => _groupCounts(leads, (lead) => _leadStatusLabel(lead.status)),
    };
  } else if (kind == _ReportKind.deals) {
    counts = switch (selected) {
      'By Value' => _groupCounts(
          deals,
          (deal) => deal.value < 50000
              ? 'Below ₹50k'
              : deal.value < 100000
                  ? '₹50k–₹1L'
                  : 'Above ₹1L',
        ),
      'By Client' => _groupCounts(deals, (deal) => deal.company),
      'By Location' => _groupCounts(
          deals,
          (deal) => deal.location.trim().isEmpty
              ? 'Location not provided'
              : deal.location,
        ),
      _ => _groupCounts(deals, (deal) => _dealStageLabel(deal.stage)),
    };
  } else {
    counts = switch (selected) {
      'By Client' => _groupCounts(visits, (visit) => visit.distributorName),
      'By Location' => _groupCounts(visits, _visitLocation),
      _ => _groupCounts(
          visits,
          (visit) => visit.visitType.trim().isEmpty
              ? 'Not specified'
              : visit.visitType.trim(),
        ),
    };
  }
  return counts.entries
      .map((entry) => _BreakdownItem(entry.key, entry.value))
      .toList()
    ..sort((a, b) => b.count.compareTo(a.count));
}

Map<String, int> _groupCounts<T>(Iterable<T> items, String Function(T) keyOf) {
  final counts = <String, int>{};
  for (final item in items) {
    final key = keyOf(item).trim();
    if (key.isEmpty) continue;
    counts.update(key, (value) => value + 1, ifAbsent: () => 1);
  }
  return counts;
}

class _BreakdownList extends StatelessWidget {
  const _BreakdownList({required this.items});

  final List<_BreakdownItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Location details are not available in the saved lead records.',
          style: TextStyle(color: _reportMuted, fontSize: 11),
        ),
      );
    }
    final maximum = items.first.count;
    return Column(
      children: [
        for (final item in items.take(6))
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _reportInk,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: maximum == 0 ? 0 : item.count / maximum,
                      backgroundColor: const Color(0xFFEDF2F8),
                      color: _reportBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 28,
                  child: Text(
                    '${item.count}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: _reportInk,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE3EAF4)),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0C17365F), blurRadius: 7, offset: Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FtAppIcon(icon, size: 17, color: _reportInk),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: _reportInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 7),
            child,
          ],
        ),
      );
}

class _ReportNotice extends StatelessWidget {
  const _ReportNotice({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isError ? const Color(0xFFFFECEC) : const Color(0xFFFFF4D8),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            FtAppIcon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.info_outline_rounded,
              color:
                  isError ? const Color(0xFFB91C1C) : const Color(0xFF9A6900),
              size: 17,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: isError
                      ? const Color(0xFF991B1B)
                      : const Color(0xFF775200),
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      );
}

List<LeadItem> _leadsForRange(List<LeadItem> values, _ReportRange range) =>
    values
        .where((item) => range.contains(_parseReportDate(item.createdAt)))
        .toList();

List<VisitItem> _visitsForRange(List<VisitItem> values, _ReportRange range) =>
    values
        .where((item) => range.contains(_parseReportDate(item.checkIn)))
        .toList();

List<DealReportRecord> _dealsForRange(
  List<DealReportRecord> values,
  _ReportRange range,
) =>
    values
        .where(
          (item) => range.contains(_parseReportDate(item.expectedClose)),
        )
        .toList();

double _dealValue(Iterable<DealReportRecord> deals) =>
    deals.fold<double>(0, (sum, deal) => sum + deal.value);

Map<String, int> leadReportStatusCounts(List<LeadItem> leads) => {
      'new': leads.where((lead) => lead.status.toLowerCase() == 'new').length,
      'in_progress': leads
          .where(
            (lead) =>
                lead.status.toLowerCase() == 'contacted' ||
                lead.status.toLowerCase() == 'qualified' ||
                lead.status.toLowerCase() == 'in_progress',
          )
          .length,
      'converted': leads
          .where(
            (lead) =>
                lead.status.toLowerCase() == 'won' ||
                lead.status.toLowerCase() == 'converted',
          )
          .length,
      'lost': leads.where((lead) => lead.status.toLowerCase() == 'lost').length,
    };

String _leadStatusLabel(String status) => switch (status.toLowerCase()) {
      'new' => 'New',
      'contacted' || 'qualified' || 'in_progress' => 'In Progress',
      'won' || 'converted' => 'Converted',
      'lost' => 'Lost',
      _ => status.isEmpty ? 'Not specified' : status,
    };

String _dealStageLabel(String stage) => switch (stage.toLowerCase()) {
      'prospecting' => 'Prospecting',
      'proposal' => 'Proposal',
      'negotiation' => 'Negotiation',
      'won' => 'Won',
      'lost' => 'Lost',
      _ => stage,
    };

String _visitLocation(VisitItem visit) {
  if (visit.toPlaceName.trim().isNotEmpty) return visit.toPlaceName.trim();
  if (visit.toPlaceAddress.trim().isNotEmpty) {
    return visit.toPlaceAddress.trim();
  }
  if (visit.fromPlaceName.trim().isNotEmpty) return visit.fromPlaceName.trim();
  return visit.distributorName;
}

DateTime? _parseReportDate(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed != null) return parsed;
  final match =
      RegExp(r'^(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})$').firstMatch(value.trim());
  if (match == null) return null;
  const months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };
  final month = months[match.group(2)!.toLowerCase()];
  if (month == null) return null;
  return DateTime(
    int.parse(match.group(3)!),
    month,
    int.parse(match.group(1)!),
  );
}

String _dateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')} ${_monthShort(date.month)} ${date.year}';

String _monthShort(int month) => const [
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
    ][month - 1];

String _currency(double value) {
  final digits = value.round().toString();
  if (digits.length <= 3) return '₹$digits';
  final lastThree = digits.substring(digits.length - 3);
  final prefix = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  for (var end = prefix.length; end > 0; end -= 2) {
    final start = math.max(0, end - 2);
    groups.insert(0, prefix.substring(start, end));
  }
  return '₹${groups.join(',')},$lastThree';
}

Future<void> _saveCsv(
  BuildContext context,
  String name,
  List<List<String>> rows,
) async {
  try {
    final csv = rows.map((row) => row.map(_csvCell).join(',')).join('\r\n');
    final path = await FileSaver.instance.saveAs(
      name: name,
      bytes: Uint8List.fromList(utf8.encode(csv)),
      fileExtension: 'csv',
      mimeType: MimeType.csv,
      dialogTitle: 'Download report',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          path == null ? 'Report download cancelled.' : 'Report downloaded.',
        ),
      ),
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Report download failed: $error')),
      );
    }
  }
}

String _csvCell(String value) => '"${value.replaceAll('"', '""')}"';
