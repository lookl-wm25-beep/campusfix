import 'package:flutter/material.dart';

import '../data/api.dart';
import 'common.dart';
import 'report_detail.dart';

class ReportsPage extends StatefulWidget {
  final CampusApi api;
  final bool dashboard;
  final VoidCallback? onReport, onViewReports;

  const ReportsPage({
    super.key,
    required this.api,
    this.dashboard = false,
    this.onReport,
    this.onViewReports,
  });

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late Future<(List<Json>, List<String>)> data;

  int revision = 0;
  String search = '';

  Set<String> statuses = {};
  Set<String> categories = {};

  // Fixed category options
  final List<String> categoryOptions = [
    'Air Conditioner',
    'Electrical',
    'Furniture',
    'Other',
    'Plumbing',
  ];

  // Filter button
  Widget filterButton(
      String title,
      List<String> options,
      Set<String> selected,
      String Function(String) label,
      ValueChanged<Set<String>> apply,
      ) {
    final summary = selected.isEmpty
        ? 'All'
        : selected.length == 1
        ? label(selected.first)
        : '${selected.length} selected';

    return ActionChip(
      label: Text('$title: $summary ▾'),
      onPressed: () async {
        final draft = {...selected};

        final result = await showModalBottomSheet<Set<String>>(
          context: context,
          isScrollControlled: true,
          builder: (context) => StatefulBuilder(
            builder: (context, update) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),

                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        // All option
                        CheckboxListTile(
                          title: const Text('All'),
                          value: draft.isEmpty,
                          onChanged: (_) {
                            update(() {
                              draft.clear();
                            });
                          },
                        ),

                        // Category and status options
                        for (final option in options)
                          CheckboxListTile(
                            title: Text(label(option)),
                            value: draft.contains(option),
                            onChanged: (checked) {
                              update(() {
                                if (checked == true) {
                                  draft.add(option);
                                } else {
                                  draft.remove(option);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ),

                  // Apply button
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(context, draft);
                        },
                        child: const Text('Apply'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        if (mounted && result != null) {
          setState(() => apply(result));
        }
      },
    );
  }

  @override
  void initState() {
    super.initState();

    data = loadReports();

    revision = widget.api.revision;
    widget.api.addListener(changed);
  }

  void changed() {
    if (widget.api.revision != revision) {
      revision = widget.api.revision;
      reload();
    }
  }

  @override
  void dispose() {
    widget.api.removeListener(changed);
    super.dispose();
  }

  // Load reports and use fixed categories
  Future<(List<Json>, List<String>)> loadReports() async {
    final results = await widget.api.get('/reports');

    return (List<Json>.from(results), categoryOptions);
  }

  // Reload reports
  Future<void> reload() async {
    if (!mounted) return;

    final next = loadReports();

    setState(() {
      data = next;
    });

    try {
      await next;
    } catch (_) {}
  }

  // Open report details
  Future<void> open(Json report) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReportDetail(api: widget.api, id: report['id']),
      ),
    );

    reload();
  }

  @override
  Widget build(
      BuildContext context,
      ) => FutureBuilder<(List<Json>, List<String>)>(
    future: data,
    builder: (context, s) {
      if (s.hasError) {
        return LoadError(s.error!, reload);
      }

      if (!s.hasData) {
        return const Center(child: CircularProgressIndicator());
      }

      final (all, loadedCategories) = s.data!;

      final staff = widget.api.isStaff;

      final activeCategories = categories.intersection(
        loadedCategories.toSet(),
      );

      // Filter reports
      final reports = all.where((r) {
        return (!staff ||
            widget.dashboard ||
            ((statuses.isEmpty || statuses.contains(r['status'])) &&
                (activeCategories.isEmpty ||
                    activeCategories.contains(r['category'])))) &&
            '${r['title']} ${reportCode(r['id'])}'.toLowerCase().contains(
              search.toLowerCase(),
            );
      }).toList();

      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.all(20),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            // Header
            Row(
              children: [
                const BrandIcon(),
                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        staff
                            ? (widget.dashboard
                            ? 'Staff Dashboard'
                            : 'Assigned Reports')
                            : 'My Reports',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),

                      Text(
                        widget.dashboard || !staff
                            ? 'Hello, ${widget.api.user!['name'].toString().split(' ').first}'
                            : '${reports.length} reports shown',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            gap(26),

            // Student section
            if (!staff) ...[
              InkWell(
                onTap: widget.onReport,
                borderRadius: BorderRadius.circular(17),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [brand, Color(0xFF3384F3)],
                    ),
                    borderRadius: BorderRadius.circular(17),
                    boxShadow: [
                      BoxShadow(
                        color: brand.withValues(alpha: .16),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),

                  child: const Row(
                    children: [
                      Icon(Icons.add, color: Colors.white, size: 30),

                      SizedBox(width: 15),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Report an Issue',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                              ),
                            ),

                            Text(
                              'Tell us what needs attention',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),

                      Icon(Icons.chevron_right, color: Colors.white),
                    ],
                  ),
                ),
              ),

              gap(28),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Submitted reports'),

                  Text(
                    '${all.length} total',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),

              gap(12),
            ],

            // Staff Dashboard
            if (staff && widget.dashboard) ...[
              Panel(
                color: const Color(0xFFF1F6FF),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Campus maintenance',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),

                    gap(),

                    Row(
                      children: [
                        for (final status in [
                          'pending',
                          'in_progress',
                          'completed',
                        ])
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${all.where((r) => r['status'] == status).length}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium,
                                ),

                                Text(
                                  statusLabel(status),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),

                    gap(),

                    FilledButton(
                      onPressed: widget.onViewReports,
                      child: const Text('View Assigned Reports'),
                    ),
                  ],
                ),
              ),

              gap(24),

              const Text('Recent assignments'),

              gap(12),
            ],

            // Staff Assigned Reports
            if (staff && !widget.dashboard) ...[
              // Search
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search report ID or issue title',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
                onChanged: (v) {
                  setState(() => search = v);
                },
              ),

              gap(12),

              // Status and Category filters
              Wrap(
                spacing: 6,
                children: [
                  filterButton(
                    'Status',
                    ['pending', 'in_progress', 'completed'],
                    statuses,
                    statusLabel,
                        (v) => statuses = v,
                  ),

                  filterButton(
                    'Category',
                    categoryOptions,
                    activeCategories,
                        (v) => v,
                        (v) => categories = v,
                  ),

                  // Clear filters
                  if (statuses.isNotEmpty || activeCategories.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          statuses.clear();
                          categories.clear();
                        });
                      },
                      child: const Text('Clear filters'),
                    ),
                ],
              ),

              gap(12),
            ],

            // Empty state
            if (reports.isEmpty)
              EmptyState(
                all.isEmpty ? 'No reports yet' : 'No matching reports',

                staff
                    ? 'Assigned maintenance requests will appear here.'
                    : 'Report a facility issue to help improve your campus.',
              ),

            // Report cards
            for (final report in (widget.dashboard ? reports.take(4) : reports))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => open(report),
                  borderRadius: BorderRadius.circular(17),

                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Report ID and status
                        if (staff) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                reportCode(report['id']),
                                style: const TextStyle(
                                  color: brand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),

                              StatusBadge(report['status']),
                            ],
                          ),

                          gap(12),
                        ],

                        // Report information
                        Row(
                          children: [
                            if (!staff) ...[
                              const Icon(
                                Icons.build_outlined,
                                color: brand,
                                size: 22,
                              ),

                              const SizedBox(width: 14),
                            ],

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    report['title'],
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),

                                  gap(5),

                                  if (staff)
                                    Text(
                                      report['category'],
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),

                                  Text(
                                    '⌖ ${report['location']}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),

                            const Icon(
                              Icons.chevron_right,
                              color: muted,
                              size: 20,
                            ),
                          ],
                        ),

                        // Student report information
                        if (!staff) ...[
                          const Divider(),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              StatusBadge(report['status'], student: true),

                              Text(
                                dateLabel(report['created_at']),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          gap(5),

                          Text(
                            'Submitted ${dateLabel(report['created_at'])}',
                            style: const TextStyle(fontSize: 10, color: muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}