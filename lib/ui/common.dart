import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/api.dart';

const brand = Color(0xFF0866ED),
    ink = Color(0xFF09264B),
    muted = Color(0xFF8492A8),
    pale = Color(0xFFF2F5FA);
ThemeData campusTheme() => ThemeData(
  fontFamily: 'Roboto',
  useMaterial3: true,
  scaffoldBackgroundColor: Colors.white,
  colorScheme: ColorScheme.fromSeed(
    seedColor: brand,
    primary: brand,
    surface: Colors.white,
  ),
  textTheme: const TextTheme(
    headlineMedium: TextStyle(
      fontSize: 27,
      fontWeight: FontWeight.w600,
      color: ink,
    ),
    titleLarge: TextStyle(
      fontSize: 21,
      fontWeight: FontWeight.w700,
      color: ink,
    ),
    titleMedium: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: ink,
    ),
    bodyMedium: TextStyle(fontSize: 14, color: ink, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, color: muted, height: 1.5),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    foregroundColor: ink,
    centerTitle: false,
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: pale,
    hintStyle: const TextStyle(color: muted, fontSize: 14),
    contentPadding: const EdgeInsets.all(16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide.none,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: brand,
      foregroundColor: Colors.white,
      minimumSize: const Size(double.infinity, 50),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      textStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(double.infinity, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    ),
  ),
  dividerTheme: const DividerThemeData(color: Color(0xFFEDF0F5), space: 25),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: Colors.white,
    indicatorColor: const Color(0xFFEFF5FF),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (s) => TextStyle(
        fontSize: 11,
        color: s.contains(WidgetState.selected) ? brand : muted,
      ),
    ),
  ),
);

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFFE6ECF5)),
    ),
    child: child,
  );
}

class BrandIcon extends StatelessWidget {
  final double size;
  const BrandIcon({super.key, this.size = 36});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: brand,
      borderRadius: BorderRadius.circular(size * .3),
    ),
    child: Icon(Icons.build_outlined, color: Colors.white, size: size * .5),
  );
}

String statusLabel(String status, {bool student = false}) => switch (status) {
  'in_progress' => 'In Progress',
  'completed' => student ? 'Resolved' : 'Completed',
  _ => 'Pending',
};

class StatusBadge extends StatelessWidget {
  final String status;
  final bool student;
  const StatusBadge(this.status, {super.key, this.student = false});
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'completed' => const Color(0xFF009B7B),
      'in_progress' => brand,
      _ => const Color(0xFFD1870B),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '• ${statusLabel(status, student: student)}',
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

String dateLabel(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return '—';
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
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String reportCode(dynamic id) => 'CF-${id.toString().padLeft(4, '0')}';
void showNotice(BuildContext context, String message, {Color? color}) {
  final messenger = ScaffoldMessenger.of(context);
  // Replace old notifications instead of queueing repeated clicks.
  messenger.clearSnackBars();
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: color,
      duration: const Duration(seconds: 4),
      persist: false,
      showCloseIcon: true,
    ),
  );
}

void showError(BuildContext context, Object error) =>
    showNotice(context, error.toString(), color: const Color(0xFFB42318));
void showSuccess(BuildContext context, String message) =>
    showNotice(context, message);
Widget gap([double value = 18]) => SizedBox(height: value);
Widget labeled(String label, Widget child) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      label,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
    ),
    gap(8),
    child,
    gap(),
  ],
);
Widget infoRow(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 10),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(label, style: const TextStyle(color: muted, fontSize: 12)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  ),
);
Widget busyButton(bool busy, String label, VoidCallback action) => FilledButton(
  onPressed: busy ? null : action,
  child: busy
      ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : Text(label),
);

class LoadError extends StatelessWidget {
  final Object error;
  final VoidCallback retry;
  const LoadError(this.error, this.retry, {super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 44, color: muted),
          gap(),
          Text(error.toString(), textAlign: TextAlign.center),
          gap(),
          OutlinedButton(onPressed: retry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  final String title, body;
  final IconData icon;
  const EmptyState(
    this.title,
    this.body, {
    super.key,
    this.icon = Icons.assignment_outlined,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
    child: Column(
      children: [
        Icon(icon, size: 46, color: muted),
        gap(),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        gap(6),
        Text(
          body,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class ReportPhoto extends StatefulWidget {
  final CampusApi api;
  final int id;
  final String kind;
  const ReportPhoto({
    super.key,
    required this.api,
    required this.id,
    required this.kind,
  });
  @override
  State<ReportPhoto> createState() => _ReportPhotoState();
}

class _ReportPhotoState extends State<ReportPhoto> {
  late Future<Uint8List> image;
  @override
  void initState() {
    super.initState();
    image = widget.api.photo(widget.id, widget.kind);
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: FutureBuilder<Uint8List>(
      future: image,
      builder: (context, s) {
        if (s.hasError) {
          return SizedBox(
            height: 150,
            child: LoadError(
              'Photo unavailable',
              () => setState(
                () => image = widget.api.photo(widget.id, widget.kind),
              ),
            ),
          );
        }
        if (!s.hasData) {
          return const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog.fullscreen(
              child: Scaffold(
                appBar: AppBar(title: const Text('Photo')),
                body: Center(
                  child: InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 5,
                    child: Image.memory(s.data!, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
          ),
          child: Image.memory(
            s.data!,
            // Let the image's aspect ratio determine its height at card width.
            width: double.infinity,
            fit: BoxFit.contain,
            errorBuilder: (_, error, stack) => const SizedBox(
              height: 120,
              child: Center(child: Text('Unable to display photo')),
            ),
          ),
        );
      },
    ),
  );
}
