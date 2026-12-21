import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'khata_book_screen.dart';

/// Khata: separate ledgers, one per month (my own income/expense) or per friend.
/// Green = money in / I will get. Red = expense / I have to give.
class KhataScreen extends StatelessWidget {
  const KhataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Khata')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newBook(context),
        icon: const Icon(Icons.add),
        label: const Text('New khata'),
      ),
      body: Live(
        child: Loader<Map<String, dynamic>>(
          load: () => Api.instance.get('khata'),
          builder: (context, d, reload) {
            final books = (d['books'] as List).cast<Map<String, dynamic>>();
            final mine = books.where((b) => b['kind'] == 'personal').toList();
            final friends = books.where((b) => b['kind'] != 'personal').toList();
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                children: [
                  Row(children: [
                    Expanded(child: _total('Mane malshe', num0(d['to_get']), AppColors.good)),
                    const SizedBox(width: 10),
                    Expanded(child: _total('Mare aapvana', num0(d['to_give']), AppColors.bad)),
                  ]),
                  const SizedBox(height: 16),
                  const SectionTitle('My khata (income / expense)'),
                  if (mine.isEmpty) const Empty('No personal khata yet. Tap New khata and make one, e.g. December.', icon: Icons.menu_book_outlined),
                  for (final b in mine) _row(context, b),
                  const SizedBox(height: 12),
                  const SectionTitle('Friends'),
                  if (friends.isEmpty) const Empty('No friend khata yet.', icon: Icons.people_outline),
                  for (final b in friends) _row(context, b),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _total(String label, double value, Color color) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12.5)),
          const SizedBox(height: 4),
          Text(inr(value), style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 20)),
        ]),
      );

  Widget _row(BuildContext context, Map<String, dynamic> b) {
    final bal = num0(b['balance']);
    final personal = b['kind'] == 'personal';
    final color = bal < 0 ? AppColors.bad : (bal > 0 ? AppColors.good : AppColors.muted);
    final caption = personal ? (bal < 0 ? 'overspent' : 'saved') : (bal < 0 ? 'you give' : (bal > 0 ? 'you get' : 'settled'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => KhataBookScreen(bookId: b['id'] as int, name: '${b['name']}', kind: '${b['kind']}'))),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          CircleAvatar(
            backgroundColor: AppColors.brand.withValues(alpha: 0.12),
            child: personal ? const Icon(Icons.menu_book_outlined, color: AppColors.brand, size: 20) : Text('${b['name']}'.characters.first.toUpperCase(), style: const TextStyle(color: AppColors.brand, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('${b['name']}', style: const TextStyle(fontWeight: FontWeight.w800))),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(inr(bal.abs()), style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 16)),
            Text(caption, style: TextStyle(color: color, fontSize: 11.5)),
          ]),
        ]),
      ),
    );
  }

  void _newBook(BuildContext context) {
    final name = TextEditingController();
    final phone = TextEditingController();
    String kind = 'personal';
    final key = GlobalKey<FormState>();
    sheet<void>(context, title: 'New khata', builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => Form(
            key: key,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'personal', label: Text('My khata'), icon: Icon(Icons.menu_book_outlined)),
                  ButtonSegment(value: 'party', label: Text('Friend'), icon: Icon(Icons.person_outline)),
                ],
                selected: {kind},
                onSelectionChanged: (s) => setS(() => kind = s.first),
              ),
              const SizedBox(height: 6),
              Text(
                kind == 'personal' ? 'Your own income and expense, e.g. December.' : 'Someone you gave money to (or took from).',
                style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextBox(controller: name, label: kind == 'personal' ? 'Name (e.g. December)' : 'Friend name', required: true),
              if (kind == 'party') ...[
                const SizedBox(height: 12),
                TextBox(controller: phone, label: 'Phone (optional)', keyboard: TextInputType.phone),
              ],
              const SizedBox(height: 16),
              BusyButton(label: 'Create', onPressed: () async {
                if (!key.currentState!.validate()) return;
                final ok = await run(ctx, () => Api.instance.post('khata', {'name': name.text.trim(), 'kind': kind, 'phone': phone.text.trim()}), success: 'Khata created');
                if (ok && ctx.mounted) Navigator.pop(ctx);
              }),
            ]),
          ),
        ));
  }
}
