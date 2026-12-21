import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sources'), actions: [
        IconButton(tooltip: 'Add source', icon: const Icon(Icons.person_add_alt_1_outlined), onPressed: () => _sourceForm(context)),
      ]),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          load: () => Api.instance.get('sources'),
          builder: (context, d, reload) {
            final rows = (d['sources'] as List).cast<Map<String, dynamic>>();
            final owe = rows.fold<double>(0, (s, r) => s + num0(r['total_payable']));
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Panel(child: Row(children: [
                  Expanded(child: Stat('You owe all sources', inr(owe), big: true, color: AppColors.warn)),
                  Expanded(child: Stat('Money with you', inr(rows.fold<double>(0, (s, r) => s + num0(r['balance_due']))))),
                ])),
                const SizedBox(height: 12),
                for (final s in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Panel(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SourceDetailScreen(id: s['id'] as int, name: '${s['name']}'))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          CircleAvatar(backgroundColor: AppColors.brand.withValues(alpha: 0.12), child: Text('${s['name']}'.characters.first, style: const TextStyle(color: AppColors.brand, fontWeight: FontWeight.w800))),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            Text('${s['relation'] ?? ''}  ·  ${s['profit_share_percent']}% profit', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                          ])),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            const Text('You owe', style: TextStyle(color: AppColors.muted, fontSize: 11.5)),
                            Text(inr(s['total_payable']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          ]),
                        ]),
                        const Divider(height: 22),
                        Row(children: [
                          Expanded(child: Stat('Gave', inr(s['total_given']))),
                          Expanded(child: Stat('Returned', inr(s['total_returned']))),
                          Expanded(child: Stat('Profit due', inr(s['profit_pending']))),
                        ]),
                      ]),
                    ),
                  ),
                if (rows.isEmpty) const Empty('No sources yet', icon: Icons.groups_outlined),
              ],
            );
          },
        ),
      ),
    );
  }
}

void _sourceForm(BuildContext context, {Map<String, dynamic>? source}) {
  final name = TextEditingController(text: source?['name'] as String?);
  final relation = TextEditingController(text: source?['relation'] as String?);
  final mobile = TextEditingController(text: source?['mobile'] as String?);
  final percent = TextEditingController(text: '${source?['profit_share_percent'] ?? 50}');
  final key = GlobalKey<FormState>();
  sheet<void>(context, title: source == null ? 'Add source' : 'Edit source', builder: (ctx) => Form(
        key: key,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextBox(controller: name, label: 'Name', required: true),
          const SizedBox(height: 12),
          TextBox(controller: relation, label: 'Relation (uncle, brother…)'),
          const SizedBox(height: 12),
          TextBox(controller: mobile, label: 'Mobile', keyboard: TextInputType.phone),
          const SizedBox(height: 12),
          MoneyField(controller: percent, label: 'Profit share %'),
          const SizedBox(height: 16),
          BusyButton(label: 'Save', onPressed: () async {
            if (!key.currentState!.validate()) return;
            final body = {'name': name.text.trim(), 'relation': relation.text.trim(), 'mobile': mobile.text.trim(), 'profit_share_percent': double.parse(percent.text)};
            final ok = await run(ctx, () => source == null ? Api.instance.post('sources', body) : Api.instance.put('sources/${source['id']}', body), success: 'Saved');
            if (ok && ctx.mounted) Navigator.pop(ctx);
          }),
        ]),
      ));
}

class SourceDetailScreen extends StatelessWidget {
  const SourceDetailScreen({super.key, required this.id, required this.name});
  final int id;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          load: () => Api.instance.get('sources/$id'),
          builder: (context, d, reload) {
            final s = d['source'] as Map<String, dynamic>;
            final ledger = (d['ledger'] as List).cast<Map<String, dynamic>>();
            final ipos = (d['ipos'] as List).cast<Map<String, dynamic>>();
            final payouts = (d['payouts'] as List).cast<Map<String, dynamic>>();

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Panel(
                  child: Column(children: [
                    Row(children: [
                      Expanded(child: Stat('You owe in total', inr(s['total_payable'], paise: true), big: true, color: AppColors.warn)),
                    ]),
                    const Divider(height: 26),
                    Row(children: [
                      Expanded(child: Stat('Gave you', inr(s['total_given']))),
                      Expanded(child: Stat('You returned', inr(s['total_returned']))),
                      Expanded(child: Stat('Money baaki', inr(s['balance_due']))),
                    ]),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: Stat('Profit earned', inr(s['profit_earned'], paise: true))),
                      Expanded(child: Stat('Profit paid', inr(s['profit_paid'], paise: true))),
                      Expanded(child: Stat('Profit due', inr(s['profit_pending'], paise: true))),
                    ]),
                    if (num0(s['blocked_in_ipos']) > 0) ...[
                      const SizedBox(height: 14),
                      Row(children: [Expanded(child: Stat('Locked in IPOs right now', inr(s['blocked_in_ipos'])))]),
                    ],
                  ]),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: FilledButton.icon(onPressed: () => _fundSheet(context, s, 'given'), icon: const Icon(Icons.south_west), label: const Text('Money in'))),
                  const SizedBox(width: 10),
                  Expanded(child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    onPressed: () => _paySheet(context, s),
                    icon: const Icon(Icons.north_east),
                    label: const Text('Pay'),
                  )),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: () => _statement(context, s), icon: const Icon(Icons.share_outlined), label: const Text('Statement'))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(onPressed: () => _sourceForm(context, source: s), icon: const Icon(Icons.edit_outlined), label: const Text('Edit'))),
                ]),
                if (ipos.isNotEmpty) ...[
                  const SectionTitle('IPO by IPO'),
                  Panel(padding: EdgeInsets.zero, child: Column(children: [
                    for (var n = 0; n < ipos.length; n++) ...[
                      if (n > 0) const Divider(),
                      ListTile(
                        title: Text('${ipos[n]['ipo']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${ipos[n]['applications']} applied · ${ipos[n]['allotted_apps']} allotted · ${inr(ipos[n]['applied'])} in'),
                        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(inr(ipos[n]['my_share'], paise: true), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.good)),
                          const Text('his share', style: TextStyle(fontSize: 11, color: AppColors.muted)),
                        ]),
                      ),
                    ],
                  ])),
                ],
                const SectionTitle('Money passbook'),
                if (ledger.isEmpty) const Empty('No money entries yet'),
                Panel(padding: EdgeInsets.zero, child: Column(children: [
                  for (var n = 0; n < ledger.length; n++) ...[
                    if (n > 0) const Divider(),
                    ListTile(
                      dense: true,
                      title: Text('${ledger[n]['description']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${dateText(ledger[n]['date'])}${(ledger[n]['notes'] ?? '').toString().isEmpty ? '' : ' · ${ledger[n]['notes']}'}'),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        if (num0(ledger[n]['given']) > 0) Text('+${inr(ledger[n]['given'])}', style: const TextStyle(color: AppColors.good, fontWeight: FontWeight.w800)),
                        if (num0(ledger[n]['returned']) > 0) Text('−${inr(ledger[n]['returned'])}', style: const TextStyle(color: AppColors.bad, fontWeight: FontWeight.w800)),
                        Text('bal ${inr(ledger[n]['balance'])}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                      ]),
                    ),
                  ],
                ])),
                if (payouts.isNotEmpty) ...[
                  const SectionTitle('Profit paid out'),
                  Panel(padding: EdgeInsets.zero, child: Column(children: [
                    for (var n = 0; n < payouts.length; n++) ...[
                      if (n > 0) const Divider(),
                      ListTile(dense: true, title: Text(inr(payouts[n]['amount'], paise: true), style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text('${dateText(payouts[n]['date'])} · from ${payouts[n]['account'] ?? '—'}')),
                    ],
                  ])),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _statement(BuildContext context, Map<String, dynamic> s) async {
    try {
      final r = await Api.instance.get('sources/${s['id']}/statement');
      final text = '${r['text']}';
      final phone = r['phone'] as String?;
      if (!context.mounted) return;
      sheet<void>(context, title: 'Statement', builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          constraints: const BoxConstraints(maxHeight: 280),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(12)),
          child: SingleChildScrollView(child: SelectableText(text)),
        ),
        const SizedBox(height: 14),
        if (phone != null)
          FilledButton.icon(
            onPressed: () => launchUrl(Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Send on WhatsApp'),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: text)); toast(ctx, 'Copied'); }, icon: const Icon(Icons.copy), label: const Text('Copy'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: () => SharePlus.instance.share(ShareParams(text: text)), icon: const Icon(Icons.ios_share), label: const Text('Share'))),
        ]),
      ]));
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  void _fundSheet(BuildContext context, Map<String, dynamic> s, String type) {
    final amount = TextEditingController();
    final notes = TextEditingController();
    final key = GlobalKey<FormState>();
    int? account;
    var kind = type;
    var date = DateTime.now();
    sheet<void>(context, title: '${s['name']}', builder: (ctx) => StatefulBuilder(builder: (ctx, set) => FutureBuilder(
          future: Lookups.accounts(),
          builder: (ctx, snap) {
            if (!snap.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
            return Form(
              key: key,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SegmentedButton<String>(
                  segments: const [ButtonSegment(value: 'given', label: Text('Money came in')), ButtonSegment(value: 'returned', label: Text('Money went back'))],
                  selected: {kind},
                  onSelectionChanged: (v) => set(() => kind = v.first),
                ),
                const SizedBox(height: 14),
                MoneyField(controller: amount),
                const SizedBox(height: 12),
                Pick<int>(label: kind == 'given' ? 'Into account' : 'From account', value: account, items: [for (final a in snap.data!) (a['id'] as int, '${a['name']}')], onChanged: (v) => set(() => account = v)),
                const SizedBox(height: 12),
                DateBox(value: date, onChanged: (d) => set(() => date = d)),
                const SizedBox(height: 12),
                TextBox(controller: notes, label: 'Note (optional)'),
                const SizedBox(height: 16),
                BusyButton(label: 'Save', onPressed: () async {
                  if (!key.currentState!.validate()) return;
                  final ok = await run(ctx, () => Api.instance.post('sources/${s['id']}/funds', {'type': kind, 'account_id': account, 'amount': double.parse(amount.text), 'transaction_date': apiDate(date), 'notes': notes.text.trim()}), success: 'Saved');
                  if (ok && ctx.mounted) Navigator.pop(ctx);
                }),
              ]),
            );
          },
        )));
  }

  void _paySheet(BuildContext context, Map<String, dynamic> s) {
    final principal = TextEditingController(text: num0(s['balance_due']) > 0 ? num0(s['balance_due']).toStringAsFixed(2) : '');
    final profit = TextEditingController(text: num0(s['profit_pending']) > 0 ? num0(s['profit_pending']).toStringAsFixed(2) : '');
    int? account;
    sheet<void>(context, title: 'Pay ${s['name']}', builder: (ctx) => StatefulBuilder(builder: (ctx, set) => FutureBuilder(
          future: Lookups.accounts(),
          builder: (ctx, snap) {
            if (!snap.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Pick<int>(label: 'Pay from account', value: account, items: [for (final a in snap.data!) (a['id'] as int, '${a['name']}  ·  ${inr(a['balance'])}')], onChanged: (v) => set(() => account = v)),
              const SizedBox(height: 12),
              MoneyField(controller: principal, label: 'His money (principal)', required: false),
              const SizedBox(height: 12),
              MoneyField(controller: profit, label: 'Profit share', required: false),
              const SizedBox(height: 6),
              const Text('Principal goes in his passbook as "returned", profit as a profit payout.', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              const SizedBox(height: 16),
              BusyButton(label: 'Pay now', icon: Icons.north_east, onPressed: () async {
                if (account == null) {
                  toast(ctx, 'Choose the account', error: true);
                  return;
                }
                final ok = await run(ctx, () => Api.instance.post('sources/${s['id']}/pay', {'account_id': account, 'principal': double.tryParse(principal.text) ?? 0, 'profit': double.tryParse(profit.text) ?? 0}), success: 'Paid');
                if (ok && ctx.mounted) Navigator.pop(ctx);
              }),
            ]);
          },
        )));
  }
}
