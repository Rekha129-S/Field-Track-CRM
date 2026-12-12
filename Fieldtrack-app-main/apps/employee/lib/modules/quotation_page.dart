import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_saver/file_saver.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'fieldtrack_action_button.dart';
import 'leads_page.dart';

List<QuotationItem> filterQuotations(
  List<QuotationItem> quotations, {
  String query = '',
  String status = 'all',
}) {
  final normalizedQuery = query.trim().toLowerCase();
  final normalizedStatus = status.toLowerCase();
  return quotations.where((quotation) {
    final matchesQuery = normalizedQuery.isEmpty ||
        quotation.customerName.toLowerCase().contains(normalizedQuery) ||
        quotation.title.toLowerCase().contains(normalizedQuery);
    final matchesStatus = normalizedStatus == 'all' ||
        quotation.status.toLowerCase() == normalizedStatus;
    return matchesQuery && matchesStatus;
  }).toList();
}

class QuotationCreatorPage extends StatefulWidget {
  const QuotationCreatorPage({
    super.key,
    this.onOpenProfile,
  });

  final VoidCallback? onOpenProfile;

  @override
  State<QuotationCreatorPage> createState() => _QuotationCreatorPageState();
}

class _QuotationCreatorPageState extends State<QuotationCreatorPage> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  bool _loading = true;
  String? _error;
  String? _contactError;
  List<QuotationItem> _quotations = [];
  List<DistributorItem> _clients = [];
  String _selectedStatus = 'all';

  @override
  void initState() {
    super.initState();
    _load();
    _loadClients();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await QuotationsRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (quotations) => setState(() {
        _quotations = quotations;
        _loading = false;
      }),
      err: (message) => setState(() {
        _error = message;
        _loading = false;
      }),
    );
  }

  Future<void> _loadClients() async {
    final result = await DistributorsRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (clients) => setState(() {
        _clients = clients;
        _contactError = null;
      }),
      err: (message) => setState(() => _contactError = message),
    );
  }

  Future<void> _contactClient(QuotationItem quote, String action) async {
    final customer = quote.customerName.trim().toLowerCase();
    DistributorItem? client;
    for (final item in _clients) {
      if (item.name.trim().toLowerCase() == customer) {
        client = item;
        break;
      }
    }
    if (client == null) {
      _showContactMessage(
        _contactError == null
            ? 'No matching client contact details are available.'
            : 'Could not load client contact details: $_contactError',
      );
      return;
    }

    final mobile = client.mobile.trim();
    final email = client.email.trim();
    final Uri? uri;
    switch (action) {
      case 'call':
        uri = mobile.isEmpty
            ? null
            : Uri(scheme: 'tel', path: mobile.replaceAll(RegExp(r'\s+'), ''));
        break;
      case 'whatsapp':
        final digits = mobile.replaceAll(RegExp(r'\D'), '');
        uri = digits.isEmpty ? null : Uri.https('wa.me', '/$digits');
        break;
      case 'email':
        uri = email.isEmpty ? null : Uri(scheme: 'mailto', path: email);
        break;
      default:
        return;
    }
    if (uri == null) {
      _showContactMessage(
          'No ${action == 'email' ? 'email' : 'phone'} saved for this client.');
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      _showContactMessage('Could not open this action.');
    }
  }

  void _showContactMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _create() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _QuotationEditorPage(
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _showFilters() async {
    const statuses = [
      (id: 'all', label: 'All quotations'),
      (id: 'draft', label: 'Draft'),
      (id: 'sent', label: 'Sent'),
      (id: 'accepted', label: 'Accepted'),
      (id: 'rejected', label: 'Rejected'),
    ];
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            for (final status in statuses)
              ListTile(
                title: Text(status.label),
                trailing: _selectedStatus == status.id
                    ? const FtAppIcon(Icons.check_rounded,
                        color: _quotationBlue)
                    : null,
                onTap: () => Navigator.pop(context, status.id),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _selectedStatus = selected);
  }

  Future<void> _showDetails(
    QuotationItem quote, {
    required bool preview,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(quote.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (preview) ...[
              const FtStatusChip(label: 'PREVIEW ONLY', ok: false),
              const SizedBox(height: 10),
            ],
            Text('Customer · ${quote.customerName}'),
            Text('Status · ${_quotationStatusLabel(quote.status)}'),
            Text('Items · ${quote.lines.length}'),
            const SizedBox(height: 8),
            for (final line in quote.lines)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${line.description} · ${line.quantity} × '
                  '₹${line.unitPrice.toStringAsFixed(2)}',
                ),
              ),
            const SizedBox(height: 10),
            Text(
              'Total · ₹${quote.total.toStringAsFixed(2)}',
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
    final preview = _quotations.isEmpty;
    final source = preview ? _previewQuotations : _quotations;
    final visibleQuotations = filterQuotations(
      source,
      query: _searchController.text,
      status: _selectedStatus,
    );
    const statuses = [
      (id: 'all', label: 'All'),
      (id: 'draft', label: 'Draft'),
      (id: 'sent', label: 'Sent'),
      (id: 'accepted', label: 'Accepted'),
      (id: 'rejected', label: 'Rejected'),
    ];
    final counts = <String, int>{
      'all': source.length,
      for (final status in statuses.skip(1))
        status.id: source
            .where((quote) => quote.status.toLowerCase() == status.id)
            .length,
    };
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Colors.black87,
        iconTheme: const IconThemeData(color: _quotationBlue),
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(Icons.arrow_back_rounded),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quotations',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Create, send and track quotations for your clients.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Search quotations',
            onPressed: () => _searchFocus.requestFocus(),
            icon: const FtAppIcon(Icons.search_rounded),
          ),
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
              avatarBackgroundColor: Colors.white,
              avatarForegroundColor: _quotationBlue,
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          children: [
            const _QuotationHero(),
            if (preview) ...[
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerRight,
                child: FtStatusChip(
                  label: 'PREVIEW EXAMPLES · NOT SAVED',
                  ok: false,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                for (final status in statuses)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: _QuotationStatusTile(
                        label: status.label,
                        count: counts[status.id] ?? 0,
                        status: status.id,
                        selected: _selectedStatus == status.id,
                        onTap: () =>
                            setState(() => _selectedStatus = status.id),
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _LoadError(message: _error!, onRetry: _load),
            ],
            if (_contactError != null) ...[
              const SizedBox(height: 8),
              Text(
                'Client contact details could not be loaded.',
                style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search by quotation no., client or title...',
                      prefixIcon: const FtAppIcon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const FtAppIcon(Icons.close_rounded),
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: _quotationBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: _quotationBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(
                          color: _quotationBlue,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  child: IconButton(
                    tooltip: 'Filter quotations',
                    onPressed: _showFilters,
                    color: _quotationBlue,
                    style: IconButton.styleFrom(
                      side: const BorderSide(color: _quotationBorder),
                    ),
                    icon: const FtAppIcon(Icons.tune_rounded),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (!_loading && visibleQuotations.isEmpty)
              const _NoMatchingQuotations(),
            if (visibleQuotations.isNotEmpty)
              ...visibleQuotations.map(
                (quote) => _QuotationCard(
                  quote: quote,
                  onDetails: () => _showDetails(quote, preview: preview),
                  onContact: (action) => _contactClient(quote, action),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 40,
            child: Center(
              child: FieldTrackActionButton(
                label: 'Create Quotation',
                onPressed: _create,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _quotationBlue = Color(0xFF007BFF);
const _quotationBlueSoft = Color(0xFFEAF3FF);
const _quotationInk = Color(0xFF111827);
const _quotationMuted = Color(0xFF6B7280);
const _quotationBorder = Color(0xFFE5E7EB);

class _QuotationHero extends StatelessWidget {
  const _QuotationHero();

  @override
  Widget build(BuildContext context) => Container(
        height: 116,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _quotationBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: _quotationBlueSoft,
                shape: BoxShape.circle,
              ),
              child: const FtAppIcon(
                Icons.description_outlined,
                color: _quotationBlue,
                size: 34,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quotations',
                    style: TextStyle(
                      color: _quotationInk,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage all your customer quotations in one place.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _quotationMuted,
                      fontSize: 12,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _QuotationDocumentArtwork(),
          ],
        ),
      );
}

class _QuotationDocumentArtwork extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: .08,
        child: Container(
          width: 58,
          height: 78,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FBFF),
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33213963),
                blurRadius: 7,
                offset: Offset(3, 4),
              ),
            ],
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FtAppIcon(Icons.description_rounded,
                  color: _quotationBlue, size: 20),
              SizedBox(height: 4),
              Divider(height: 4, thickness: 2, color: Color(0xFFA8C9FF)),
              SizedBox(height: 1),
              Text(
                '₹',
                style: TextStyle(
                  color: _quotationBlue,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      );
}

class _QuotationStatusTile extends StatelessWidget {
  const _QuotationStatusTile({
    required this.label,
    required this.count,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final String status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'draft' => const Color(0xFFB45309),
      'sent' => _quotationBlue,
      'accepted' => const Color(0xFF159447),
      'rejected' => const Color(0xFFD93345),
      _ => _quotationBlue,
    };
    final icon = switch (status) {
      'draft' => Icons.description_outlined,
      'sent' => Icons.send_outlined,
      'accepted' => Icons.check_circle_outline_rounded,
      'rejected' => Icons.cancel_outlined,
      _ => Icons.description_outlined,
    };
    final background = selected ? _quotationBlueSoft : Colors.white;
    final foreground = status == 'all' ? _quotationBlue : color;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 82,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? _quotationBlue : _quotationBorder,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FtAppIcon(icon, size: 19, color: foreground),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 16,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final _previewQuotations = <QuotationItem>[
  const QuotationItem(
    id: 'preview-quotation-24',
    customerName: 'Metro Retail',
    title: 'QT-0024',
    lines: [
      QuotationLine(
        description: 'Retail display units',
        quantity: 1,
        unitPrice: 150000,
      ),
    ],
    total: 150000,
    status: 'sent',
    createdAt: '2026-12-10T05:30:00Z',
  ),
  const QuotationItem(
    id: 'preview-quotation-23',
    customerName: 'Nova Traders',
    title: 'QT-0023',
    lines: [
      QuotationLine(
        description: 'Starter inventory',
        quantity: 1,
        unitPrice: 75000,
      ),
    ],
    total: 75000,
    status: 'accepted',
    createdAt: '2026-12-09T07:15:00Z',
  ),
  const QuotationItem(
    id: 'preview-quotation-22',
    customerName: 'ABC Distributors',
    title: 'QT-0022',
    lines: [
      QuotationLine(
        description: 'Wholesale order',
        quantity: 1,
        unitPrice: 210000,
      ),
    ],
    total: 210000,
    status: 'draft',
    createdAt: '2026-12-08T07:15:00Z',
  ),
];

String _quotationStatusLabel(String status) => switch (status.toLowerCase()) {
      'draft' => 'Draft',
      'sent' => 'Sent',
      'accepted' => 'Accepted',
      'rejected' => 'Rejected',
      _ => status.isEmpty
          ? 'Unknown'
          : '${status[0].toUpperCase()}${status.substring(1)}',
    };

String _descriptionPart(String description, String heading) {
  for (final section in description.split('\n\n')) {
    final prefix = '$heading\n';
    if (section.startsWith(prefix)) return section.substring(prefix.length);
  }
  return '';
}

String _metadataValue(
  String description,
  String label, {
  String fallback = '',
}) {
  for (final line in description.split('\n')) {
    final prefix = '$label ';
    if (line.startsWith(prefix)) return line.substring(prefix.length).trim();
  }
  return fallback;
}

DateTime? _parseQuotationDate(String value) {
  final match = RegExp(r'^(\d{1,2}) ([A-Za-z]{3}) (\d{4})$').firstMatch(value);
  if (match == null) return null;
  final month = _monthNames.indexOf(match.group(2)!);
  if (month < 0) return null;
  return DateTime(
    int.parse(match.group(3)!),
    month + 1,
    int.parse(match.group(1)!),
  );
}

class _NoMatchingQuotations extends StatelessWidget {
  const _NoMatchingQuotations();

  @override
  Widget build(BuildContext context) => FtCard(
        child: Column(
          children: [
            FtAppIcon(Icons.search_off_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 30),
            SizedBox(height: 8),
            Text(
              'No quotations match these filters',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 4),
            Text(
              'Try another search or quotation status.',
              textAlign: TextAlign.center,
              style: TextStyle(color: FtTheme.slate700),
            ),
          ],
        ),
      );
}

class _QuotationCard extends StatelessWidget {
  const _QuotationCard({
    required this.quote,
    required this.onDetails,
    required this.onContact,
  });

  final QuotationItem quote;
  final VoidCallback onDetails;
  final ValueChanged<String> onContact;

  @override
  Widget build(BuildContext context) {
    final created = DateTime.parse(quote.createdAt).toLocal();
    const months = [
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
    ];
    final date =
        '${created.day.toString().padLeft(2, '0')} ${months[created.month - 1]} ${created.year}';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 2,
      shadowColor: const Color(0x171C4D91),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE7ECF4)),
      ),
      child: InkWell(
        onTap: onDetails,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(
                width: 5,
                margin: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: _quotationStatusColor(quote.status),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 10),
              const CircleAvatar(
                radius: 22,
                backgroundColor: Color(0xFFEAF2FF),
                foregroundColor: _quotationBlue,
                child: FtAppIcon(Icons.description_outlined, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              quote.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatRupees(quote.total),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 4),
                          _StatusPill(status: quote.status),
                          PopupMenuButton<String>(
                            tooltip: 'Quotation actions',
                            padding: EdgeInsets.zero,
                            onSelected: (value) {
                              if (value == 'details') onDetails();
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'details',
                                child: Text('View details'),
                              ),
                            ],
                            icon: const FtAppIcon(Icons.more_vert_rounded,
                                size: 21),
                          ),
                        ],
                      ),
                      Text(
                        quote.customerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF263449),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          const FtAppIcon(
                            Icons.calendar_today_outlined,
                            size: 15,
                            color: Color(0xFF66758B),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            date,
                            style: const TextStyle(
                              color: Color(0xFF66758B),
                              fontSize: 11,
                            ),
                          ),
                          const Spacer(),
                          _QuotationContactAction(
                            icon: Icons.phone_rounded,
                            tooltip: 'Call client',
                            color: _quotationBlue,
                            onTap: () => onContact('call'),
                          ),
                          const SizedBox(width: 6),
                          _QuotationContactAction(
                            icon: Icons.mail_outline_rounded,
                            tooltip: 'Email client',
                            color: _quotationBlue,
                            onTap: () => onContact('email'),
                          ),
                          const SizedBox(width: 6),
                          _QuotationContactAction(
                            icon: Icons.chat_rounded,
                            tooltip: 'WhatsApp client',
                            color: const Color(0xFF16A34A),
                            onTap: () => onContact('whatsapp'),
                          ),
                        ],
                      ),
                    ],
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

class _QuotationContactAction extends StatelessWidget {
  const _QuotationContactAction({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 34,
        height: 34,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            foregroundColor: color,
            backgroundColor: color.withValues(alpha: .06),
            side: BorderSide(color: color.withValues(alpha: .13)),
            shape: const CircleBorder(),
          ),
          icon: FtAppIcon(icon, size: 18),
        ),
      );
}

Color _quotationStatusColor(String status) => switch (status.toLowerCase()) {
      'accepted' => const Color(0xFF159447),
      'rejected' => const Color(0xFFD93345),
      'sent' => _quotationBlue,
      _ => const Color(0xFFEA8A14),
    };

String _formatRupees(double amount) {
  final rounded = amount.round();
  final digits = rounded.abs().toString();
  final sign = rounded < 0 ? '-' : '';
  if (digits.length <= 3) return '$sign₹$digits';
  final lastThree = digits.substring(digits.length - 3);
  var leading = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (leading.length > 2) {
    groups.insert(0, leading.substring(leading.length - 2));
    leading = leading.substring(0, leading.length - 2);
  }
  groups.insert(0, leading);
  return '$sign₹${groups.join(',')},$lastThree';
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final color = _quotationStatusColor(normalized);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _quotationStatusLabel(normalized),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FtCard(
        child: Column(
          children: [
            const FtAppIcon(Icons.cloud_off_outlined, color: Colors.deepOrange),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            TextButton.icon(
              onPressed: onRetry,
              icon: const FtAppIcon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
}

class _QuotationEditorPage extends StatefulWidget {
  const _QuotationEditorPage({
    this.onOpenProfile,
    this.quotation,
  });

  final VoidCallback? onOpenProfile;
  final QuotationItem? quotation;

  @override
  State<_QuotationEditorPage> createState() => _QuotationEditorPageState();
}

class _QuotationEditorPageState extends State<_QuotationEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _customer = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _discount = TextEditingController(text: '0');
  final _gstPercent = TextEditingController(text: '18');
  final _proposalSubtitle = TextEditingController(
    text: 'A unified platform to manage your people, customers, and business.',
  );
  final _companyName = TextEditingController();
  final _companyWebsite = TextEditingController();
  final _companyMobile = TextEditingController();
  final _companyEmail = TextEditingController();
  final _relatedDeal = TextEditingController();
  final List<TextEditingController> _terms = [
    TextEditingController(
      text: 'This proposal is valid for 30 days from the date of issue.',
    ),
    TextEditingController(text: 'Prices are exclusive of applicable taxes.'),
  ];
  final List<_QuotationLineDraft> _lines = [];
  List<DistributorItem> _clients = [];
  List<LeadItem> _leads = [];
  DistributorItem? _selectedClient;
  String? _selectedContact;
  String? _selectedLeadId;
  bool _loadingLeads = true;
  String? _leadLoadError;
  DateTime _quotationDate = DateUtils.dateOnly(DateTime.now());
  late DateTime _validUntil = _quotationDate.add(const Duration(days: 30));
  late final String _quotationNumber = _metadataValue(
    widget.quotation?.description ?? '',
    'Quotation No.',
    fallback:
        'QT-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
  );
  bool _isDownloading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final quotation = widget.quotation;
    if (quotation == null) {
      _lines.add(
        _QuotationLineDraft(
          description: 'Implementation & Support',
          unitPrice: '20000',
        ),
      );
    } else {
      _title.text = quotation.title;
      _customer.text = quotation.customerName;
      _description.text =
          _descriptionPart(quotation.description, 'Internal Notes');
      _proposalSubtitle.text =
          _descriptionPart(quotation.description, 'Proposal Subtitle');
      _quotationDate = _parseQuotationDate(
            _metadataValue(quotation.description, 'Quotation Date'),
          ) ??
          _quotationDate;
      _validUntil = _parseQuotationDate(
            _metadataValue(quotation.description, 'Valid Until'),
          ) ??
          _validUntil;
      final savedDeal =
          _metadataValue(quotation.description, 'Related Deal').trim();
      _relatedDeal.text = savedDeal == 'None' ? '' : savedDeal;
      _selectedLeadId =
          _metadataValue(quotation.description, 'Related Lead ID').trim();
      if (_selectedLeadId?.isEmpty == true) _selectedLeadId = null;
      _gstPercent.text = quotation.gstPercent.toStringAsFixed(0);
      if (quotation.lines.isNotEmpty) {
        _discount.text =
            quotation.lines.first.discountPercent.toStringAsFixed(0);
      }
      _lines.addAll(
        quotation.lines.map(
          (line) => _QuotationLineDraft(
            description: line.description,
            quantity: line.quantity.toString(),
            unitPrice: line.unitPrice.toString(),
          ),
        ),
      );
      final savedTerms =
          _descriptionPart(quotation.description, 'Terms & Conditions')
              .split('\n')
              .map((term) => term.replaceFirst(RegExp(r'^•\s*'), '').trim())
              .where((term) => term.isNotEmpty)
              .toList();
      if (savedTerms.isNotEmpty) {
        for (final term in _terms) {
          term.dispose();
        }
        _terms
          ..clear()
          ..addAll(savedTerms.map((term) => TextEditingController(text: term)));
      }
      for (final entry in _descriptionPart(
        quotation.description,
        'Company Details',
      ).split('\n')) {
        final separator = entry.indexOf(':');
        if (separator < 0) continue;
        final label = entry.substring(0, separator).trim();
        final value = entry.substring(separator + 1).trim();
        switch (label) {
          case 'Company':
            _companyName.text = value;
            break;
          case 'Website':
            _companyWebsite.text = value;
            break;
          case 'Mobile':
            _companyMobile.text = value;
            break;
          case 'Email':
            _companyEmail.text = value;
            break;
        }
      }
    }
    _loadClients();
    _loadRelatedLeads();
  }

  Future<void> _loadClients() async {
    final result = await DistributorsRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (clients) => setState(() {
        _clients = clients;
        if (widget.quotation != null) {
          for (final client in clients) {
            if (client.name.trim().toLowerCase() ==
                widget.quotation!.customerName.trim().toLowerCase()) {
              _selectedClient = client;
              final savedContact = _metadataValue(
                widget.quotation!.description,
                'Contact',
              );
              _selectedContact = _contactFor(client, preferred: savedContact);
              break;
            }
          }
        }
      }),
      err: (_) {},
    );
  }

  Future<void> _loadRelatedLeads() async {
    final result = await LeadsRepository().list();
    if (!mounted) return;
    result.when(
      ok: (leads) => setState(() {
        _leads = leads;
        _loadingLeads = false;
        _leadLoadError = null;
      }),
      err: (message) => setState(() {
        _loadingLeads = false;
        _leadLoadError = message;
      }),
    );
  }

  Future<void> _addRelatedLead() async {
    final lead = await Navigator.of(context).push<LeadItem>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => LeadEditorPage(
          canAssign: false,
          employees: const [],
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (lead == null || !mounted) return;
    setState(() {
      _leads.insert(0, lead);
      _selectedLeadId = lead.id;
      _leadLoadError = null;
    });
  }

  String get _selectedLeadLabel {
    for (final lead in _leads) {
      if (lead.id == _selectedLeadId) {
        return [
          lead.companyName,
          if (lead.contactName.trim().isNotEmpty) lead.contactName,
        ].join(' · ');
      }
    }
    return _metadataValue(
      widget.quotation?.description ?? '',
      'Related Lead',
      fallback: 'None',
    );
  }

  String? _contactFor(
    DistributorItem client, {
    String? preferred,
  }) {
    final contacts = [client.mobile, client.email]
        .where((value) => value.trim().isNotEmpty)
        .toList();
    if (preferred != null && contacts.contains(preferred)) return preferred;
    return contacts.isEmpty ? null : contacts.first;
  }

  double get _subtotal => _lines.fold<double>(
        0,
        (sum, line) =>
            sum +
            ((double.tryParse(line.quantity.text.trim()) ?? 0) *
                (double.tryParse(line.unitPrice.text.trim()) ?? 0)),
      );
  double get _discountValue =>
      (double.tryParse(_discount.text.trim()) ?? 0).clamp(0, 100).toDouble();
  double get _gstValue =>
      (double.tryParse(_gstPercent.text.trim()) ?? 0).clamp(0, 100).toDouble();
  double get _discountAmount => _subtotal * _discountValue / 100;
  double get _taxableSubtotal => _subtotal - _discountAmount;
  double get _gst => _taxableSubtotal * _gstValue / 100;
  double get _total => _taxableSubtotal + _gst;

  void _addLine() => setState(() => _lines.add(_QuotationLineDraft()));

  void _removeLine(int index) {
    setState(() {
      final removed = _lines.removeAt(index);
      removed.dispose();
    });
  }

  void _addTerm() => setState(() => _terms.add(TextEditingController()));

  void _removeTerm(int index) {
    if (_terms.length <= 1) return;
    setState(() {
      _terms.removeAt(index).dispose();
    });
  }

  Future<void> _selectDate({required bool validUntil}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: validUntil ? _validUntil : _quotationDate,
      firstDate: validUntil ? _quotationDate : DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (validUntil) {
        _validUntil = selected;
      } else {
        _quotationDate = selected;
        if (_validUntil.isBefore(selected)) {
          _validUntil = selected.add(const Duration(days: 30));
        }
      }
    });
  }

  String _dateLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')} '
      '${_monthNames[date.month - 1]} ${date.year}';

  String get _savedDescription {
    final sections = <String>[
      if (_description.text.trim().isNotEmpty)
        'Internal Notes\n${_description.text.trim()}',
      if (_proposalSubtitle.text.trim().isNotEmpty)
        'Proposal Subtitle\n${_proposalSubtitle.text.trim()}',
      'Quotation No. $_quotationNumber',
      'Quotation Date ${_dateLabel(_quotationDate)}',
      'Valid Until ${_dateLabel(_validUntil)}',
      if (_selectedContact?.trim().isNotEmpty == true)
        'Contact $_selectedContact',
      'Related Deal ${_relatedDeal.text.trim().isEmpty ? 'None' : _relatedDeal.text.trim()}',
      'Related Lead ${_selectedLeadId == null ? 'None' : _selectedLeadLabel}',
      if (_selectedLeadId != null) 'Related Lead ID $_selectedLeadId',
      if (_terms.any((term) => term.text.trim().isNotEmpty))
        'Terms & Conditions\n${_terms.where((term) => term.text.trim().isNotEmpty).map((term) => '• ${term.text.trim()}').join('\n')}',
      if (_companyName.text.trim().isNotEmpty ||
          _companyWebsite.text.trim().isNotEmpty ||
          _companyMobile.text.trim().isNotEmpty ||
          _companyEmail.text.trim().isNotEmpty)
        'Company Details\n${[
          if (_companyName.text.trim().isNotEmpty)
            'Company: ${_companyName.text.trim()}',
          if (_companyWebsite.text.trim().isNotEmpty)
            'Website: ${_companyWebsite.text.trim()}',
          if (_companyMobile.text.trim().isNotEmpty)
            'Mobile: ${_companyMobile.text.trim()}',
          if (_companyEmail.text.trim().isNotEmpty)
            'Email: ${_companyEmail.text.trim()}',
        ].join('\n')}',
    ];
    return sections.join('\n\n');
  }

  Future<void> _downloadDraft() async {
    if (_selectedClient == null || _title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter a subject and choose a client first.')),
      );
      return;
    }
    setState(() => _isDownloading = true);
    try {
      final lines = _lines.map((line) {
        final quantity = double.tryParse(line.quantity.text.trim()) ?? 0;
        final price = double.tryParse(line.unitPrice.text.trim()) ?? 0;
        final amount = quantity * price * (1 - _discountValue / 100);
        return '${line.description.text.trim()}  |  $quantity x '
            '${_formatRupees(price)}  |  ${_formatRupees(amount)}';
      }).join('\n');
      final contents = [
        'QUOTATION $_quotationNumber',
        'Subject: ${_title.text.trim()}',
        'Client: ${_selectedClient?.name ?? _customer.text.trim()}',
        'Quotation Date: ${_dateLabel(_quotationDate)}',
        'Valid Until: ${_dateLabel(_validUntil)}',
        '',
        'Items',
        lines,
        '',
        'Subtotal: ${_formatRupees(_subtotal)}',
        'Discount (${_discountValue.toStringAsFixed(0)}%): -${_formatRupees(_discountAmount)}',
        'GST (${_gstValue.toStringAsFixed(0)}%): ${_formatRupees(_gst)}',
        'Total: ${_formatRupees(_total)}',
        '',
        _savedDescription,
      ].join('\n');
      final path = await FileSaver.instance.saveAs(
        name: _quotationNumber.toLowerCase(),
        bytes: Uint8List.fromList(utf8.encode(contents)),
        fileExtension: 'txt',
        mimeType: MimeType.text,
        dialogTitle: 'Download quotation draft',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            path == null
                ? 'Quotation download cancelled.'
                : 'Quotation downloaded.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not download quotation: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _showClientSelector() async {
    if (_clients.isEmpty) return;
    final selected = await showModalBottomSheet<DistributorItem>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            const Text(
              'Select client',
              style: TextStyle(
                color: _quotationInk,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            for (final client in _clients)
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: _quotationBlueSoft,
                  foregroundColor: _quotationBlue,
                  child: FtAppIcon(Icons.apartment_rounded),
                ),
                title: Text(client.name),
                subtitle: Text(
                  [
                    client.address,
                    client.city,
                  ].where((value) => value.trim().isNotEmpty).join(', '),
                ),
                onTap: () => Navigator.of(sheetContext).pop(client),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedClient = selected;
      _customer.text = selected.name;
      _selectedContact = _contactFor(selected);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedClient == null) {
      setState(() => _error = 'Choose a client for this quotation.');
      return;
    }
    if (_lines.isEmpty) {
      setState(() => _error = 'Add at least one item to this quotation.');
      return;
    }
    final lines = <QuotationLine>[];
    for (final draft in _lines) {
      final quantity = double.tryParse(draft.quantity.text.trim());
      final unitPrice = double.tryParse(draft.unitPrice.text.trim());
      if (quantity == null ||
          unitPrice == null ||
          !quantity.isFinite ||
          !unitPrice.isFinite ||
          quantity <= 0 ||
          unitPrice < 0) {
        setState(() => _error = 'Enter a valid quantity and unit price.');
        return;
      }
      lines.add(
        QuotationLine(
          description: draft.description.text.trim(),
          quantity: quantity,
          unitPrice: unitPrice,
          discountPercent: _discountValue,
        ),
      );
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final repository = QuotationsRepository();
    final result = widget.quotation == null
        ? await repository.create(
            customerName: _customer.text,
            title: _title.text,
            lines: lines,
            description: _savedDescription,
            gstPercent: _gstValue,
          )
        : await repository.updateDraft(
            quotationId: widget.quotation!.id,
            customerName: _customer.text,
            title: _title.text,
            lines: lines,
            description: _savedDescription,
            gstPercent: _gstValue,
          );
    if (!mounted) return;
    result.when(
      ok: (quotation) async {
        if (!mounted) return;
        if (widget.quotation != null) {
          Navigator.of(context).pop(true);
          return;
        }
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => _QuotationDetailsPage(
              onOpenProfile: widget.onOpenProfile,
              quotation: quotation,
            ),
          ),
        );
        if (mounted) Navigator.of(context).pop(true);
      },
      err: (message) => setState(() {
        _saving = false;
        _error = message;
      }),
    );
  }

  @override
  void dispose() {
    _customer.dispose();
    _title.dispose();
    _description.dispose();
    _discount.dispose();
    _gstPercent.dispose();
    _proposalSubtitle.dispose();
    _companyName.dispose();
    _companyWebsite.dispose();
    _companyMobile.dispose();
    _companyEmail.dispose();
    _relatedDeal.dispose();
    for (final term in _terms) {
      term.dispose();
    }
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        toolbarHeight: 82,
        centerTitle: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: const Color(0xFF111827),
        iconTheme: const IconThemeData(color: _quotationBlue),
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const FtAppIcon(Icons.arrow_back_rounded),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: _quotationBlueSoft,
              child: FtAppIcon(
                Icons.description_outlined,
                color: _quotationBlue,
              ),
            ),
            SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Create Quotation',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize: 17,
                    ),
                  ),
                  Text(
                    'Create and customize a professional quotation',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF66758B),
                      fontSize: 10,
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
              avatarBackgroundColor: Colors.white,
              avatarForegroundColor: _quotationBlue,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _quotationBorder),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x100D2440),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          FtAppIcon(Icons.description_outlined,
                              color: _quotationBlue),
                          SizedBox(width: 8),
                          Text(
                            'Quotation Details',
                            style: TextStyle(
                              color: _quotationInk,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Spacer(),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _title,
                        decoration: const InputDecoration(
                          labelText: 'Subject *',
                          hintText: 'e.g. Annual support plan',
                          prefixIcon: FtAppIcon(Icons.description_outlined),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter a quotation subject'
                                : null,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Client *',
                        style: TextStyle(
                          color: _quotationInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7F9FD),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              radius: 19,
                              backgroundColor: _quotationBlueSoft,
                              foregroundColor: _quotationBlue,
                              child: FtAppIcon(
                                Icons.apartment_rounded,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _selectedClient?.name ??
                                        (_customer.text.isEmpty
                                            ? 'Select client'
                                            : _customer.text),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _quotationInk,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (_selectedClient != null)
                                    Text(
                                      [
                                        _selectedClient!.address,
                                        _selectedClient!.city,
                                      ]
                                          .where(
                                            (value) => value.trim().isNotEmpty,
                                          )
                                          .join(', '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: _quotationMuted,
                                        fontSize: 10,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed:
                                  _saving ? null : () => _showClientSelector(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _quotationBlue,
                                side: const BorderSide(
                                  color: Color(0xFF9EC1FF),
                                ),
                                minimumSize: const Size(64, 34),
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              child: const Text(
                                'Change',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_selectedClient != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            if (_selectedClient!.mobile.trim().isNotEmpty)
                              _QuotationClientDetail(
                                icon: Icons.phone_outlined,
                                value: _selectedClient!.mobile,
                              ),
                            if (_selectedClient!.email.trim().isNotEmpty)
                              _QuotationClientDetail(
                                icon: Icons.mail_outline_rounded,
                                value: _selectedClient!.email,
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String?>(
                        initialValue: _selectedContact,
                        isExpanded: true,
                        decoration: _quotationEditorFieldDecoration(
                          label: 'Contact',
                          helperText: _selectedClient == null
                              ? 'Select a client first'
                              : null,
                          prefixIcon: Padding(
                            padding: EdgeInsetsDirectional.fromSTEB(
                              12,
                              0,
                              8,
                              0,
                            ),
                            child: FtAppIcon(
                              Icons.person_outline_rounded,
                              size: 18,
                            ),
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 42,
                            minHeight: 48,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Select contact'),
                          ),
                          if (_selectedClient?.mobile.trim().isNotEmpty == true)
                            DropdownMenuItem<String?>(
                              value: _selectedClient!.mobile,
                              child: Text(
                                _selectedClient!.mobile,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          if (_selectedClient?.email.trim().isNotEmpty ==
                                  true &&
                              _selectedClient!.email != _selectedClient!.mobile)
                            DropdownMenuItem<String?>(
                              value: _selectedClient!.email,
                              child: Text(
                                _selectedClient!.email,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _selectedClient == null
                            ? null
                            : (value) =>
                                setState(() => _selectedContact = value),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _relatedDeal,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _quotationEditorFieldDecoration(
                          label: 'Related Deal',
                          hintText: 'Enter a deal name (optional)',
                          prefixIcon: const FtAppIcon(Icons.handshake_outlined),
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String?>(
                        initialValue: _selectedLeadId,
                        isExpanded: true,
                        decoration: _quotationEditorFieldDecoration(
                          label: 'Related Lead',
                          helperText: _leadLoadError == null
                              ? (_loadingLeads
                                  ? 'Loading leads…'
                                  : _leads.isEmpty
                                      ? 'No leads available yet'
                                      : null)
                              : null,
                          errorText: _leadLoadError,
                          errorMaxLines: 2,
                          prefixIcon: const FtAppIcon(Icons.groups_outlined),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('No related lead'),
                          ),
                          if (_selectedLeadId != null &&
                              !_leads.any((lead) => lead.id == _selectedLeadId))
                            DropdownMenuItem<String?>(
                              value: _selectedLeadId,
                              child: Text(
                                _selectedLeadLabel,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ..._leads.map(
                            (lead) => DropdownMenuItem<String?>(
                              value: lead.id,
                              child: Text(
                                [
                                  lead.companyName,
                                  if (lead.contactName.trim().isNotEmpty)
                                    lead.contactName,
                                ].join(' · '),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: _loadingLeads
                            ? null
                            : (value) =>
                                setState(() => _selectedLeadId = value),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _saving ? null : _addRelatedLead,
                          icon:
                              const FtAppIcon(Icons.person_add_alt_1, size: 17),
                          label: const Text('Add a lead'),
                        ),
                      ),
                      const SizedBox(height: 6),
                      _QuotationDateField(
                        label: 'Quotation Date *',
                        value: _dateLabel(_quotationDate),
                        onTap: () => _selectDate(validUntil: false),
                      ),
                      const SizedBox(height: 12),
                      _QuotationDateField(
                        label: 'Valid Until *',
                        value: _dateLabel(_validUntil),
                        onTap: () => _selectDate(validUntil: true),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: _quotationNumber,
                        readOnly: true,
                        decoration: _quotationEditorFieldDecoration(
                          label: 'Quotation No. *',
                          prefixIcon: const FtAppIcon(Icons.tag_rounded),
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
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _quotationBorder),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x100D2440),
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
                          const Text(
                            'Items',
                            style: TextStyle(
                              color: _quotationInk,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Spacer(),
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _addLine,
                            icon: const FtAppIcon(Icons.add, size: 17),
                            label: const Text('Add Line'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            SizedBox(width: 20, child: Text('#')),
                            SizedBox(width: 5),
                            Expanded(child: Text('Description')),
                            SizedBox(width: 48, child: Text('Qty')),
                            SizedBox(width: 82, child: Text('Rate (₹)')),
                            SizedBox(width: 30),
                          ],
                        ),
                      ),
                      const Divider(height: 12),
                      ...List.generate(
                        _lines.length,
                        (index) => _QuotationLineCard(
                          key: ObjectKey(_lines[index]),
                          index: index,
                          draft: _lines[index],
                          canRemove: true,
                          onRemove: () => _removeLine(index),
                          onChanged: () => setState(() {}),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _discount,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Discount (%)',
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                              validator: _percentage,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: _gstPercent,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'GST (%)',
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                              validator: _percentage,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Amount (₹)',
                                isDense: true,
                              ),
                              child: Text(
                                _formatRupees(_total),
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  color: _quotationInk,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(),
                      _AmountRow(
                        label: 'Subtotal',
                        value: _subtotal,
                        bold: false,
                      ),
                      _AmountRow(
                        label:
                            'Discount (${_discountValue.toStringAsFixed(0)}%)',
                        value: -_discountAmount,
                        bold: false,
                      ),
                      _AmountRow(
                        label: 'GST (${_gstValue.toStringAsFixed(0)}%)',
                        value: _gst,
                        bold: false,
                      ),
                      _AmountRow(
                        label: 'Total Amount',
                        value: _total,
                        bold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _QuotationProposalSection(
                  title: 'Internal Notes',
                  icon: Icons.description_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      TextFormField(
                        controller: _description,
                        decoration: const InputDecoration(
                          hintText:
                              'Add internal notes (not shown to client)...',
                          alignLabelWithHint: true,
                        ),
                        minLines: 2,
                        maxLines: 3,
                        maxLength: 500,
                        onChanged: (_) => setState(() {}),
                      ),
                      Text(
                        '${_description.text.length}/500',
                        style: const TextStyle(
                          color: Color(0xFF60708E),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _QuotationProposalSection(
                  title: 'Proposal Content',
                  icon: Icons.description_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Subtitle',
                        style: TextStyle(
                          color: _quotationInk,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      TextFormField(
                        controller: _proposalSubtitle,
                        decoration: const InputDecoration(
                          hintText: 'Add a short proposal subtitle',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Terms & Conditions',
                              style: TextStyle(
                                color: _quotationInk,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _saving ? null : _addTerm,
                            icon: const FtAppIcon(Icons.add_rounded, size: 17),
                            label: const Text('Add Term'),
                          ),
                        ],
                      ),
                      for (var index = 0; index < _terms.length; index++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              const FtAppIcon(
                                Icons.drag_indicator_rounded,
                                color: Color(0xFF66758B),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: TextFormField(
                                  controller: _terms[index],
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    hintText: 'Enter a term or condition',
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove term',
                                onPressed: () => _removeTerm(index),
                                icon: const FtAppIcon(
                                  Icons.delete_outline_rounded,
                                  color: Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _QuotationProposalSection(
                  title: 'Proposal Client Details',
                  icon: Icons.groups_rounded,
                  child: Text(
                    _selectedClient == null
                        ? 'Select a client to show their saved details here.'
                        : [
                            _selectedClient!.name,
                            _selectedClient!.address,
                            _selectedClient!.city,
                            _selectedClient!.mobile,
                            _selectedClient!.email,
                          ]
                            .where((value) => value.trim().isNotEmpty)
                            .join(' · '),
                    style: const TextStyle(
                      color: Color(0xFF60708E),
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _QuotationProposalSection(
                  title: 'Your Company Details (on Proposal)',
                  icon: Icons.business_rounded,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _companyName,
                              decoration: const InputDecoration(
                                labelText: 'Company Name',
                                prefixIcon: FtAppIcon(Icons.business_outlined),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: _companyWebsite,
                              keyboardType: TextInputType.url,
                              decoration: const InputDecoration(
                                labelText: 'Website',
                                prefixIcon: FtAppIcon(Icons.language_rounded),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _companyMobile,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Mobile Number',
                                prefixIcon: FtAppIcon(Icons.phone_outlined),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: _companyEmail,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon:
                                    FtAppIcon(Icons.mail_outline_rounded),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFCF123C)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(top: BorderSide(color: Color(0xFFDCE4F0))),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 11,
                child: _QuotationActionButton(
                  label: 'Cancel',
                  onPressed:
                      _saving ? null : () => Navigator.of(context).maybePop(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 13,
                child: _QuotationActionButton(
                  label: _saving ? 'Saving…' : 'Save as Draft',
                  icon: Icons.description_outlined,
                  isLoading: _saving,
                  onPressed: _saving ? null : _save,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 12,
                child: _QuotationActionButton(
                  label: 'Download',
                  icon: Icons.download_rounded,
                  isLoading: _isDownloading,
                  isPrimary: true,
                  onPressed: _isDownloading || _saving ? null : _downloadDraft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuotationActionButton extends StatelessWidget {
  const _QuotationActionButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.isPrimary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final style = isPrimary
        ? FilledButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: _quotationBlue,
            minimumSize: const Size.fromHeight(50),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          )
        : OutlinedButton.styleFrom(
            foregroundColor: _quotationInk,
            minimumSize: const Size.fromHeight(50),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            side: const BorderSide(color: _quotationBorder),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          );
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: isPrimary ? Colors.white : _quotationBlue,
            ),
          )
        else if (icon != null)
          FtAppIcon(icon, size: 18),
        if (icon != null || isLoading) const SizedBox(width: 5),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
    return isPrimary
        ? FilledButton(
            onPressed: onPressed,
            style: style,
            child: child,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: style,
            child: child,
          );
  }
}

const _monthNames = [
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
];

String? _percentage(String? value) {
  final number = double.tryParse((value ?? '').trim());
  if (number == null || !number.isFinite || number < 0 || number > 100) {
    return 'Enter a value from 0 to 100';
  }
  return null;
}

class _QuotationDateField extends StatelessWidget {
  const _QuotationDateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: _quotationEditorFieldDecoration(
            label: label,
            prefixIcon: const FtAppIcon(Icons.calendar_month_outlined),
            suffixIcon: const FtAppIcon(Icons.arrow_drop_down_rounded),
          ),
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
}

InputDecoration _quotationEditorFieldDecoration({
  required String label,
  String? hintText,
  String? helperText,
  String? errorText,
  int? errorMaxLines,
  Widget? prefixIcon,
  Widget? suffixIcon,
  BoxConstraints? prefixIconConstraints,
}) =>
    InputDecoration(
      labelText: label,
      hintText: hintText,
      helperText: helperText,
      errorText: errorText,
      errorMaxLines: errorMaxLines,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 18,
      ),
      prefixIcon: prefixIcon,
      prefixIconConstraints: prefixIconConstraints,
      suffixIcon: suffixIcon,
    );

class _QuotationProposalSection extends StatelessWidget {
  const _QuotationProposalSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _quotationBorder),
          boxShadow: const [
            BoxShadow(
              color: Color(0x100D2440),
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
                CircleAvatar(
                  radius: 17,
                  backgroundColor: const Color(0xFFEAF2FF),
                  foregroundColor: _quotationBlue,
                  child: FtAppIcon(icon, size: 19),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: _quotationInk,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class _QuotationClientDetail extends StatelessWidget {
  const _QuotationClientDetail({
    required this.icon,
    required this.value,
  });

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FtAppIcon(icon, size: 15, color: _quotationBlue),
          const SizedBox(width: 5),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF334155),
              fontSize: 11,
            ),
          ),
        ],
      );
}

class _QuotationDetailsPage extends StatefulWidget {
  const _QuotationDetailsPage({
    required this.quotation,
    this.onOpenProfile,
  });

  final QuotationItem quotation;
  final VoidCallback? onOpenProfile;

  @override
  State<_QuotationDetailsPage> createState() => _QuotationDetailsPageState();
}

class _QuotationDetailsPageState extends State<_QuotationDetailsPage> {
  bool _sending = false;
  String? _error;
  late QuotationItem _quotation = widget.quotation;

  String get _proposalSubtitle {
    final saved = _descriptionPart(_quotation.description, 'Proposal Subtitle');
    if (saved.isNotEmpty) return saved;
    return _quotation.description.contains('Internal Notes\n') ||
            _quotation.description.contains('Quotation No. ')
        ? ''
        : _quotation.description;
  }

  List<String> get _terms {
    final saved =
        _descriptionPart(_quotation.description, 'Terms & Conditions');
    if (saved.isEmpty) return const [];
    return saved
        .split('\n')
        .map((term) => term.replaceFirst(RegExp(r'^•\s*'), '').trim())
        .where((term) => term.isNotEmpty)
        .toList();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await QuotationsRepository().send(_quotation.id);
    if (!mounted) return;
    result.when(
      ok: (quotation) => setState(() {
        _quotation = quotation;
        _sending = false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quotation sent successfully.')),
        );
      }),
      err: (message) => setState(() {
        _sending = false;
        _error = message;
      }),
    );
  }

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _QuotationEditorPage(
          quotation: _quotation,
          onOpenProfile: widget.onOpenProfile,
        ),
      ),
    );
    if (saved != true || !mounted) return;
    final result = await QuotationsRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (quotations) {
        final updated = quotations.where((item) => item.id == _quotation.id);
        if (updated.isEmpty) {
          setState(() => _error = 'Updated quotation could not be reloaded.');
          return;
        }
        setState(() {
          _quotation = updated.first;
          _error = null;
        });
      },
      err: (message) => setState(() => _error = message),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: _quotationInk,
          iconTheme: const IconThemeData(color: _quotationBlue),
          elevation: 0,
          leading: IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const FtAppIcon(Icons.arrow_back_rounded),
          ),
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FtAppIcon(Icons.location_on_rounded,
                  size: 34, color: _quotationBlue),
              SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fildo',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                  ),
                  Text('by OnTym', style: TextStyle(fontSize: 11)),
                ],
              ),
            ],
          ),
          actions: [
            if (widget.onOpenProfile != null)
              FtProfileMenuButton(
                displayName: FtSupabase.user?.email ?? 'Employee',
                onOpenProfile: widget.onOpenProfile!,
                avatarBackgroundColor: Colors.white,
                avatarForegroundColor: _quotationBlue,
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
              children: [
                _QuotationDraftHero(isSent: _quotation.status == 'sent'),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  decoration: _draftPanelDecoration(),
                  child: Column(
                    children: [
                      const _DraftPanelHeading(
                        title: 'Quotation Details',
                        icon: Icons.description_outlined,
                      ),
                      const Divider(height: 20, color: Color(0xFFDCE6F5)),
                      _SentSummaryRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Client',
                        value: _quotation.customerName,
                      ),
                      _SentSummaryRow(
                        icon: Icons.sell_outlined,
                        label: 'Title',
                        value: _quotation.title,
                      ),
                      if (_proposalSubtitle.isNotEmpty)
                        _SentSummaryRow(
                          icon: Icons.notes_rounded,
                          label: 'Description',
                          value: _proposalSubtitle,
                        ),
                      _SentSummaryRow(
                        icon: Icons.tag_rounded,
                        label: 'Quotation No.',
                        value: _metadataValue(
                          _quotation.description,
                          'Quotation No.',
                          fallback: _quotation.id.substring(
                            0,
                            _quotation.id.length > 8 ? 8 : _quotation.id.length,
                          ),
                        ),
                      ),
                      _SentSummaryRow(
                        icon: Icons.calendar_month_outlined,
                        label: 'Quotation Date',
                        value: _metadataValue(
                          _quotation.description,
                          'Quotation Date',
                          fallback: _dateForDisplay(_quotation.createdAt),
                        ),
                      ),
                      _SentSummaryRow(
                        icon: Icons.calendar_month_outlined,
                        label: 'Valid Until',
                        value: _metadataValue(
                          _quotation.description,
                          'Valid Until',
                          fallback: 'Not specified',
                        ),
                      ),
                      _SentSummaryRow(
                        icon: Icons.phone_outlined,
                        label: 'Contact',
                        value: _metadataValue(
                          _quotation.description,
                          'Contact',
                          fallback: 'Not specified',
                        ),
                      ),
                      _SentSummaryRow(
                        icon: Icons.handshake_outlined,
                        label: 'Related Deal',
                        value: _metadataValue(
                          _quotation.description,
                          'Related Deal',
                          fallback: 'None',
                        ),
                      ),
                      _SentSummaryRow(
                        icon: Icons.groups_outlined,
                        label: 'Related Lead',
                        value: _metadataValue(
                          _quotation.description,
                          'Related Lead',
                          fallback: 'None',
                        ),
                      ),
                      _SentSummaryRow(
                        icon: Icons.layers_outlined,
                        label: 'Status',
                        value: _quotation.status == 'sent' ? 'Sent' : 'Draft',
                        badge: true,
                      ),
                    ],
                  ),
                ),
                if (_terms.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: _draftPanelDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _DraftPanelHeading(
                          title: 'Terms & Conditions',
                          icon: Icons.description_outlined,
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _quotationBlueSoft,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final term in _terms)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(top: 6),
                                        child: FtAppIcon(
                                          Icons.circle,
                                          size: 7,
                                          color: _quotationBlue,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          term,
                                          style: const TextStyle(
                                            color: _quotationInk,
                                            fontSize: 13,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFCF123C)),
                  ),
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(top: BorderSide(color: _quotationBorder)),
            ),
            child: Row(
              children: [
                if (_quotation.status == 'draft') ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _sending ? null : _edit,
                      icon: const FtAppIcon(Icons.edit_outlined),
                      label: const Text('Edit Quotation'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _quotationBlue,
                        minimumSize: const Size.fromHeight(54),
                        side: const BorderSide(color: _quotationBlue),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        _quotation.status == 'sent' || _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const FtAppIcon(Icons.send_rounded),
                    label: Text(
                      _sending
                          ? 'Sending…'
                          : _quotation.status == 'sent'
                              ? 'Quotation Sent'
                              : 'Send Quotation',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: _quotationBlue,
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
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

BoxDecoration _draftPanelDecoration() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE7EEF9)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x10145DBB),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    );

String _dateForDisplay(String value) {
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return 'Not specified';
  return '${date.day.toString().padLeft(2, '0')} '
      '${_monthNames[date.month - 1]} ${date.year}';
}

class _DraftPanelHeading extends StatelessWidget {
  const _DraftPanelHeading({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: _quotationBlueSoft,
            foregroundColor: _quotationBlue,
            child: FtAppIcon(icon, size: 20),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              color: _quotationInk,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
}

class _QuotationDraftHero extends StatelessWidget {
  const _QuotationDraftHero({required this.isSent});

  final bool isSent;

  @override
  Widget build(BuildContext context) => Container(
        height: 164,
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _quotationBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: isSent
                        ? const Color(0xFFD9F6E8)
                        : const Color(0xFFDDF6EB),
                    foregroundColor: const Color(0xFF13985A),
                    child: const FtAppIcon(Icons.check_rounded, size: 30),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isSent ? 'Quotation Sent' : 'Quotation Draft',
                    style: const TextStyle(
                      color: _quotationInk,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isSent
                        ? 'Your quotation has been sent.'
                        : 'Quotation saved as draft.\nSend it when ready.',
                    style: const TextStyle(
                      color: _quotationMuted,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const _QuotationDocumentIllustration(),
          ],
        ),
      );
}

class _QuotationDocumentIllustration extends StatelessWidget {
  const _QuotationDocumentIllustration();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 104,
        height: 118,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: .08,
              child: Container(
                width: 74,
                height: 94,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _quotationBorder, width: 1),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33145DBB),
                      blurRadius: 10,
                      offset: Offset(3, 5),
                    ),
                  ],
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quotation',
                      style: TextStyle(
                        color: _quotationBlue,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 9),
                    Divider(height: 3, thickness: 3, color: Color(0xFFB6D2FA)),
                    SizedBox(height: 6),
                    Divider(height: 3, thickness: 3, color: Color(0xFFB6D2FA)),
                    SizedBox(height: 6),
                    Divider(
                      height: 3,
                      thickness: 3,
                      endIndent: 12,
                      color: Color(0xFFB6D2FA),
                    ),
                  ],
                ),
              ),
            ),
            const Positioned(
              right: 1,
              bottom: 1,
              child: CircleAvatar(
                radius: 21,
                backgroundColor: _quotationBlue,
                foregroundColor: Colors.white,
                child: Text(
                  '₹',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      );
}

class _SentSummaryRow extends StatelessWidget {
  const _SentSummaryRow({
    required this.label,
    required this.value,
    this.icon,
    this.badge = false,
  });

  final String label;
  final String value;
  final IconData? icon;
  final bool badge;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFE3EAF5))),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              FtAppIcon(icon, color: _quotationBlue, size: 19),
              const SizedBox(width: 10),
            ],
            SizedBox(
              width: 126,
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF526783),
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ),
            Expanded(
              child: badge
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _quotationBlueSoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          value,
                          style: const TextStyle(
                            color: _quotationBlue,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    )
                  : Text(
                      value,
                      style: const TextStyle(
                        color: _quotationInk,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
            ),
          ],
        ),
      );
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.value,
    required this.bold,
  });

  final String label;
  final double value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: _quotationInk,
                  fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                  fontSize: bold ? 16 : 13,
                ),
              ),
            ),
            Text(
              value < 0
                  ? '-${_formatRupees(value.abs())}'
                  : _formatRupees(value),
              style: TextStyle(
                color: _quotationInk,
                fontWeight: FontWeight.w900,
                fontSize: bold ? 18 : 13,
              ),
            ),
          ],
        ),
      );
}

class _QuotationLineDraft {
  _QuotationLineDraft({
    String description = '',
    String quantity = '1',
    String unitPrice = '',
  })  : description = TextEditingController(text: description),
        quantity = TextEditingController(text: quantity),
        unitPrice = TextEditingController(text: unitPrice);

  final TextEditingController description;
  final TextEditingController quantity;
  final TextEditingController unitPrice;

  void dispose() {
    description.dispose();
    quantity.dispose();
    unitPrice.dispose();
  }
}

class _QuotationLineCard extends StatelessWidget {
  const _QuotationLineCard({
    super.key,
    required this.index,
    required this.draft,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
  });

  final int index;
  final _QuotationLineDraft draft;
  final bool canRemove;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F9FD),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 20,
              child: Text(
                '${index + 1}',
                style: const TextStyle(
                  color: _quotationInk,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: TextFormField(
                controller: draft.description,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Product or service',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                style: const TextStyle(
                  color: _quotationInk,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
                onChanged: (_) => onChanged(),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Required' : null,
              ),
            ),
            SizedBox(
              width: 48,
              child: TextFormField(
                controller: draft.quantity,
                textAlign: TextAlign.center,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Qty',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                style: const TextStyle(
                  color: _quotationInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
                onChanged: (_) => onChanged(),
                validator: _quantity,
              ),
            ),
            SizedBox(
              width: 82,
              child: TextFormField(
                controller: draft.unitPrice,
                textAlign: TextAlign.right,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  isDense: true,
                  prefixText: '₹ ',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                style: const TextStyle(
                  color: _quotationInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
                onChanged: (_) => onChanged(),
                validator: _price,
              ),
            ),
            if (canRemove)
              IconButton(
                onPressed: onRemove,
                tooltip: 'Remove item',
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints.tightFor(width: 30, height: 30),
                icon: const FtAppIcon(
                  Icons.delete_outline,
                  size: 17,
                  color: _quotationBlue,
                ),
              ),
          ],
        ),
      );

  String? _price(String? value) {
    final number = double.tryParse((value ?? '').trim());
    if (number == null || !number.isFinite || number < 0) {
      return 'Enter a valid price';
    }
    return null;
  }

  String? _quantity(String? value) {
    final number = double.tryParse((value ?? '').trim());
    if (number == null || !number.isFinite || number <= 0) {
      return 'Enter a valid quantity';
    }
    return null;
  }
}
