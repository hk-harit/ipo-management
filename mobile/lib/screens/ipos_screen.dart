import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'ipo_detail_screen.dart';

class IposScreen extends StatefulWidget {
  const IposScreen({super.key});

  @override
  State<IposScreen> createState() => _IposScreenState();
}

class _IposScreenState extends State<IposScreen> {
  final _search = TextEditingController();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('IPOs'),
          bottom: const TabBar(
            labelColor: AppColors.brand,
            indicatorColor: AppColors.brand,
            tabs: [Tab(text: 'Live'), Tab(text: 'Applied'), Tab(text: 'Closed')],
          ),
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => setState(() => _q = v.trim()),
              decoration: InputDecoration(
                hintText: 'Search an IPO',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _q.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() { _search.clear(); _q = ''; })),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(children: [
              _List(filter: 'live', q: _q),
              _List(filter: 'applied', q: _q),
              _List(filter: 'closed', q: _q),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.filter, required this.q});
  final String filter;
  final String q;

  @override
  Widget build(BuildContext context) {
    return Live(
      child: Loader<Map<String, dynamic>>(
        key: ValueKey('$filter-$q'),
        load: () => Api.instance.get('ipos', query: {'filter': filter, 'q': q}),
        builder: (context, d, reload) {
          final ipos = (d['ipos'] as List).cast<Map<String, dynamic>>();
          if (ipos.isEmpty) return ListView(children: const [Empty('No IPOs here', icon: Icons.rocket_launch_outlined)]);
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: ipos.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, n) => IpoTile(ipos[n]),
          );
        },
      ),
    );
  }
}

class IpoTile extends StatelessWidget {
  const IpoTile(this.i, {super.key});
  final Map<String, dynamic> i;

  @override
  Widget build(BuildContext context) {
    final apps = i['applications'] as int? ?? 0;
    return Panel(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => IpoDetailScreen(ipoId: i['id'] as int, title: '${i['name']}'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${i['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
          const SizedBox(width: 8),
          StatusChip('${i['status']}'),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 14, runSpacing: 4, children: [
          _meta(Icons.sell_outlined, '${i['price_band'] ?? '—'}'),
          if (i['lot_amount'] != null) _meta(Icons.inventory_2_outlined, '1 lot ${inr(i['lot_amount'])}'),
          _meta(Icons.event_outlined, '${dateShort(i['open_date'])} – ${dateShort(i['close_date'])}'),
          if (i['gmp'] != null) _meta(Icons.trending_up, 'GMP ${inr(i['gmp'])}'),
          if (i['issue_type'] != null) _meta(Icons.category_outlined, '${i['issue_type']}'),
        ]),
        if (apps > 0) ...[
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 8),
          Text('$apps ${apps == 1 ? 'application' : 'applications'} · ${inr(i['applied_amount'])}', style: const TextStyle(color: AppColors.brand, fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ]),
    );
  }

  Widget _meta(IconData icon, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: AppColors.muted),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
      ]);
}
