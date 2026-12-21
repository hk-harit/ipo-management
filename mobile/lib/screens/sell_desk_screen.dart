import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// After listing: send the sell request (9:00–9:30), then mark it sold (about 10:00).
class SellDeskScreen extends StatefulWidget {
  const SellDeskScreen({super.key, this.standalone = false});
  final bool standalone;

  @override
  State<SellDeskScreen> createState() => _SellDeskScreenState();
}

class _SellDeskScreenState extends State<SellDeskScreen> {
  String _stage = 'request';

  static const _stages = {'request': 'To request', 'waiting': 'Request sent', 'sold': 'Sold'};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sell Desk')),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          key: ValueKey(_stage),
          load: () => Api.instance.get('sell-desk', query: {'stage': _stage}),
          builder: (context, d, reload) {
            final counts = d['counts'] as Map<String, dynamic>;
            final groups = (d['groups'] as List).cast<Map<String, dynamic>>();
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Row(children: [
                  for (final e in _stages.entries)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: e.key == 'sold' ? 0 : 8),
                        child: _stageCard(e.key, e.value, counts[e.key] as Map<String, dynamic>),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                if (_stage == 'request' && groups.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () async {
                      if (await confirm(context, 'Send every request?', 'Mark all ${counts['request']['apps']} sell requests as sent.', ok: 'Mark all')) {
                        if (context.mounted) await run(context, () => Api.instance.post('sell-desk/request', {'all': true}), success: 'All requests marked as sent');
                      }
                    },
                    icon: const Icon(Icons.send_outlined),
                    label: const Text('All requests sent'),
                  ),
                if (groups.isEmpty) Empty(switch (_stage) { 'request' => 'Nothing to request', 'waiting' => 'No request is waiting', _ => 'Nothing sold yet' }, icon: Icons.sell_outlined),
                for (final g in groups) Padding(padding: const EdgeInsets.only(top: 12), child: _group(context, g)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stageCard(String key, String label, Map<String, dynamic> c) {
    final on = _stage == key;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _stage = key),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: on ? AppColors.brand : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? AppColors.brand : AppColors.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: on ? Colors.white70 : AppColors.muted)),
          const SizedBox(height: 4),
          Text('${c['apps']}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: on ? Colors.white : AppColors.ink)),
          Text('${c['shares']} shares', style: TextStyle(fontSize: 11.5, color: on ? Colors.white70 : AppColors.muted)),
        ]),
      ),
    );
  }

  Widget _group(BuildContext context, Map<String, dynamic> g) {
    final rows = (g['rows'] as List).cast<Map<String, dynamic>>();
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${g['account']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              Text('${g['count']} application(s) · ${g['shares']} shares', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ])),
            if (_stage == 'request')
              FilledButton.tonal(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 38)),
                onPressed: () => run(context, () => Api.instance.post('sell-desk/request', {'account_id': g['account_id']}), success: 'Requests marked as sent'),
                child: const Text('Request sent'),
              ),
            if (_stage == 'waiting')
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 38)),
                onPressed: () => _soldSheet(context, 'All of ${g['account']}', {'account_id': g['account_id']}, rows.length),
                child: const Text('All sold'),
              ),
          ]),
        ),
        const Divider(),
        for (var n = 0; n < rows.length; n++) ...[
          if (n > 0) const Divider(indent: 16),
          ListTile(
            dense: true,
            title: Text('${rows[n]['applicant']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${_stage == 'sold' ? rows[n]['shares_sold'] : rows[n]['shares_remaining']} shares${_stage == 'sold' ? ' · got ${inr(rows[n]['net_received'])}' : ''}'),
            trailing: switch (_stage) {
              'request' => IconButton(
                  tooltip: 'Request sent',
                  icon: const Icon(Icons.send_outlined, color: AppColors.brand),
                  onPressed: () => run(context, () => Api.instance.post('sell-desk/request', {'ids': [rows[n]['id']]}), success: 'Marked as sent'),
                ),
              'waiting' => Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: 'Undo', icon: const Icon(Icons.undo, color: AppColors.muted), onPressed: () => run(context, () => Api.instance.post('sell-desk/undo', {'id': rows[n]['id']}))),
                  FilledButton.tonal(style: FilledButton.styleFrom(minimumSize: const Size(0, 36)), onPressed: () => _soldSheet(context, '${rows[n]['applicant']}', {'ids': [rows[n]['id']]}, 1), child: const Text('Sold')),
                ]),
              _ => null,
            },
          ),
        ],
      ]),
    );
  }

  void _soldSheet(BuildContext context, String title, Map<String, dynamic> target, int count) {
    final price = TextEditingController();
    final charges = TextEditingController(text: '0');
    sheet<void>(context, title: 'Sold · $title', builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MoneyField(controller: price, label: 'Sale price per share'),
      const SizedBox(height: 12),
      MoneyField(controller: charges, label: 'Charges per application', required: false),
      const SizedBox(height: 6),
      Text('Applies to $count application(s). All remaining shares of each are sold.', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
      const SizedBox(height: 16),
      BusyButton(
        label: 'Mark sold',
        icon: Icons.check_circle_outline,
        onPressed: () async {
          final p = double.tryParse(price.text) ?? 0;
          if (p <= 0) {
            toast(ctx, 'Enter the sale price', error: true);
            return;
          }
          try {
            final r = await Api.instance.post('sell-desk/sold', {...target, 'price': p, 'charges': double.tryParse(charges.text) ?? 0});
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            Lookups.clear();
            dataVersion.value++;
            if (context.mounted) toast(context, '${r['sold']} sold · ${inr(r['net_credited'])} credited');
          } on ApiException catch (e) {
            if (ctx.mounted) toast(ctx, e.message, error: true);
          }
        },
      ),
    ]));
  }
}
