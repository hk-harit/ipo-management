import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../widgets/common.dart';
import 'ipo_detail_screen.dart';

/// Every application across all IPOs, filtered by status or searched by name / PAN.
class ApplicationsScreen extends StatefulWidget {
  const ApplicationsScreen({super.key});

  @override
  State<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends State<ApplicationsScreen> {
  String _status = '';
  String _q = '';
  final _search = TextEditingController();

  static const _filters = {'': 'All', 'applied': 'Waiting', 'allotted': 'Allotted', 'sold': 'Sold', 'not_allotted': 'Refund due', 'refunded': 'Refunded'};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Applications')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(controller: _search, onSubmitted: (v) => setState(() => _q = v.trim()), decoration: const InputDecoration(hintText: 'Search applicant or PAN', prefixIcon: Icon(Icons.search))),
        ),
        SizedBox(
          height: 38,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            for (final e in _filters.entries)
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(e.value), selected: _status == e.key, onSelected: (_) => setState(() => _status = e.key))),
          ]),
        ),
        Expanded(
          child: Live(
            child: Loader<Map<String, dynamic>>(
              key: ValueKey('$_status-$_q'),
              load: () => Api.instance.get('applications', query: {'status': _status, 'q': _q}),
              builder: (context, d, reload) {
                final rows = (d['applications'] as List).cast<Map<String, dynamic>>();
                if (rows.isEmpty) return ListView(children: const [Empty('No applications found')]);
                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: rows.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, n) => n == rows.length
                      ? Padding(padding: const EdgeInsets.all(8), child: Center(child: Text('Showing ${rows.length} of ${d['total']}', style: const TextStyle(color: Colors.grey))))
                      : ApplicationTile(rows[n], showIpo: true),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
