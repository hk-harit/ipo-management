import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// One khata: balance on top, entries below, two big buttons at the bottom.
/// Green (plus) = money in / I will get. Red (minus) = expense / I give.
class KhataBookScreen extends StatelessWidget {
  const KhataBookScreen({super.key, required this.bookId});
  final int bookId;

  @override
  Widget build(BuildContext context) {
    return Live(
      child: Loader<Map<String, dynamic>>(
        load: () => Api.instance.get('khata/$bookId'),
        builder: (context, d, reload) {
          final book = d['book'] as Map<String, dynamic>;
          final entries = (d['entries'] as List).cast<Map<String, dynamic>>();
          final personal = book['kind'] == 'personal';
          final bal = num0(book['balance']);
          final color = bal < 0 ? AppColors.bad : AppColors.good;
          final plusLabel = personal ? 'Income' : 'Me aapya';
          final minusLabel = personal ? 'Expense' : 'Mane malya';
          final summary = personal
              ? (bal < 0 ? 'Overspent' : 'Left')
              : (bal < 0 ? 'Tamare aapvana' : (bal > 0 ? 'Mane malshe' : 'Hisab pura'));

          return Scaffold(
            appBar: AppBar(title: Text('${book['name']}'), actions: [
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
                if (await confirm(context, 'Delete khata?', 'This khata and all its entries will be removed.', ok: 'Delete') && context.mounted) {
                  final ok = await run(context, () => Api.instance.delete('khata/$bookId'), success: 'Deleted');
                  if (ok && context.mounted) Navigator.pop(context);
                }
              }),
            ]),
            body: RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                    child: Column(children: [
                      Text(summary, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(inr(bal.abs()), style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 32)),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: _mini(plusLabel, num0(book['plus']), AppColors.good)),
                        Expanded(child: _mini(minusLabel, num0(book['minus']), AppColors.bad)),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  if (entries.isEmpty) const Empty('No entries yet.', icon: Icons.receipt_long_outlined),
                  for (final e in entries) _entry(context, e),
                ],
              ),
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(children: [
                  Expanded(child: _button(context, minusLabel, AppColors.bad, 'minus', personal)),
                  const SizedBox(width: 12),
                  Expanded(child: _button(context, plusLabel, AppColors.good, 'plus', personal)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _mini(String label, double v, Color c) => Column(children: [
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        Text(inr(v), style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 15)),
      ]);

  Widget _button(BuildContext context, String label, Color c, String dir, bool personal) => FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: c, minimumSize: const Size(0, 52)),
        onPressed: () => _form(context, dir, personal),
        icon: Icon(dir == 'plus' ? Icons.add : Icons.remove),
        label: Text(label),
      );

  Widget _entry(BuildContext context, Map<String, dynamic> e) {
    final plus = e['direction'] == 'plus';
    final c = plus ? AppColors.good : AppColors.bad;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        onTap: () => _form(context, e['direction'] as String, false, entry: e),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(width: 4, height: 38, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((e['note'] as String?)?.isNotEmpty == true ? '${e['note']}' : (plus ? 'In' : 'Out'), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${dateText(e['date'] as String?)} · bal ${inr(num0(e['balance_after']))}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ])),
          Text('${plus ? '+' : '−'}${inr(num0(e['amount']))}', style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 16)),
        ]),
      ),
    );
  }

  void _form(BuildContext context, String dir, bool personal, {Map<String, dynamic>? entry}) {
    final amount = TextEditingController(text: entry == null ? '' : '${num0(entry['amount']) == num0(entry['amount']).roundToDouble() ? num0(entry['amount']).toStringAsFixed(0) : entry['amount']}');
    final note = TextEditingController(text: entry?['note'] as String?);
    var date = entry == null ? DateTime.now() : (DateTime.tryParse('${entry['date']}') ?? DateTime.now());
    final key = GlobalKey<FormState>();
    final plus = dir == 'plus';
    final title = entry != null ? 'Edit entry' : (plus ? (personal ? 'Income' : 'Me aapya') : (personal ? 'Expense' : 'Mane malya'));
    sheet<void>(context, title: title, builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => Form(
            key: key,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              MoneyField(controller: amount),
              const SizedBox(height: 12),
              TextBox(controller: note, label: 'Note (optional)'),
              const SizedBox(height: 12),
              DateBox(value: date, onChanged: (d) => setS(() => date = d)),
              const SizedBox(height: 16),
              BusyButton(label: 'Save', onPressed: () async {
                if (!key.currentState!.validate()) return;
                final body = {'direction': dir, 'amount': double.parse(amount.text), 'note': note.text.trim(), 'entry_date': apiDate(date)};
                final ok = await run(ctx, () => entry == null ? Api.instance.post('khata/$bookId/entries', body) : Api.instance.put('khata-entries/${entry['id']}', body), success: 'Saved');
                if (ok && ctx.mounted) Navigator.pop(ctx);
              }),
              if (entry != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () async {
                    if (await confirm(ctx, 'Delete entry?', 'This cannot be undone.', ok: 'Delete') && ctx.mounted) {
                      final ok = await run(ctx, () => Api.instance.delete('khata-entries/${entry['id']}'), success: 'Deleted');
                      if (ok && ctx.mounted) Navigator.pop(ctx);
                    }
                  },
                  child: const Text('Delete', style: TextStyle(color: AppColors.bad)),
                ),
              ],
            ]),
          ),
        ));
  }
}
