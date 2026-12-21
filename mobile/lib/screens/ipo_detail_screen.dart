import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'allotment_screen.dart';
import 'apply_screen.dart';

class IpoDetailScreen extends StatefulWidget {
  const IpoDetailScreen({super.key, required this.ipoId, required this.title});
  final int ipoId;
  final String title;

  @override
  State<IpoDetailScreen> createState() => _IpoDetailScreenState();
}

class _IpoDetailScreenState extends State<IpoDetailScreen> {
  String _filter = 'all';

  static const _filters = {
    'all': 'All',
    'applied': 'Waiting',
    'allotted': 'Allotted',
    'sold': 'Sold',
    'not_allotted': 'Refund due',
    'refunded': 'Refunded',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          load: () => Api.instance.get('ipos/${widget.ipoId}'),
          builder: (context, d, reload) {
            final ipo = d['ipo'] as Map<String, dynamic>;
            final s = d['summary'] as Map<String, dynamic>;
            final byStatus = (s['by_status'] as Map<String, dynamic>);
            var apps = (d['applications'] as List).cast<Map<String, dynamic>>();
            if (_filter != 'all') apps = apps.where((a) => a['status'] == _filter || (_filter == 'allotted' && a['status'] == 'partial_allotted')).toList();

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${ipo['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                      StatusChip('${ipo['status']}'),
                    ]),
                    const SizedBox(height: 12),
                    Wrap(spacing: 24, runSpacing: 12, children: [
                      Stat('Price', '${ipo['price_band'] ?? '—'}'),
                      Stat('1 lot', inr(ipo['lot_amount'])),
                      Stat('Lot size', '${ipo['lot_size'] ?? '—'}'),
                      if (ipo['gmp'] != null) Stat('GMP', '${inr(ipo['gmp'])}  (${ipo['gmp_percent'] ?? '—'}%)', color: AppColors.good),
                      if (ipo['subscription_total'] != null) Stat('Subscribed', '${ipo['subscription_total']}x'),
                    ]),
                    const Divider(height: 28),
                    Wrap(spacing: 24, runSpacing: 12, children: [
                      Stat('Opens', dateShort(ipo['open_date'])),
                      Stat('Closes', dateShort(ipo['close_date'])),
                      Stat('Allotment', dateShort(ipo['allotment_date'])),
                      Stat('Listing', dateShort(ipo['listing_date'])),
                    ]),
                  ]),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ApplyScreen(ipo: ipo))),
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text('Apply'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AllotmentScreen(ipoId: widget.ipoId, title: '${ipo['name']}'))),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Allotment'),
                    ),
                  ),
                ]),
                if ((s['applications'] as int) > 0) ...[
                  const SectionTitle('Your applications'),
                  Panel(
                    child: Column(children: [
                      Row(children: [
                        Expanded(child: Stat('Applications', '${s['applications']}')),
                        Expanded(child: Stat('Applied', inr(s['applied']))),
                        Expanded(child: Stat('Profit', inr(s['profit']), color: num0(s['profit']) >= 0 ? AppColors.good : AppColors.bad)),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: Stat('Sources get', inr(s['source_share']))),
                        Expanded(child: Stat('Your share', inr(s['your_share']))),
                        const Expanded(child: SizedBox()),
                      ]),
                      if (byStatus.isNotEmpty) ...[
                        const Divider(height: 24),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final e in byStatus.entries)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text('${statusLabels[e.key] ?? e.key}: ${(e.value as Map)['count']}', style: const TextStyle(fontSize: 12)),
                            ),
                        ]),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 38,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      for (final e in _filters.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(label: Text(e.value), selected: _filter == e.key, onSelected: (_) => setState(() => _filter = e.key)),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  if (apps.isEmpty) const Empty('Nothing in this filter'),
                  for (final a in apps) Padding(padding: const EdgeInsets.only(bottom: 8), child: ApplicationTile(a)),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One application. Tap for the details and the actions that apply to its status.
class ApplicationTile extends StatelessWidget {
  const ApplicationTile(this.a, {super.key, this.showIpo = false});
  final Map<String, dynamic> a;
  final bool showIpo;

  @override
  Widget build(BuildContext context) {
    final applicant = a['applicant'] as Map<String, dynamic>?;
    final account = a['account'] as Map<String, dynamic>?;
    final source = a['source'] as Map<String, dynamic>?;
    final status = '${a['status']}';
    final profit = a['profit'];

    return Panel(
      onTap: () => openApplication(context, a),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${applicant?['name'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w800))),
          StatusChip(status),
        ]),
        const SizedBox(height: 4),
        Text(
          [if (showIpo) (a['ipo'] as Map?)?['name'], applicant?['pan'], account?['name'], if (source != null) 'via ${source['name']}'].where((e) => e != null && '$e'.isNotEmpty).join('  ·  '),
          style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Text(inr(a['amount']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const Spacer(),
          if (a['shares_allotted'] != null && (a['shares_allotted'] as int) > 0)
            Text('${a['shares_allotted']} shares', style: const TextStyle(color: AppColors.good, fontWeight: FontWeight.w700, fontSize: 13)),
          if (profit != null) Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text('${num0(profit) >= 0 ? '+' : ''}${inr(profit)}', style: TextStyle(color: num0(profit) >= 0 ? AppColors.good : AppColors.bad, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
        ]),
      ]),
    );
  }
}

void openApplication(BuildContext context, Map<String, dynamic> a) {
  final status = '${a['status']}';
  final blocked = status == 'applied' || status == 'not_allotted';
  final applicant = a['applicant'] as Map<String, dynamic>?;

  sheet<void>(context, title: '${applicant?['name'] ?? 'Application'}', builder: (ctx) {
    Widget row(String l, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [Text(l, style: const TextStyle(color: AppColors.muted)), const Spacer(), Text(v, style: const TextStyle(fontWeight: FontWeight.w700))]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      row('IPO', '${(a['ipo'] as Map?)?['name'] ?? '—'}'),
      row('Status', statusLabels[status] ?? status),
      row('PAN', '${applicant?['pan'] ?? '—'}'),
      row('Account', '${(a['account'] as Map?)?['name'] ?? '—'}'),
      if (a['funding_account'] != null) row('Funded from', '${(a['funding_account'] as Map)['name']}'),
      row('Source', a['source'] == null ? '—' : '${(a['source'] as Map)['name']} (${(a['source'] as Map)['percent']}%)'),
      row('Applied on', dateText(a['applied_date'])),
      row('Applied amount', inr(a['amount'], paise: true)),
      if (a['shares_allotted'] != null) row('Shares allotted', '${a['shares_allotted']}'),
      if (a['shares_sold'] != null) row('Shares sold', '${a['shares_sold']}'),
      if (a['return_amount'] != null) row('Refund received', inr(a['return_amount'], paise: true)),
      if (a['profit'] != null) row('Profit', inr(a['profit'], paise: true)),
      if (a['source_share'] != null) row('Source share', inr(a['source_share'], paise: true)),
      if (a['your_share'] != null) row('Your share', inr(a['your_share'], paise: true)),
      if (blocked) ...[
        const SizedBox(height: 14),
        BusyButton(
          label: 'Unblock / mark refund received',
          icon: Icons.undo_rounded,
          onPressed: () async {
            final ok = await run(ctx, () => Api.instance.post('applications/refund', {'ids': [a['id']]}), success: 'Refund marked. Money is back in the account.');
            if (ok && ctx.mounted) Navigator.pop(ctx);
          },
        ),
      ],
    ]);
  });
}
