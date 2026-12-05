import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import 'package:barcode_widget/barcode_widget.dart';

import '../data/api.dart';
import 'common.dart';

class RewardsPage extends StatefulWidget {
  final CampusApi api;
  const RewardsPage({super.key, required this.api});
  @override
  State<RewardsPage> createState() => _RewardsPageState();
}

class _RewardsPageState extends State<RewardsPage> {
  late Future<dynamic> data;
  int revision = 0;
  bool busy = false;
  final Map<int, String> keys = {};
  @override
  void initState() {
    super.initState();
    data = widget.api.get('/rewards');
    revision = widget.api.revision;
    widget.api.addListener(changed);
  }

  void changed() {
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
    final next = widget.api.get('/rewards');
    setState(() {
      data = next;
    });
    try {
      await next;
    } catch (_) {}
  }

  Future<void> redeem(Json reward) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Redeem voucher?'),
        content: Text(
          'Use ${reward['cost']} points for ${reward['merchant']} ${reward['title']}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Redeem'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    final id = reward['id'] as int;
    keys.putIfAbsent(id, () => const Uuid().v4());
    try {
      await widget.api.post('/rewards/$id/redeem', {'request_key': keys[id]});
      keys.remove(id);
      if (mounted) {
        showSuccess(context, 'Your voucher is ready in My Vouchers.');
        await reload();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: data,
    builder: (context, s) {
      if (s.hasError) return LoadError(s.error!, reload);
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final r = s.data;
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            Row(
              children: [
                const BrandIcon(),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rewards',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        'Earn points by helping improve campus',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            gap(28),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [brand, Color(0xFF3284F3)],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.card_giftcard,
                    color: Colors.white,
                    size: 36,
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'My Points',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                        Text(
                          '${r['points']} points',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text(
                          'Earn 10 points for every report submitted.',
                          style: TextStyle(color: Colors.white, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            gap(26),
            const Text('Available Vouchers'),
            Text(
              'Use your points for campus dining discounts.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            gap(12),
            for (final reward in r['rewards'])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Panel(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF5FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          reward['merchant'] == 'Redbrick' ? 'RB' : 'YY',
                          style: const TextStyle(
                            color: brand,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              reward['merchant'],
                              style: const TextStyle(
                                color: muted,
                                fontSize: 10,
                              ),
                            ),
                            gap(3),
                            Text(
                              reward['title'],
                              style: const TextStyle(fontSize: 12),
                            ),
                            gap(4),
                            Text(
                              '${reward['cost']} points',
                              style: const TextStyle(
                                color: brand,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: busy || r['points'] < reward['cost']
                            ? null
                            : () => redeem(Json.from(reward)),
                        child: const Text(
                          'Redeem',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            gap(18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('My Vouchers'),
                Text(
                  '${r['vouchers'].length}',
                  style: const TextStyle(color: brand),
                ),
              ],
            ),
            Text(
              'Your redeemed vouchers are ready to use.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            gap(12),
            if ((r['vouchers'] as List).isEmpty)
              const EmptyState(
                'No vouchers yet',
                'Earn points and redeem your first campus dining voucher.',
                icon: Icons.card_giftcard_outlined,
              ),
            for (final voucher in r['vouchers'])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${voucher['merchant']} · ${voucher['title']}'),
                      TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => VoucherPage(
                              voucher: Json.from(voucher),
                              studentName:
                                  widget.api.user?['name'] ?? 'Student',
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.confirmation_number_outlined),
                        label: const Text('Show voucher'),
                      ),
                      gap(8),
                      SelectableText(
                        voucher['code'],
                        style: const TextStyle(
                          color: brand,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: voucher['code']),
                          );
                          if (context.mounted) {
                            showSuccess(context, 'Voucher code copied.');
                          }
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copy code'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class VoucherPage extends StatelessWidget {
  final Json voucher;
  final String studentName;
  const VoucherPage({
    super.key,
    required this.voucher,
    required this.studentName,
  });

  String get issuedAt {
    final date = DateTime.tryParse('${voucher['redeemed_at']}');
    if (date == null) return 'Not available';
    final local = date.toUtc().add(const Duration(hours: 8));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year}  ${two(local.hour)}:${two(local.minute)} MYT';
  }

  Widget detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: const TextStyle(color: muted, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Your voucher')),
    backgroundColor: pale,
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CAMPUSFIX',
                  style: TextStyle(
                    color: brand,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const Text(
                  'Reward redemption voucher',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                gap(24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4FF),
                    border: Border.all(color: const Color(0xFFB9D9FF)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${voucher['merchant']}',
                        style: const TextStyle(
                          color: brand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      gap(6),
                      Text(
                        '${voucher['title']}',
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      gap(10),
                      const Text(
                        'Present this voucher when claiming your reward.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                gap(20),
                detail('Student', studentName),
                detail('Voucher code', '${voucher['code']}'),
                detail('Status', 'Issued'),
                detail('Redeemed on', issuedAt),
                detail('Expires on', 'Not specified'),
                gap(28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: BarcodeWidget(
                    barcode: Barcode.code128(),
                    data: '${voucher['code']}',
                    height: 90,
                    drawText: false,
                    backgroundColor: Colors.white,
                  ),
                ),
                gap(12),
                Center(
                  child: SelectableText(
                    '${voucher['code']}',
                    style: const TextStyle(
                      fontSize: 14,
                      letterSpacing: 2,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                gap(18),
                const Divider(),
                const Text(
                  'Show this code to the merchant for verification. Merchant acceptance and usage confirmation are required.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                gap(20),
                Center(
                  child: TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: '${voucher['code']}'),
                      );
                      if (context.mounted)
                        showSuccess(context, 'Voucher code copied.');
                    },
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy voucher code'),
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
