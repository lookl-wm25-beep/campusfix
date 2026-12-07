import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';

import '../data/api.dart';
import 'common.dart';

Future<XFile?> choosePhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          if (kIsWeb ||
              defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  final file = await ImagePicker().pickImage(
    source: source,
    imageQuality: 85,
    maxWidth: 2000,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > 5 * 1024 * 1024) {
    throw ApiException('Please choose a JPG or PNG smaller than 5 MB.');
  }
  // Keep the selected bytes available for preview and a later upload.
  return XFile.fromData(bytes, name: file.name, mimeType: file.mimeType);
}

class ReportForm extends StatefulWidget {
  final CampusApi api;
  final VoidCallback onSaved;
  const ReportForm({super.key, required this.api, required this.onSaved});
  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  final title = TextEditingController(), description = TextEditingController();
  final form = GlobalKey<FormState>();
  late Future<dynamic> catalog;
  String? location;
  int? category;
  bool busy = false, scanned = false;
  XFile? photo;
  final key = const Uuid().v4();
  @override
  void initState() {
    super.initState();
    catalog = widget.api.get('/catalog');
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> scan() async {
    final result = await Navigator.push<Json>(
      context,
      MaterialPageRoute(builder: (_) => ScanLocation(api: widget.api)),
    );
    if (result != null && mounted) {
      setState(() {
        location = result['id'];
        scanned = true;
      });
    }
  }

  Future<void> pick() async {
    try {
      final next = await choosePhoto(context);
      if (next != null && mounted) setState(() => photo = next);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await widget.api.multipart(
        'POST',
        '/reports',
        {
          'title': title.text.trim(),
          'description': description.text.trim(),
          'category_id': '$category',
          'location_id': location!,
          'submission_key': key,
        },
        {'photo': ?photo},
      );
      if (mounted) {
        showSuccess(context, 'Report submitted. You earned 10 points!');
        widget.onSaved();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: catalog,
    builder: (context, s) {
      if (s.hasError) {
        return LoadError(
          s.error!,
          () => setState(() {
            catalog = widget.api.get('/catalog');
          }),
        );
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      return SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Report an Issue',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                'Complete the details below',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Divider(),
              labeled(
                'Issue Title',
                TextFormField(
                  controller: title,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Broken classroom light',
                  ),
                  validator: (v) => (v?.trim().length ?? 0) < 3
                      ? 'Enter an issue title'
                      : null,
                ),
              ),
              labeled(
                'Category',
                DropdownButtonFormField<int>(
                  initialValue: category,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    hintText: 'Select a category',
                  ),
                  items: [
                    for (final c in s.data['categories'])
                      DropdownMenuItem(
                        value: c['id'] as int,
                        child: Text(c['name']),
                      ),
                  ],
                  onChanged: (v) => setState(() => category = v),
                  validator: (v) => v == null ? 'Select a category' : null,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Location',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : scan,
                    icon: const Icon(Icons.qr_code_scanner, size: 18),
                    label: const Text('Scan QR'),
                  ),
                ],
              ),
              DropdownButtonFormField<String>(
                key: ValueKey(location),
                initialValue: location,
                isExpanded: true,
                decoration: InputDecoration(
                  hintText: 'Select a campus location',
                  prefixIcon: const Icon(Icons.location_on_outlined, size: 18),
                  fillColor: scanned ? const Color(0xFFEDF9F4) : pale,
                ),
                items: [
                  for (final l in s.data['locations'])
                    DropdownMenuItem(
                      value: l['id'] as String,
                      child: Text(
                        l['name'],
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                ],
                onChanged: (v) => setState(() {
                  location = v;
                  scanned = false;
                }),
                validator: (v) =>
                    v == null ? 'Select or scan a location' : null,
              ),
              gap(7),
              Text(
                scanned
                    ? 'Location confirmed from the campus QR code.'
                    : 'Scan the facility QR code or select its location.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              gap(),
              labeled(
                'Description',
                TextFormField(
                  controller: description,
                  maxLines: 5,
                  maxLength: 4000,
                  decoration: const InputDecoration(
                    hintText: 'Describe what happened…',
                  ),
                  validator: (v) => (v?.trim().length ?? 0) < 10
                      ? 'Describe the problem in at least 10 characters'
                      : null,
                ),
              ),
              labeled(
                'Photo (optional)',
                Panel(
                  child: Column(
                    children: [
                      OutlinedButton.icon(
                        onPressed: busy ? null : pick,
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(
                          photo == null ? 'Add Photo' : 'Replace Photo',
                        ),
                      ),
                      if (photo != null) ...[
                        gap(16),
                        SelectedPhotoPreview(file: photo!),
                        gap(12),
                      ],
                      if (photo != null)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                photo!.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(() => photo = null),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      const Text(
                        'JPG or PNG, up to 5 MB',
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
              busyButton(busy, 'Submit Report', submit),
              gap(),
            ],
          ),
        ),
      );
    },
  );
}

class SelectedPhotoPreview extends StatefulWidget {
  final XFile file;
  const SelectedPhotoPreview({super.key, required this.file});

  @override
  State<SelectedPhotoPreview> createState() => _SelectedPhotoPreviewState();
}

class _SelectedPhotoPreviewState extends State<SelectedPhotoPreview> {
  late Future<Uint8List> bytes = widget.file.readAsBytes();

  @override
  void didUpdateWidget(SelectedPhotoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file != widget.file) bytes = widget.file.readAsBytes();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: bytes,
    builder: (context, snapshot) => SizedBox(
      height: 280,
      width: double.infinity,
      child: snapshot.hasData
          ? Image.memory(snapshot.data!, fit: BoxFit.contain)
          : Center(
              child: snapshot.hasError
                  ? const Text(
                      'Unable to preview photo. Please select it again.',
                    )
                  : const CircularProgressIndicator(),
            ),
    ),
  );
}

class ScanLocation extends StatefulWidget {
  final CampusApi api;
  const ScanLocation({super.key, required this.api});
  @override
  State<ScanLocation> createState() => _ScanLocationState();
}

class _ScanLocationState extends State<ScanLocation> {
  bool scanning = false, busy = false;
  final code = TextEditingController();
  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> resolve(String raw) async {
    if (!mounted || busy || ModalRoute.of(context)?.isCurrent != true) return;
    setState(() => busy = true);
    try {
      final location = await widget.api.get(
        '/locations/resolve?code=${Uri.encodeComponent(raw.trim())}',
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final result = Json.from(location);
      // Keep the detection locked while the scanner route animates out.
      setState(() => scanning = false);
      Navigator.pop(context, result);
    } catch (e) {
      if (mounted) {
        setState(() {
          scanning = false;
          busy = false;
        });
        if (ModalRoute.of(context)?.isCurrent == true) showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan Location')),
    body: ListView(
      padding: const EdgeInsets.all(26),
      children: [
        Text(
          'Scan the QR code at the facility',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        gap(28),
        SizedBox(
          height: 260,
          child: scanning
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: MobileScanner(
                    onDetect: (capture) {
                      for (final barcode in capture.barcodes) {
                        if (barcode.rawValue != null) {
                          resolve(barcode.rawValue!);
                          break;
                        }
                      }
                    },
                    errorBuilder: (context, error) => Center(
                      child: Text(
                        error.errorCode ==
                                MobileScannerErrorCode.permissionDenied
                            ? 'Camera access is blocked. Allow camera access for this website in Safari, then stop and restart scanning.'
                            : 'Scanner could not start. Check your connection, then stop and restart scanning, or enter the location code below.',
                      ),
                    ),
                  ),
                )
              : const Panel(
                  color: pale,
                  child: Icon(Icons.qr_code_2, size: 130, color: brand),
                ),
        ),
        gap(25),
        if (busy) ...[
          const Center(child: CircularProgressIndicator()),
          gap(10),
          const Text(
            'QR code detected. Looking up location...',
            textAlign: TextAlign.center,
          ),
          gap(16),
        ],
        const Text(
          'Find the location QR code',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20),
        ),
        gap(10),
        const Text(
          'Place the campus facility QR code inside the frame to identify the exact building and room.',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted, fontSize: 12),
        ),
        gap(25),
        if (kIsWeb ||
            defaultTargetPlatform != TargetPlatform.windows &&
                defaultTargetPlatform != TargetPlatform.linux)
          FilledButton.icon(
            onPressed: busy ? null : () => setState(() => scanning = !scanning),
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(scanning ? 'Stop scanning' : 'Scan QR Code'),
          ),
        gap(20),
        labeled(
          'Or enter the printed location code',
          TextField(
            controller: code,
            decoration: const InputDecoration(hintText: 'CAMPUSFIX:A101'),
          ),
        ),
        busyButton(busy, 'Confirm Location', () => resolve(code.text)),
      ],
    ),
  );
}
