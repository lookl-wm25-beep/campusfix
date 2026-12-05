import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/api.dart';
import 'common.dart';
import 'report_form.dart';

class ReportDetail extends StatefulWidget {
  final CampusApi api;
  final int id;
  const ReportDetail({super.key, required this.api, required this.id});
  @override
  State<ReportDetail> createState() => _ReportDetailState();
}

class _ReportDetailState extends State<ReportDetail> {
  late Future<dynamic> data;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    data = widget.api.get('/reports/${widget.id}');
    revision = widget.api.revision;
    widget.api.addListener(changed);
  }

  void changed() {
    if (widget.api.user == null) {
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }
    if (revision != widget.api.revision) {
      revision = widget.api.revision;
      reload();
    }
  }

  @override
  void dispose() {
    widget.api.removeListener(changed);
    super.dispose();
  }

  Future<void> reload() async {
    if (!mounted) return;
    final next = widget.api.get('/reports/${widget.id}');
    setState(() {
      data = next;
    });
    try {
      await next;
    } catch (_) {}
  }

  Future<void> edit(Json report) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => widget.api.isStaff
            ? RepairForm(api: widget.api, report: report)
            : EditReport(api: widget.api, report: report),
      ),
    );
    reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Report Details'),
          Text(
            reportCode(widget.id),
            style: const TextStyle(fontSize: 11, color: muted),
          ),
        ],
      ),
    ),
    body: FutureBuilder<dynamic>(
      future: data,
      builder: (context, s) {
        if (s.hasError) return LoadError(s.error!, reload);
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final r = Json.from(s.data), staff = widget.api.isStaff;
        final photos = List<String>.from(r['photos']);
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Panel(
                color: const Color(0xFFF3F7FF),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusBadge(r['status'], student: !staff),
                    gap(10),
                    Text(
                      r['title'],
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
              gap(),
              Panel(
                child: Column(
                  children: [
                    infoRow('Category', r['category']),
                    const Divider(height: 1),
                    infoRow('Location', r['location']),
                    const Divider(height: 1),
                    infoRow(
                      staff ? 'Reported by' : 'Maintenance Staff',
                      staff
                          ? r['student_name']
                          : r['staff_name'] ?? 'Awaiting assignment',
                    ),
                    const Divider(height: 1),
                    infoRow('Date Submitted', dateLabel(r['created_at'])),
                    if (r['completed_at'] != null) ...[
                      const Divider(height: 1),
                      infoRow('Completion Date', dateLabel(r['completed_at'])),
                    ],
                  ],
                ),
              ),
              gap(),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Problem Description',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    gap(8),
                    Text(r['description']),
                    if (r['progress_notes'].toString().isNotEmpty) ...[
                      const Divider(),
                      const Text(
                        'Progress Notes',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      gap(8),
                      Text(r['progress_notes']),
                    ],
                  ],
                ),
              ),
              gap(),
              if (photos.contains('student')) ...[
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Student Uploaded Photo'),
                      gap(12),
                      ReportPhoto(
                        key: ValueKey('student-${r['version']}'),
                        api: widget.api,
                        id: widget.id,
                        kind: 'student',
                      ),
                    ],
                  ),
                ),
                gap(),
              ],
              if (photos.contains('before') || photos.contains('after')) ...[
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Before & After Repair'),
                      gap(12),
                      for (final kind in ['before', 'after'])
                        if (photos.contains(kind)) ...[
                          Text(
                            kind == 'before' ? 'Before Repair' : 'After Repair',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          gap(7),
                          ReportPhoto(
                            key: ValueKey('$kind-${r['version']}'),
                            api: widget.api,
                            id: widget.id,
                            kind: kind,
                          ),
                          gap(12),
                        ],
                    ],
                  ),
                ),
                gap(),
              ],
              if (r['history'] is List) ...[
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Repair Timeline'),
                      gap(10),
                      for (final h in r['history'])
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.check_circle_outline,
                            color: brand,
                            size: 20,
                          ),
                          title: Text(
                            statusLabel(h['status'], student: !staff),
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: Text(
                            '${dateLabel(h['created_at'])} · ${h['actor']}${h['notes'].toString().isEmpty ? '' : '\n${h['notes']}'}',
                            style: const TextStyle(fontSize: 11, color: muted),
                          ),
                        ),
                    ],
                  ),
                ),
                gap(),
              ],
              if (r['status'] == 'completed')
                const Panel(
                  color: Color(0xFFEDF9F4),
                  child: Text(
                    '✓  This repair is completed. Status and details are read-only.',
                    style: TextStyle(color: Color(0xFF009B7B), fontSize: 12),
                  ),
                )
              else if (staff)
                FilledButton(
                  onPressed: () => edit(r),
                  child: const Text('Update Repair'),
                )
              else if (r['status'] == 'pending')
                OutlinedButton(
                  onPressed: () => edit(r),
                  child: const Text('Edit Report'),
                )
              else
                const Panel(
                  color: pale,
                  child: Text(
                    'Campus Facilities will update this report as work progresses.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ),
              gap(),
            ],
          ),
        );
      },
    ),
  );
}

class RepairForm extends StatefulWidget {
  final CampusApi api;
  final Json report;
  const RepairForm({super.key, required this.api, required this.report});
  @override
  State<RepairForm> createState() => _RepairFormState();
}

class _RepairFormState extends State<RepairForm> {
  late final TextEditingController notes;
  String status = 'in_progress';
  bool busy = false;
  final form = GlobalKey<FormState>();
  final Map<String, XFile> photos = {};
  @override
  void initState() {
    super.initState();
    notes = TextEditingController(text: widget.report['progress_notes']);
  }

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> pick(String kind) async {
    try {
      final file = await choosePhoto(context);
      if (file != null && mounted) setState(() => photos[kind] = file);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    if (status == 'completed' &&
        ['before', 'after'].any(
          (k) =>
              !photos.containsKey(k) &&
              !(widget.report['photos'] as List).contains(k),
        )) {
      showError(
        context,
        'Add both before and after photos to complete this repair.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      await widget.api.multipart(
        'PATCH',
        '/reports/${widget.report['id']}/repair',
        {
          'status': status,
          'progress_notes': notes.text.trim(),
          'version': '${widget.report['version']}',
        },
        photos,
      );
      if (mounted) {
        Navigator.pop(context);
        showSuccess(context, 'Repair updated successfully.');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Update Repair')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Panel(
              color: const Color(0xFFF1F6FF),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.report['category'],
                    style: const TextStyle(color: brand, fontSize: 11),
                  ),
                  gap(8),
                  Text(
                    widget.report['title'],
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  gap(4),
                  Text(
                    widget.report['location'],
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            gap(24),
            labeled(
              'Repair Status',
              DropdownButtonFormField<String>(
                initialValue: status,
                items: const [
                  DropdownMenuItem(
                    value: 'in_progress',
                    child: Text('In Progress'),
                  ),
                  DropdownMenuItem(
                    value: 'completed',
                    child: Text('Completed'),
                  ),
                ],
                onChanged: busy ? null : (v) => setState(() => status = v!),
              ),
            ),
            labeled(
              'Maintenance Progress Notes',
              TextFormField(
                controller: notes,
                maxLines: 5,
                maxLength: 4000,
                validator: (v) => (v?.trim().length ?? 0) < 3
                    ? 'Describe the inspection or repair work'
                    : null,
              ),
            ),
            const Text('Repair Photos'),
            Text(
              'Add clear before-and-after photos for the maintenance record.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            gap(),
            for (final kind in ['before', 'after']) ...[
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kind == 'before' ? 'Before Repair' : 'After Repair'),
                    gap(10),
                    if (photos[kind] != null)
                      SelectedPhotoPreview(file: photos[kind]!)
                    else if ((widget.report['photos'] as List).contains(kind))
                      ReportPhoto(
                        api: widget.api,
                        id: widget.report['id'],
                        kind: kind,
                      ),
                    gap(16),
                    OutlinedButton.icon(
                      onPressed: busy ? null : () => pick(kind),
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: Text(
                        photos.containsKey(kind) ||
                                (widget.report['photos'] as List).contains(kind)
                            ? 'Replace Photo'
                            : 'Upload Photo',
                      ),
                    ),
                    if (photos.containsKey(kind))
                      TextButton(
                        onPressed: () => setState(() => photos.remove(kind)),
                        child: const Text('Remove selected photo'),
                      ),
                  ],
                ),
              ),
              gap(),
            ],
            busyButton(busy, 'Save Update', save),
          ],
        ),
      ),
    ),
  );
}

class EditReport extends StatefulWidget {
  final CampusApi api;
  final Json report;
  const EditReport({super.key, required this.api, required this.report});
  @override
  State<EditReport> createState() => _EditReportState();
}

class _EditReportState extends State<EditReport> {
  late final TextEditingController title, description;
  bool busy = false;
  final form = GlobalKey<FormState>();
  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: widget.report['title']);
    description = TextEditingController(text: widget.report['description']);
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await widget.api.patch('/reports/${widget.report['id']}', {
        'title': title.text,
        'description': description.text,
        'version': widget.report['version'],
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit Report')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Form(
        key: form,
        child: Column(
          children: [
            labeled(
              'Issue Title',
              TextFormField(
                controller: title,
                maxLength: 120,
                validator: (v) =>
                    (v?.trim().length ?? 0) < 3 ? 'Enter a title' : null,
              ),
            ),
            labeled(
              'Description',
              TextFormField(
                controller: description,
                maxLines: 6,
                maxLength: 4000,
                validator: (v) => (v?.trim().length ?? 0) < 10
                    ? 'Enter at least 10 characters'
                    : null,
              ),
            ),
            busyButton(busy, 'Save Changes', save),
          ],
        ),
      ),
    ),
  );
}
