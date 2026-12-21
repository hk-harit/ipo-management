import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// Money Desk: moving money between accounts, and expenses / udhar / salary.
class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Money Desk'),
          bottom: const TabBar(labelColor: AppColors.brand, indicatorColor: AppColors.brand, tabs: [Tab(text: 'Expenses & udhar'), Tab(text: 'Transfers')]),
        ),
        body: const TabBarView(children: [_Expenses(), _Transfers()]),
      ),
    );
  }
}

const _typeLabels = {'expense': 'Expense', 'udhar_given': 'Udhar given', 'udhar_received': 'Udhar received', 'salary': 'Salary'};

class _Expenses extends StatelessWidget {
  const _Expenses();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _form(context), icon: const Icon(Icons.add), label: const Text('Add')),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          load: () => Api.instance.get('expenses'),
          builder: (context, d, reload) {
            final rows = (d['expenses'] as List).cast<Map<String, dynamic>>();
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                Panel(child: Row(children: [
                  Expanded(child: Stat('Spent this month', inr(d['this_month']), big: true)),
                  Expanded(child: Stat('Udhar to get back', inr(d['udhar_pending']), color: AppColors.warn)),
                ])),
                const SizedBox(height: 12),
                if (rows.isEmpty) const Empty('No entries yet', icon: Icons.receipt_long_outlined),
                for (final e in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${e['description']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text('${dateText(e['date'])} · ${e['account'] ?? '—'}${(e['notes'] ?? '').toString().isEmpty ? '' : ' · ${e['notes']}'}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                          if (e['type'] == 'udhar_given' && e['status'] == 'pending')
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: InkWell(
                                onTap: () async {
                                  if (await confirm(context, 'Mark as settled?', '${e['person_name'] ?? 'They'} paid ${inr(e['amount'])} back.')) {
                                    if (context.mounted) await run(context, () => Api.instance.post('expenses/${e['id']}/settle'), success: 'Marked settled');
                                  }
                                },
                                child: const Text('Mark as paid back', style: TextStyle(color: AppColors.brand, fontWeight: FontWeight.w700, fontSize: 12.5)),
                              ),
                            ),
                        ])),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(
                            '${(e['type'] == 'udhar_received' || e['type'] == 'salary') ? '+' : '−'}${inr(e['amount'])}',
                            style: TextStyle(fontWeight: FontWeight.w800, color: (e['type'] == 'udhar_received' || e['type'] == 'salary') ? AppColors.good : AppColors.ink),
                          ),
                          if (e['type'] == 'udhar_given') StatusChip(e['status'] == 'pending' ? 'not_allotted' : 'refunded'),
                        ]),
                      ]),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _form(BuildContext context) {
    final amount = TextEditingController();
    final category = TextEditingController();
    final person = TextEditingController();
    final notes = TextEditingController();
    final key = GlobalKey<FormState>();
    var type = 'expense';
    int? account;
    var date = DateTime.now();
    sheet<void>(context, title: 'Add entry', builder: (ctx) => StatefulBuilder(builder: (ctx, set) => FutureBuilder(
          future: Lookups.accounts(),
          builder: (ctx, snap) {
            if (!snap.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
            return Form(
              key: key,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Pick<String>(label: 'Type', value: type, items: [for (final e in _typeLabels.entries) (e.key, e.value)], onChanged: (v) => set(() => type = v ?? 'expense')),
                const SizedBox(height: 12),
                MoneyField(controller: amount),
                const SizedBox(height: 12),
                Pick<int>(label: 'Account', value: account, items: [for (final a in snap.data!) (a['id'] as int, '${a['name']}')], onChanged: (v) => set(() => account = v)),
                const SizedBox(height: 12),
                if (type == 'expense') TextBox(controller: category, label: 'What for (category)'),
                if (type == 'udhar_given' || type == 'udhar_received') TextBox(controller: person, label: 'Person name', required: true),
                const SizedBox(height: 12),
                DateBox(value: date, onChanged: (d) => set(() => date = d)),
                const SizedBox(height: 12),
                TextBox(controller: notes, label: 'Note (optional)'),
                const SizedBox(height: 16),
                BusyButton(label: 'Save', onPressed: () async {
                  if (!key.currentState!.validate()) return;
                  final ok = await run(ctx, () => Api.instance.post('expenses', {
                        'type': type, 'amount': double.parse(amount.text), 'account_id': account, 'expense_date': apiDate(date),
                        'category': category.text.trim(), 'person_name': person.text.trim(), 'notes': notes.text.trim(),
                      }), success: 'Saved');
                  if (ok && ctx.mounted) Navigator.pop(ctx);
                }),
              ]),
            );
          },
        )));
  }
}

class _Transfers extends StatelessWidget {
  const _Transfers();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _form(context), icon: const Icon(Icons.swap_horiz), label: const Text('Transfer')),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          load: () => Api.instance.get('transfers'),
          builder: (context, d, reload) {
            final rows = (d['transfers'] as List).cast<Map<String, dynamic>>();
            if (rows.isEmpty) return ListView(children: const [Empty('No transfers yet', icon: Icons.swap_horiz)]);
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, n) {
                final t = rows[n];
                return Panel(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    const Icon(Icons.swap_horiz, color: AppColors.brand),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${t['from']}  →  ${t['to']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${dateText(t['date'])}${(t['notes'] ?? '').toString().isEmpty ? '' : ' · ${t['notes']}'}', style: const TextStyle(color: AppColors.muted, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ])),
                    Text(inr(t['amount']), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _form(BuildContext context) {
    final amount = TextEditingController();
    final notes = TextEditingController();
    final key = GlobalKey<FormState>();
    int? from;
    int? to;
    var date = DateTime.now();
    sheet<void>(context, title: 'Move money', builder: (ctx) => StatefulBuilder(builder: (ctx, set) => FutureBuilder(
          future: Lookups.accounts(),
          builder: (ctx, snap) {
            if (!snap.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
            final items = [for (final a in snap.data!) (a['id'] as int, '${a['name']}  ·  ${inr(a['balance'])}')];
            return Form(
              key: key,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Pick<int>(label: 'From', value: from, items: items, onChanged: (v) => set(() => from = v)),
                const SizedBox(height: 12),
                Pick<int>(label: 'To', value: to, items: items, onChanged: (v) => set(() => to = v)),
                const SizedBox(height: 12),
                MoneyField(controller: amount),
                const SizedBox(height: 12),
                DateBox(value: date, onChanged: (d) => set(() => date = d)),
                const SizedBox(height: 12),
                TextBox(controller: notes, label: 'Note (optional)'),
                const SizedBox(height: 16),
                BusyButton(label: 'Transfer', onPressed: () async {
                  if (!key.currentState!.validate()) return;
                  final ok = await run(ctx, () => Api.instance.post('transfers', {'from_account_id': from, 'to_account_id': to, 'amount': double.parse(amount.text), 'transfer_date': apiDate(date), 'notes': notes.text.trim()}), success: 'Transferred');
                  if (ok && ctx.mounted) Navigator.pop(ctx);
                }),
              ]),
            );
          },
        )));
  }
}
