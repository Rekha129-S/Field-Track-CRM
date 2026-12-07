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

const _reportBlue = Color(0xFF0756D5);
const _reportInk = Color(0xFF16233A);
const _reportMuted = Color(0xFF66758B);
const _reportCanvas = Color(0xFFF3F7FD);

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
    final previous = _range.previous;
    final previousLeads =
        data == null ? <LeadItem>[] : _leadsForRange(data.leads, previous);
    final previousVisits =
        data == null ? <VisitItem>[] : _visitsForRange(data.visits, previous);
    final previousDeals = data == null
        ? <DealReportRecord>[]
        : _dealsForRange(data.deals, previous);

    return Scaffold(
      backgroundColor: _reportCanvas,
      appBar: AppBar(
        backgroundColor: _reportCanvas,
        foregroundColor: _reportInk,
        elevation: 0,
        titleSpacing: 12,
        title: const _ReportBrand(),
        actions: [
          IconButton(
            tooltip: 'Download overview',
            onPressed: _loading ? null : _downloadOverview,
            icon: const Icon(Icons.download_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: 'Work report actions',
            onSelected: (action) => _openWorkReports(action),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'create',
                child: ListTile(
                  leading: Icon(Icons.add_chart_rounded),
                  title: Text('Create Report'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'saved',
                child: ListTile(
                  leading: Icon(Icons.folder_open_rounded),
                  title: Text('Saved Reports'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  const Text(
                    'Reports',
                    style: TextStyle(
                      color: _reportInk,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Track your field performance, leads, deals and visits',
                    style: TextStyle(color: _reportMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  _ReportNavBar(
                    selected: 'Overview',
                    onSelect: (tab) =>
                        _openReport(context, tab, widget.onOpenProfile),
                  ),
                  const SizedBox(height: 12),
                  _DateRangeControl(range: _range, onTap: _openRange),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    _ReportNotice(message: _error!, isError: true),
                  ],
                  const SizedBox(height: 12),
                  _OverviewMetricGrid(
                    leads: leads,
                    previousLeads: previousLeads,
                    deals: deals,
                    previousDeals: previousDeals,
                    visits: visits,
                    previousVisits: previousVisits,
                  ),
                  const SizedBox(height: 12),
                  _OverviewTrendCard(
                    range: _range,
                    leads: leads,
                    deals: deals,
                    visits: visits,
                  ),
                  const SizedBox(height: 12),
                  _OverviewTopResults(
                    leads: leads,
                    deals: deals,
                    onViewDetails: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => LeadsReportPage(
                            onOpenProfile: widget.onOpenProfile),
                      ),
                    ),
                  ),
                  if (deals.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const _ReportNotice(
                      message:
                          'Deals & Pipeline currently uses preview records. '
                          'Deal figures are not saved to Supabase.',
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

class _ReportBrand extends StatelessWidget {
  const _ReportBrand();

  @override
  Widget build(BuildContext context) => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: Color(0xFFE2EEFF),
            child:
                Icon(Icons.location_on_rounded, color: _reportBlue, size: 22),
          ),
          SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Fildo',
                style: TextStyle(
                  color: _reportInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'by OnTym',
                style: TextStyle(color: _reportMuted, fontSize: 9),
              ),
            ],
          ),
        ],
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
                  ? const Icon(Icons.check_rounded, color: _reportBlue)
                  : null,
              onTap: () => Navigator.pop(context, option.$1),
            ),
          ListTile(
            leading: const Icon(Icons.date_range_rounded),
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
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
                color: Color(0x100B2345), blurRadius: 8, offset: Offset(0, 3)),
          ],
        ),
        child: Row(
          children: [
            for (final item in const ['Overview', 'Leads', 'Deals', 'Visits'])
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onSelect(item),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color:
                          selected == item ? _reportBlue : Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Text(
                      item,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: selected == item ? Colors.white : _reportInk,
                        fontSize: 12,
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

class _DateRangeControl extends StatelessWidget {
  const _DateRangeControl({required this.range, required this.onTap});

  final _ReportRange range;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _reportInk,
                side: const BorderSide(color: Color(0xFFD8E2F0)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_rounded, size: 18),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          range.label,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${_dateLabel(range.start)} – ${_dateLabel(range.end)}',
                          style: const TextStyle(
                            color: _reportMuted,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'Date filters',
            onPressed: onTap,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _reportInk,
              side: const BorderSide(color: Color(0xFFD8E2F0)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            icon: const Icon(Icons.filter_alt_outlined),
          ),
        ],
      );
}

class _OverviewMetricGrid extends StatelessWidget {
  const _OverviewMetricGrid({
    required this.leads,
    required this.previousLeads,
    required this.deals,
    required this.previousDeals,
    required this.visits,
    required this.previousVisits,
  });

  final List<LeadItem> leads;
  final List<LeadItem> previousLeads;
  final List<DealReportRecord> deals;
  final List<DealReportRecord> previousDeals;
  final List<VisitItem> visits;
  final List<VisitItem> previousVisits;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _OverviewMetric(
        label: 'Leads',
        value: '${leads.length}',
        icon: Icons.people_alt_rounded,
        color: _reportBlue,
        change: _changeLabel(leads.length, previousLeads.length),
      ),
      _OverviewMetric(
        label: 'Deals',
        value: '${deals.length}',
        icon: Icons.handshake_rounded,
        color: const Color(0xFF7650D6),
        change: _changeLabel(deals.length, previousDeals.length),
        preview: true,
      ),
      _OverviewMetric(
        label: 'Visits',
        value: '${visits.length}',
        icon: Icons.location_on_rounded,
        color: const Color(0xFF1681E8),
        change: _changeLabel(visits.length, previousVisits.length),
      ),
      _OverviewMetric(
        label: 'Deal Value',
        value: _currency(_dealValue(deals)),
        icon: Icons.currency_rupee_rounded,
        color: const Color(0xFFE0A118),
        change: _changeLabel(
          _dealValue(deals).round(),
          _dealValue(previousDeals).round(),
        ),
        preview: true,
      ),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.65,
      children:
          cards.map((metric) => _OverviewMetricCard(metric: metric)).toList(),
    );
  }
}

class _OverviewMetric {
  const _OverviewMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.change,
    this.preview = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String change;
  final bool preview;
}

class _OverviewMetricCard extends StatelessWidget {
  const _OverviewMetricCard({required this.metric});

  final _OverviewMetric metric;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E8F3)),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0C17365F), blurRadius: 7, offset: Offset(0, 2)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: metric.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(metric.icon, color: metric.color, size: 21),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          metric.label,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _reportInk,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (metric.preview)
                        const Padding(
                          padding: EdgeInsets.only(left: 3),
                          child: Icon(
                            Icons.info_outline_rounded,
                            color: _reportMuted,
                            size: 11,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      metric.value,
                      style: const TextStyle(
                        color: _reportInk,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    metric.change,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF13944F),
                      fontSize: 9,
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
        const Color(0xFF17A86B),
        _dailySeries(deals, range, (item) => item.expectedClose),
      ),
      _TrendSeries(
        'Visits',
        const Color(0xFF8650E8),
        _dailySeries(visits, range, (item) => item.checkIn),
      ),
    ];
    return _ReportCard(
      title: 'Performance Trend',
      icon: Icons.show_chart_rounded,
      trailing: const Icon(
        Icons.info_outline_rounded,
        color: _reportMuted,
        size: 16,
      ),
      child: Column(
        children: [
          _ChartLegend(series: series),
          const SizedBox(height: 4),
          _LineChart(series: series, range: range),
        ],
      ),
    );
  }
}

class _OverviewTopResults extends StatelessWidget {
  const _OverviewTopResults({
    required this.leads,
    required this.deals,
    required this.onViewDetails,
  });

  final List<LeadItem> leads;
  final List<DealReportRecord> deals;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final sourceCounts = _groupCounts(
      leads,
      (lead) =>
          lead.source.trim().isEmpty ? 'Not specified' : lead.source.trim(),
    );
    final topSource = sourceCounts.isEmpty ? null : sourceCounts.entries.first;
    final topDeal = deals.isEmpty
        ? null
        : deals.reduce((a, b) => a.value >= b.value ? a : b);
    return _ReportCard(
      title: 'Top Results',
      icon: Icons.emoji_events_outlined,
      trailing: TextButton(
        onPressed: onViewDetails,
        child: const Text('View Details →'),
      ),
      child: Column(
        children: [
          _ResultRow(
            icon: Icons.filter_alt_rounded,
            label: 'Top Lead Source',
            value: topSource == null
                ? 'No data'
                : '${topSource.key} (${topSource.value})',
          ),
          _ResultRow(
            icon: Icons.people_alt_rounded,
            label: 'Total Lead Statuses',
            value: '${leads.length} records',
          ),
          _ResultRow(
            icon: Icons.trending_up_rounded,
            label: 'Highest Deal Value',
            value: topDeal == null ? 'No data' : _currency(topDeal.value),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F4FA),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: _reportInk),
            ),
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
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: _reportInk,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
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
                    ? const Icon(Icons.check_rounded, color: _reportBlue)
                    : null,
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) setState(() => _breakdown = selected);
  }

  Future<void> _download() async {
    final data = _data;
    if (data == null) return;
    final lines = <List<String>>[
      ['Report', _title],
      ['Date range', _range.label],
    ];
    switch (widget.kind) {
      case _ReportKind.leads:
        final leads = _leadsForRange(data.leads, _range);
        lines.addAll([
          ['Total Leads', '${leads.length}'],
          ['New', '${leadReportStatusCounts(leads)['new']}'],
          ['In Progress', '${leadReportStatusCounts(leads)['in_progress']}'],
          ['Converted', '${leadReportStatusCounts(leads)['converted']}'],
          ['Lost', '${leadReportStatusCounts(leads)['lost']}'],
        ]);
        break;
      case _ReportKind.deals:
        final deals = _dealsForRange(data.deals, _range);
        lines.addAll([
          ['Total Deals', '${deals.length}'],
          ['Deal Value (preview)', _currency(_dealValue(deals))],
          ...deals.map((deal) =>
              [deal.company, '${deal.stage}, ${_currency(deal.value)}']),
        ]);
        break;
      case _ReportKind.visits:
        final visits = _visitsForRange(data.visits, _range);
        lines.addAll([
          ['Total Visits', '${visits.length}'],
          [
            'Completed',
            '${visits.where((visit) => visit.checkOut != null).length}'
          ],
          ...visits.map((visit) => [visit.distributorName, visit.checkIn]),
        ]);
        break;
    }
    await _saveCsv(
      context,
      'fieldtrack-${widget.kind.name}-report',
      lines,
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
    final metrics = switch (widget.kind) {
      _ReportKind.leads => _leadMetrics(leads),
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
            const Color(0xFF7650D6),
            _dailySeries(deals, _range, (item) => item.expectedClose),
          ),
        ],
      _ReportKind.visits => [
          _TrendSeries(
            'Visits',
            const Color(0xFF1681E8),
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
      backgroundColor: _reportCanvas,
      appBar: AppBar(
        backgroundColor: _reportCanvas,
        foregroundColor: _reportInk,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back to Reports',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(
          _title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Download report',
            onPressed: _loading ? null : _download,
            icon: const Icon(Icons.download_outlined),
          ),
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
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                children: [
                  _DateRangeControl(range: _range, onTap: _openRange),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: _BreakdownTabs(
                          options: _breakdowns,
                          selected: _breakdown,
                          onSelected: (value) =>
                              setState(() => _breakdown = value),
                        ),
                      ),
                      const SizedBox(width: 5),
                      IconButton(
                        tooltip: 'Filter report',
                        onPressed: _openFilters,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _reportInk,
                          side: const BorderSide(color: Color(0xFFD8E2F0)),
                        ),
                        icon: const Icon(Icons.filter_alt_outlined),
                      ),
                    ],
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
                  const SizedBox(height: 9),
                  _ReportMetricStrip(metrics: metrics),
                  const SizedBox(height: 10),
                  if (_breakdown == 'Summary')
                    _ReportCard(
                      title: switch (widget.kind) {
                        _ReportKind.leads => 'Leads Trend',
                        _ReportKind.deals => 'Deals by Stage',
                        _ReportKind.visits => 'Daily Visits Trend',
                      },
                      icon: switch (widget.kind) {
                        _ReportKind.leads => Icons.show_chart_rounded,
                        _ReportKind.deals => Icons.handshake_rounded,
                        _ReportKind.visits => Icons.bar_chart_rounded,
                      },
                      child: widget.kind == _ReportKind.deals
                          ? _DealStageSummary(deals: deals)
                          : widget.kind == _ReportKind.visits
                              ? _BarChart(series: series, range: _range)
                              : Column(
                                  children: [
                                    _ChartLegend(series: series),
                                    const SizedBox(height: 4),
                                    _LineChart(series: series, range: _range),
                                  ],
                                ),
                    )
                  else
                    _ReportCard(
                      title: _breakdown,
                      icon: Icons.filter_list_rounded,
                      child: _BreakdownList(items: breakdown),
                    ),
                  if (_breakdown == 'Summary') ...[
                    const SizedBox(height: 10),
                    _ReportCard(
                      title: switch (widget.kind) {
                        _ReportKind.leads => 'Leads by Status',
                        _ReportKind.deals => 'Pipeline Summary',
                        _ReportKind.visits => 'Visit Summary',
                      },
                      icon: Icons.insights_rounded,
                      child: _BreakdownList(
                        items: _buildBreakdown(
                          kind: widget.kind,
                          selected: switch (widget.kind) {
                            _ReportKind.leads => 'By Status',
                            _ReportKind.deals => 'By Stage',
                            _ReportKind.visits => 'By Visit Type',
                          },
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

class _BreakdownTabs extends StatelessWidget {
  const _BreakdownTabs({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in options)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onSelected(item),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: selected == item ? _reportBlue : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      item,
                      style: TextStyle(
                        color: selected == item ? Colors.white : _reportInk,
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

List<_ReportMetricData> _leadMetrics(List<LeadItem> leads) {
  final counts = leadReportStatusCounts(leads);
  return [
    _ReportMetricData(
      label: 'Total Leads',
      value: '${leads.length}',
      icon: Icons.people_alt_rounded,
      color: _reportBlue,
    ),
    _ReportMetricData(
      label: 'New',
      value: '${counts['new']}',
      icon: Icons.auto_awesome_rounded,
      color: const Color(0xFF7650D6),
    ),
    _ReportMetricData(
      label: 'In Progress',
      value: '${counts['in_progress']}',
      icon: Icons.schedule_rounded,
      color: const Color(0xFFE0A118),
    ),
    _ReportMetricData(
      label: 'Converted',
      value: '${counts['converted']}',
      icon: Icons.check_circle_outline_rounded,
      color: const Color(0xFF159451),
    ),
    _ReportMetricData(
      label: 'Lost',
      value: '${counts['lost']}',
      icon: Icons.cancel_outlined,
      color: const Color(0xFFE24343),
    ),
  ];
}

List<_ReportMetricData> _dealMetrics(List<DealReportRecord> deals) {
  final won = deals.where((deal) => deal.stage == 'won').length;
  final lost = deals.where((deal) => deal.stage == 'lost').length;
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
      color: const Color(0xFF159451),
    ),
    _ReportMetricData(
      label: 'In Pipeline',
      value: '$active',
      icon: Icons.insert_chart_outlined_rounded,
      color: const Color(0xFFE0A118),
    ),
    _ReportMetricData(
      label: 'Lost',
      value: '$lost',
      icon: Icons.cancel_outlined,
      color: const Color(0xFFE24343),
    ),
    _ReportMetricData(
      label: 'Deal Value',
      value: _currency(_dealValue(deals)),
      icon: Icons.currency_rupee_rounded,
      color: const Color(0xFF7650D6),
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
      color: const Color(0xFF159451),
    ),
    _ReportMetricData(
      label: 'Upcoming',
      value: '$upcoming',
      icon: Icons.calendar_month_rounded,
      color: const Color(0xFFE0A118),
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
                  color: Colors.white,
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
                    Icon(metric.icon, color: metric.color, size: 17),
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

class _DealStageSummary extends StatelessWidget {
  const _DealStageSummary({required this.deals});

  final List<DealReportRecord> deals;

  @override
  Widget build(BuildContext context) {
    const stages = [
      ('prospecting', 'Prospecting', Color(0xFFE8EEF8)),
      ('proposal', 'Proposal', Color(0xFFDCEBFF)),
      ('negotiation', 'Negotiation', Color(0xFFFFF1D8)),
      ('won', 'Won', Color(0xFFD2F4D9)),
    ];
    return Row(
      children: [
        for (var index = 0; index < stages.length; index++) ...[
          if (index > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2),
              child: Icon(Icons.chevron_right_rounded,
                  size: 16, color: _reportMuted),
            ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
              decoration: BoxDecoration(
                color: stages[index].$3,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Text(
                    stages[index].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 8, color: _reportInk),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${deals.where((deal) => deal.stage == stages[index].$1).length}',
                    style: const TextStyle(
                      color: _reportInk,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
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
  const _LineChart({required this.series, required this.range});

  final List<_TrendSeries> series;
  final _ReportRange range;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 162,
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
          color: Colors.white,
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
                Icon(icon, size: 17, color: _reportInk),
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
            Icon(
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

String _changeLabel(num current, num previous) {
  if (previous == 0) return current == 0 ? 'No change' : 'New in period';
  final change = ((current - previous) / previous * 100).round();
  return '${change >= 0 ? '↑' : '↓'} ${change.abs()}% vs previous period';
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
