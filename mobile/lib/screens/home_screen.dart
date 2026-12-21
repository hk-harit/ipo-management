import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'accounts_screen.dart';
import 'ipo_detail_screen.dart';
import 'sell_desk_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _period = 'all';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          key: ValueKey(_period),
          load: () => Api.instance.get('dashboard', query: {'period': _period}),
          builder: (context, d, reload) {
            final t = d['totals'] as Map<String, dynamic>;
            final profit = d['profit'] as Map<String, dynamic>;
            final att = d['attention'] as Map<String, dynamic>;
            final accounts = (d['accounts'] as List).cast<Map<String, dynamic>>();
            final ipos = (d['open_ipos'] as List).cast<Map<String, dynamic>>();
            final series = (d['profit_series'] as Map<String, dynamic>);
            final periods = (d['periods'] as Map<String, dynamic>);

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                _hisab(d['hisab'] as Map<String, dynamic>),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _mini('Available', inr(t['available']), AppColors.good, Icons.account_balance_wallet_outlined)),
                  const SizedBox(width: 10),
                  Expanded(child: _mini('In IPOs', inr(num0(t['blocked']) + num0(t['invested'])), AppColors.info, Icons.lock_clock_outlined)),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _mini('Owed to sources', inr(t['owed_to_sources']), AppColors.warn, Icons.call_made_rounded)),
                  const SizedBox(width: 10),
                  Expanded(child: _mini('Udhar to get', inr(t['udhar_receivable']), const Color(0xFF7C3AED), Icons.call_received_rounded)),
                ]),
                _attention(context, att),
                SectionTitle('Profit', trailing: _periodMenu(periods)),
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Stat('Total profit', inr(profit['profit']), big: true, color: num0(profit['profit']) >= 0 ? AppColors.good : AppColors.bad)),
                      Expanded(child: Stat('Your share', inr(profit['your_share']), big: true)),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: Stat('Sources get', inr(profit['source_share']))),
                      Expanded(child: Stat('Applicants get', inr(profit['applicant_share']))),
                      Expanded(child: Stat('Sold', '${profit['count']}')),
                    ]),
                    const SizedBox(height: 16),
                    SizedBox(height: 150, child: _chart(series)),
                  ]),
                ),
                if (ipos.isNotEmpty) ...[
                  const SectionTitle('IPOs open now'),
                  for (final i in ipos) Padding(padding: const EdgeInsets.only(bottom: 8), child: _ipoTile(context, i)),
                ],
                SectionTitle('Accounts', trailing: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountsScreen())), child: const Text('See all'))),
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var n = 0; n < accounts.length; n++) ...[
                      if (n > 0) const Divider(),
                      ListTile(
                        dense: true,
                        title: Text('${accounts[n]['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: num0(accounts[n]['blocked']) > 0 ? Text('${inr(accounts[n]['blocked'])} blocked in IPOs') : null,
                        trailing: Text(inr(accounts[n]['balance']), style: TextStyle(fontWeight: FontWeight.w800, color: num0(accounts[n]['balance']) < 0 ? AppColors.bad : AppColors.ink)),
                      ),
                    ],
                  ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// "My Hisab": what sources gave, what I have now, and whether I am up or down.
  Widget _hisab(Map<String, dynamic> h) {
    Widget line(String label, num? value, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, fontSize: bold ? 15 : 14))),
            Text(inr(value), style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w700, fontSize: bold ? 16 : 14.5)),
          ]),
        );

    Widget result(String label, num v) {
      final up = v >= 0;
      final c = up ? AppColors.good : AppColors.bad;
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
          Text('${inr(v.abs())} ${up ? 'More' : 'Less'}', style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 17)),
        ]),
      );
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('My Hisab', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        const Text('1. Sources gave me', style: TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(inr(h['sources']), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
        const Text('I have to give this back', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
        const Divider(height: 28),
        const Text('2. I have now', style: TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        line('In bank and cash', h['cash']),
        line('Blocked in IPOs', h['ipo_blocked']),
        if (num0(h['in_demat']) > 0) line('Shares not sold yet', h['in_demat']),
        line('Udhar to get back', h['udhar']),
        const Divider(height: 18),
        line('Total with me', h['with_me'], bold: true),
        const Divider(height: 28),
        const Text('3. Up or down', style: TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        result('Right now\n(bank + udhar, no IPO money)', num0(h['now_without_ipo'])),
        const SizedBox(height: 8),
        result('When all IPO money is back', num0(h['after_ipo'])),
        if (num0(h['profit_owed']) > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Profit still to pay is counted: ${inr(h['profit_owed'])}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ),
      ]),
    );
  }
  Widget _mini(String l, String v, Color c, IconData icon) => Panel(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: c),
          ),
          const SizedBox(width: 10),
          Expanded(child: Stat(l, v)),
        ]),
      );

  Widget _attention(BuildContext context, Map<String, dynamic> a) {
    final toSell = a['to_sell'] as Map<String, dynamic>;
    final refund = a['refund_pending'] as Map<String, dynamic>;
    final waiting = a['waiting_result'] as Map<String, dynamic>;
    final items = <Widget>[
      if ((toSell['count'] as int) > 0)
        _alert(Icons.sell_outlined, AppColors.warn, '${toSell['count']} to sell', '${toSell['shares']} shares waiting',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SellDeskScreen(standalone: true)))),
      if ((refund['count'] as int) > 0)
        _alert(Icons.undo_rounded, AppColors.bad, '${refund['count']} refunds due', inr(refund['amount']), null),
      if ((waiting['count'] as int) > 0)
        _alert(Icons.hourglass_bottom_rounded, AppColors.info, '${waiting['count']} waiting', 'Result not entered · ${inr(waiting['amount'])}', null),
      if ((a['stale_applied'] as int) > 0)
        _alert(Icons.warning_amber_rounded, AppColors.bad, '${a['stale_applied']} stuck', 'Applied 10+ days ago, still no result', null),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('Needs your attention'),
      for (final w in items) Padding(padding: const EdgeInsets.only(bottom: 8), child: w),
    ]);
  }

  Widget _alert(IconData icon, Color c, String title, String sub, VoidCallback? onTap) => Panel(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(icon, color: c),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ])),
          if (onTap != null) const Icon(Icons.chevron_right, color: AppColors.muted),
        ]),
      );

  Widget _periodMenu(Map<String, dynamic> periods) => PopupMenuButton<String>(
        initialValue: _period,
        onSelected: (v) => setState(() => _period = v),
        itemBuilder: (_) => [for (final e in periods.entries) PopupMenuItem(value: e.key, child: Text('${e.value}'))],
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('${periods[_period]}', style: const TextStyle(color: AppColors.brand, fontWeight: FontWeight.w700)),
          const Icon(Icons.expand_more, color: AppColors.brand),
        ]),
      );

  Widget _chart(Map<String, dynamic> series) {
    final entries = series.entries.toList();
    if (entries.isEmpty || entries.every((e) => num0(e.value) == 0)) {
      return const Center(child: Text('No profit in this period', style: TextStyle(color: AppColors.muted)));
    }
    return BarChart(BarChartData(
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        leftTitles: const AxisTitles(),
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 22,
            interval: entries.length > 8 ? (entries.length / 5).ceilToDouble() : 1,
            getTitlesWidget: (v, _) => v.toInt() >= 0 && v.toInt() < entries.length
                ? Padding(padding: const EdgeInsets.only(top: 4), child: Text(entries[v.toInt()].key.split(' ').first, style: const TextStyle(fontSize: 10, color: AppColors.muted)))
                : const SizedBox.shrink(),
          ),
        ),
      ),
      barTouchData: BarTouchData(touchTooltipData: BarTouchTooltipData(getTooltipItem: (g, gi, r, ri) => BarTooltipItem(inr(r.toY), const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)))),
      barGroups: [
        for (var i = 0; i < entries.length; i++)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(toY: num0(entries[i].value), width: entries.length > 14 ? 6 : 14, borderRadius: BorderRadius.circular(4), color: num0(entries[i].value) >= 0 ? AppColors.brand : AppColors.bad),
          ]),
      ],
    ));
  }

  Widget _ipoTile(BuildContext context, Map<String, dynamic> i) => Panel(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => IpoDetailScreen(ipoId: i['id'] as int, title: '${i['name']}'))),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${i['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text('${i['price_band'] ?? '—'}  ·  closes ${dateShort(i['close_date'])}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ])),
          if (i['gmp'] != null) Padding(padding: const EdgeInsets.only(right: 8), child: Text('GMP ${inr(i['gmp'])}', style: const TextStyle(color: AppColors.good, fontWeight: FontWeight.w700, fontSize: 12.5))),
          StatusChip('${i['status']}'),
        ]),
      );
}
