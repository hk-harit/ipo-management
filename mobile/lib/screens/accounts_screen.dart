import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Accounts'), actions: [
        IconButton(tooltip: 'Add account', icon: const Icon(Icons.add_circle_outline), onPressed: () => accountForm(context)),
      ]),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          load: () => Api.instance.get('accounts'),
          builder: (context, d, reload) {
            final rows = (d['accounts'] as List).cast<Map<String, dynamic>>();
            final live = rows.where((r) => r['is_active'] == true).toList();
            final total = live.fold<double>(0, (s, r) => s + num0(r['balance']));
            final blocked = live.fold<double>(0, (s, r) => s + num0(r['blocked']));
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Panel(child: Row(children: [
                  Expanded(child: Stat('Available in all accounts', inr(total), big: true)),
                  Expanded(child: Stat('Blocked in IPOs', inr(blocked))),
                ])),
                const SizedBox(height: 12),
                for (final a in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AccountDetailScreen(id: a['id'] as int, name: '${a['name']}'))),
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Icon(a['type'] == 'cash' ? Icons.payments_outlined : Icons.account_balance_outlined, color: a['is_active'] == true ? AppColors.brand : AppColors.muted),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${a['name']}${a['is_sub_account'] == true ? '  (sub)' : ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                          Text([a['holder_name'], a['bank_name']].where((e) => e != null && '$e'.isNotEmpty).join(' · '), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                        ])),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(inr(a['balance']), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: num0(a['balance']) < 0 ? AppColors.bad : AppColors.ink)),
                          if (num0(a['blocked']) > 0) Text('${inrShort(a['blocked'])} blocked', style: const TextStyle(fontSize: 11.5, color: AppColors.warn)),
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
}

void accountForm(BuildContext context, {Map<String, dynamic>? account}) {
  final name = TextEditingController(text: account?['name'] as String?);
  final holder = TextEditingController(text: account?['holder_name'] as String?);
  final bank = TextEditingController(text: account?['bank_name'] as String?);
  final number = TextEditingController(text: account?['account_number'] as String?);
  final opening = TextEditingController(text: account == null ? '0' : '${account['opening_balance']}');
  final key = GlobalKey<FormState>();
  var type = (account?['type'] as String?) ?? 'bank';
  sheet<void>(context, title: account == null ? 'Add account' : 'Edit account', builder: (ctx) => StatefulBuilder(builder: (ctx, set) => Form(
        key: key,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextBox(controller: name, label: 'Account name', required: true),
          const SizedBox(height: 12),
          SegmentedButton<String>(segments: const [ButtonSegment(value: 'bank', label: Text('Bank')), ButtonSegment(value: 'cash', label: Text('Cash'))], selected: {type}, onSelectionChanged: (v) => set(() => type = v.first)),
          const SizedBox(height: 12),
          TextBox(controller: holder, label: 'Holder name'),
          if (type == 'bank') ...[
            const SizedBox(height: 12),
            TextBox(controller: bank, label: 'Bank name'),
            const SizedBox(height: 12),
            TextBox(controller: number, label: 'Account number', keyboard: TextInputType.number),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: opening,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: const InputDecoration(labelText: 'Opening balance', prefixText: '₹ ', helperText: 'What the account held before you started using the app'),
          ),
          const SizedBox(height: 16),
          BusyButton(label: 'Save', onPressed: () async {
            if (!key.currentState!.validate()) return;
            final body = {'name': name.text.trim(), 'type': type, 'holder_name': holder.text.trim(), 'bank_name': bank.text.trim(), 'account_number': number.text.trim(), 'opening_balance': double.tryParse(opening.text) ?? 0, 'parent_id': account?['parent_id']};
            final ok = await run(ctx, () => account == null ? Api.instance.post('accounts', body) : Api.instance.put('accounts/${account['id']}', body), success: 'Saved');
            if (ok && ctx.mounted) Navigator.pop(ctx);
          }),
        ]),
      )));
}

class AccountDetailScreen extends StatelessWidget {
  const AccountDetailScreen({super.key, required this.id, required this.name});
  final int id;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          load: () => Api.instance.get('accounts/$id'),
          builder: (context, d, reload) {
            final a = d['account'] as Map<String, dynamic>;
            final ledger = (d['ledger'] as List).cast<Map<String, dynamic>>();
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Panel(child: Column(children: [
                  Row(children: [Expanded(child: Stat('Balance', inr(a['balance'], paise: true), big: true, color: num0(a['balance']) < 0 ? AppColors.bad : AppColors.ink))]),
                  const Divider(height: 24),
                  Row(children: [
                    Expanded(child: Stat('Blocked in IPOs', inr(a['blocked']))),
                    Expanded(child: Stat('In shares', inr(a['invested']))),
                    Expanded(child: Stat('Opening', inr(a['opening_balance']))),
                  ]),
                ])),
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: () => accountForm(context, account: a), icon: const Icon(Icons.edit_outlined), label: const Text('Edit account')),
                const SectionTitle('Passbook'),
                if (ledger.isEmpty) const Empty('Nothing in this account yet'),
                Panel(padding: EdgeInsets.zero, child: Column(children: [
                  for (var n = 0; n < ledger.length; n++) ...[
                    if (n > 0) const Divider(),
                    ListTile(
                      dense: true,
                      title: Text('${ledger[n]['description']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                      subtitle: Text(dateText(ledger[n]['date'])),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        if (num0(ledger[n]['credit']) > 0) Text('+${inr(ledger[n]['credit'], paise: true)}', style: const TextStyle(color: AppColors.good, fontWeight: FontWeight.w800)),
                        if (num0(ledger[n]['debit']) > 0) Text('−${inr(ledger[n]['debit'], paise: true)}', style: const TextStyle(color: AppColors.bad, fontWeight: FontWeight.w800)),
                        Text('bal ${inr(ledger[n]['balance'])}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                      ]),
                    ),
                  ],
                ])),
              ],
            );
          },
        ),
      ),
    );
  }
}
