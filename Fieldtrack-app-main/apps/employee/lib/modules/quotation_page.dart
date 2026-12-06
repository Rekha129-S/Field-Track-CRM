import 'package:flutter/material.dart';
import 'package:ft_supabase/ft_supabase.dart';
import 'package:ft_ui/ft_ui.dart';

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
  bool _loading = true;
  String? _error;
  List<QuotationItem> _quotations = [];
  String _selectedStatus = 'all';

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _create();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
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
    final preview = !_loading && _quotations.isEmpty;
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
    final total = source.fold<double>(0, (sum, quote) => sum + quote.total);
    return Scaffold(
      backgroundColor: FtTheme.slate50,
      appBar: AppBar(
        title: const Text('Quotations'),
        actions: [
          if (widget.onOpenProfile != null)
            FtProfileMenuButton(
              displayName: FtSupabase.user?.email ?? 'Employee',
              onOpenProfile: widget.onOpenProfile!,
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            SizedBox(
              height: 70,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: statuses.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final status = statuses[index];
                  return FtCountFilterCard(
                    label: status.label,
                    count: counts[status.id] ?? 0,
                    selected: _selectedStatus == status.id,
                    onTap: () => setState(() => _selectedStatus = status.id),
                  );
                },
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: Color(0xFFCF123C)),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search quotations or customers',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (preview)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: FtStatusChip(
                  label: 'PREVIEW EXAMPLES · NOT SAVED',
                  ok: false,
                ),
              ),
            if (_error != null) _LoadError(message: _error!, onRetry: _load),
            FtCard(
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: FtTheme.emeraldSoft,
                    foregroundColor: FtTheme.emeraldDark,
                    child: Icon(Icons.request_quote_outlined),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your quotations',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${source.length} records · '
                          '₹${total.toStringAsFixed(2)} total',
                          style: const TextStyle(color: FtTheme.slate700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (visibleQuotations.isEmpty)
              const _NoMatchingQuotations()
            else
              ...visibleQuotations.map(
                (quote) => _QuotationCard(
                  quote: quote,
                  onDetails: () => _showDetails(quote, preview: preview),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

final _previewQuotations = <QuotationItem>[
  const QuotationItem(
    id: 'preview-quotation-metro',
    customerName: 'Metro Retail',
    title: 'Store launch supply',
    lines: [
      QuotationLine(
        description: 'Retail display units',
        quantity: 2,
        unitPrice: 120000,
      ),
    ],
    total: 240000,
    status: 'draft',
    createdAt: '2026-12-04T05:30:00Z',
  ),
  const QuotationItem(
    id: 'preview-quotation-nova',
    customerName: 'Nova Traders',
    title: 'Quarterly replenishment',
    lines: [
      QuotationLine(
        description: 'Starter inventory',
        quantity: 3,
        unitPrice: 25000,
      ),
    ],
    total: 75000,
    status: 'sent',
    createdAt: '2026-12-03T07:15:00Z',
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

class _NoMatchingQuotations extends StatelessWidget {
  const _NoMatchingQuotations();

  @override
  Widget build(BuildContext context) => const FtCard(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, color: FtTheme.slate700, size: 30),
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
  });

  final QuotationItem quote;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final created = DateTime.parse(quote.createdAt).toLocal();
    final date =
        '${created.day.toString().padLeft(2, '0')}/${created.month.toString().padLeft(2, '0')}/${created.year}';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FtTheme.cardRadius),
        side: const BorderSide(color: FtTheme.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    quote.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _StatusPill(status: quote.status),
                PopupMenuButton<String>(
                  tooltip: 'Quotation actions',
                  onSelected: (value) {
                    if (value == 'details') onDetails();
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'details',
                      child: Text('View details'),
                    ),
                  ],
                  icon: const Icon(Icons.more_vert_rounded),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              quote.customerName,
              style: const TextStyle(color: FtTheme.slate700),
            ),
            const Divider(height: 22),
            Row(
              children: [
                Icon(Icons.inventory_2_outlined,
                    size: 17, color: Colors.blueGrey.shade500),
                const SizedBox(width: 6),
                Text(
                  '${quote.lines.length} items · $date',
                  style: const TextStyle(color: FtTheme.slate700),
                ),
                const Spacer(),
                Text(
                  '₹${quote.total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: FtTheme.emeraldDark,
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    final color = switch (normalized) {
      'accepted' => const Color(0xFF15803D),
      'rejected' => const Color(0xFFB91C1C),
      'sent' => const Color(0xFF1D4ED8),
      _ => const Color(0xFF6B7280),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _quotationStatusLabel(normalized).toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          letterSpacing: .5,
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
            const Icon(Icons.cloud_off_outlined, color: Colors.deepOrange),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
}

class _QuotationEditorPage extends StatefulWidget {
  const _QuotationEditorPage({
    this.onOpenProfile,
  });

  final VoidCallback? onOpenProfile;

  @override
  State<_QuotationEditorPage> createState() => _QuotationEditorPageState();
}

class _QuotationEditorPageState extends State<_QuotationEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _customer = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final List<_QuotationLineDraft> _lines = [_QuotationLineDraft()];
  List<DistributorItem> _clients = [];
  DistributorItem? _selectedClient;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title.text = 'Enterprise Software Package';
    _description.text =
        'Customized software solution for business growth and efficiency.';
    _lines
      ..clear()
      ..addAll([
        _QuotationLineDraft(
          description: 'Premium Software License',
          unitPrice: '50000',
        ),
        _QuotationLineDraft(
          description: 'Implementation & Support',
          unitPrice: '20000',
        ),
      ]);
    _loadClients();
  }

  Future<void> _loadClients() async {
    final result = await DistributorsRepository().listMine();
    if (!mounted) return;
    result.when(
      ok: (clients) => setState(() {
        _clients = clients;
        if (_selectedClient == null && clients.isNotEmpty) {
          _selectedClient = clients.first;
          _customer.text = clients.first.name;
        }
      }),
      err: (_) {},
    );
  }

  double get _subtotal => _lines.fold<double>(
        0,
        (sum, line) =>
            sum +
            ((double.tryParse(line.quantity.text.trim()) ?? 0) *
                (double.tryParse(line.unitPrice.text.trim()) ?? 0)),
      );
  double get _gst => _subtotal * 0.18;
  double get _total => _subtotal + _gst;

  void _addLine() => setState(() => _lines.add(_QuotationLineDraft()));

  void _removeLine(int index) {
    if (_lines.length == 1) return;
    setState(() {
      final removed = _lines.removeAt(index);
      removed.dispose();
    });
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
                color: Color(0xFF10214A),
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            for (final client in _clients)
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE0EAFE),
                  foregroundColor: Color(0xFF1454D1),
                  child: Icon(Icons.apartment_rounded),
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
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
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
        ),
      );
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await QuotationsRepository().create(
      customerName: _customer.text,
      title: _title.text,
      lines: lines,
      description: _description.text,
      gstPercent: 18,
    );
    if (!mounted) return;
    result.when(
      ok: (quotation) async {
        if (!mounted) return;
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
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B4DB3),
        foregroundColor: Colors.white,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_on_rounded, size: 31),
            SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fildo',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
                ),
                Text('by OnTym', style: TextStyle(fontSize: 10)),
              ],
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: 3,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline_rounded),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Leads',
          ),
          NavigationDestination(
            icon: Icon(Icons.place_outlined),
            selectedIcon: Icon(Icons.place_rounded),
            label: 'Visits',
          ),
          NavigationDestination(
            icon: Icon(Icons.handshake_rounded),
            selectedIcon: Icon(Icons.handshake_rounded),
            label: 'Deals',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'More',
          ),
        ],
        onDestinationSelected: (index) {
          if (index == 3) return;
          Navigator.of(context).pop();
        },
      ),
      body: Form(
        key: _formKey,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                const Row(
                  children: [
                    Icon(Icons.description_rounded,
                        color: Color(0xFF1454D1), size: 34),
                    SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Create Quotation',
                          style: TextStyle(
                            color: Color(0xFF10214A),
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                          ),
                        ),
                        Text(
                          'Turn your proposal into an opportunity',
                          style: TextStyle(
                            color: Color(0xFF60708E),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.apartment_rounded,
                              color: Color(0xFF1454D1)),
                          SizedBox(width: 8),
                          Text(
                            'Client',
                            style: TextStyle(
                              color: Color(0xFF10214A),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Spacer(),
                        ],
                      ),
                      const SizedBox(height: 8),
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
                              backgroundColor: Color(0xFFE0EAFE),
                              foregroundColor: Color(0xFF1454D1),
                              child: Icon(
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
                                      color: Color(0xFF10214A),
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
                                        color: Color(0xFF60708E),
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
                                foregroundColor: const Color(0xFF1454D1),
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
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Quotation Details',
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _title,
                        decoration: const InputDecoration(labelText: 'Title *'),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter a quotation title'
                                : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _description,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 500,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          alignLabelWithHint: true,
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${_description.text.length}/500',
                          style: const TextStyle(
                            color: Color(0xFF60708E),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Products / Services',
                            style: TextStyle(
                              color: Color(0xFF10214A),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Spacer(),
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _addLine,
                            icon: const Icon(Icons.add, size: 17),
                            label: const Text('Add Item'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...List.generate(
                        _lines.length,
                        (index) => _QuotationLineCard(
                          key: ObjectKey(_lines[index]),
                          index: index,
                          draft: _lines[index],
                          canRemove: _lines.length > 1,
                          onRemove: () => _removeLine(index),
                          onChanged: () => setState(() {}),
                        ),
                      ),
                      const Divider(),
                      _AmountRow(
                        label: 'Subtotal',
                        value: _subtotal,
                        bold: false,
                      ),
                      _AmountRow(
                        label: 'GST (18%)',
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
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFCF123C)),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  height: 54,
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
                        : const Icon(Icons.description_rounded),
                    label: Text(
                      _saving ? 'Saving…' : 'Create Quotation',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1454D1),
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
      ),
    );
  }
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

  double get _subtotal => _quotation.lines.fold<double>(
        0,
        (sum, line) => sum + line.total,
      );
  double get _gst => _subtotal * _quotation.gstPercent / 100;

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

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF2F6FF),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B4DB3),
          foregroundColor: Colors.white,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_on_rounded, size: 31),
              SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fildo',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 19,
                    ),
                  ),
                  Text('by OnTym', style: TextStyle(fontSize: 10)),
                ],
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
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 26,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      const CircleAvatar(
                        radius: 34,
                        backgroundColor: Color(0xFFE8F7F1),
                        foregroundColor: Color(0xFF12A478),
                        child: Icon(Icons.check_rounded, size: 44),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _quotation.status == 'sent'
                            ? 'Quotation Sent'
                            : 'Quotation Draft',
                        style: const TextStyle(
                          color: Color(0xFF10214A),
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _quotation.status == 'sent'
                            ? 'Your quotation has been sent successfully.'
                            : 'Quotation saved as draft. Send it when ready.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF60708E),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Quotation Details',
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _SentSummaryRow(
                        label: 'Client',
                        value: _quotation.customerName,
                      ),
                      _SentSummaryRow(
                        label: 'Title',
                        value: _quotation.title,
                      ),
                      if (_quotation.description.trim().isNotEmpty)
                        _SentSummaryRow(
                          label: 'Description',
                          value: _quotation.description,
                        ),
                      _SentSummaryRow(
                        label: 'Status',
                        value: _quotation.status == 'sent' ? 'Sent' : 'Draft',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Products / Services',
                        style: TextStyle(
                          color: Color(0xFF10214A),
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final line in _quotation.lines) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      line.description,
                                      style: const TextStyle(
                                        color: Color(0xFF10214A),
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${line.quantity} × ₹${line.unitPrice.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: Color(0xFF60708E),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '₹${line.total.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: Color(0xFF10214A),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (line != _quotation.lines.last) const Divider(),
                      ],
                      const Divider(),
                      _AmountRow(
                        label: 'Subtotal',
                        value: _subtotal,
                        bold: false,
                      ),
                      _AmountRow(
                        label:
                            'GST (${_quotation.gstPercent.toStringAsFixed(0)}%)',
                        value: _gst,
                        bold: false,
                      ),
                      _AmountRow(
                        label: 'Total Amount',
                        value: _quotation.total,
                        bold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_error != null)
                  Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFCF123C)),
                  ),
                if (_error != null) const SizedBox(height: 8),
                SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    onPressed:
                        _quotation.status == 'sent' || _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    label: Text(
                      _sending
                          ? 'Sending…'
                          : _quotation.status == 'sent'
                              ? 'Quotation Sent'
                              : 'Send Quotation',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1454D1),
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

class _SentSummaryRow extends StatelessWidget {
  const _SentSummaryRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 70,
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF60708E),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: Color(0xFF10214A),
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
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
                  color: const Color(0xFF10214A),
                  fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                  fontSize: bold ? 16 : 13,
                ),
              ),
            ),
            Text(
              '₹${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (match) => '${match[1]},')}',
              style: TextStyle(
                color: const Color(0xFF10214A),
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
            CircleAvatar(
              radius: 16,
              backgroundColor: index.isEven
                  ? const Color(0xFFE8F0FF)
                  : const Color(0xFFF1EAFE),
              foregroundColor: index.isEven
                  ? const Color(0xFF1454D1)
                  : const Color(0xFF9333EA),
              child: Icon(
                index.isEven
                    ? Icons.laptop_windows_rounded
                    : Icons.settings_rounded,
                size: 17,
              ),
            ),
            const SizedBox(width: 8),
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
                  color: Color(0xFF10214A),
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
                onChanged: (_) => onChanged(),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Required' : null,
              ),
            ),
            SizedBox(
              width: 78,
              child: TextFormField(
                controller: draft.unitPrice,
                textAlign: TextAlign.right,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  isDense: true,
                  prefixText: '₹',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                style: const TextStyle(
                  color: Color(0xFF10214A),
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
                icon: const Icon(
                  Icons.delete_outline,
                  size: 17,
                  color: Color(0xFF1454D1),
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
}
