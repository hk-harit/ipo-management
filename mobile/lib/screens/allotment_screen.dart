import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// Allotment Entry: record an IPO's result for all its applications in one go.
class AllotmentScreen extends StatefulWidget {
  const AllotmentScreen({super.key, required this.ipoId, required this.title});
  final int ipoId;
  final String title;

  @override
  State<AllotmentScreen> createState() => _AllotmentScreenState();
}

class _AllotmentScreenState extends State<AllotmentScreen> {
  List<Map<String, dynamic>> _apps = [];
  int _lotSize = 0;
  final Map<int, String> _result = {};
  final Map<int, String> _original = {};
  final Map<int, TextEditingController> _shares = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _resultOf(String status) => switch (status) { 'allotted' || 'partial_allotted' => 'allotted', 'not_allotted' || 'refunded' => 'not_allotted', _ => 'pending' };

  Future<void> _load() async {
    try {
      final d = await Api.instance.get('ipos/${widget.ipoId}');
      _lotSize = (d['ipo']['lot_size'] as int?) ?? 0;
      _apps = (d['applications'] as List).cast<Map<String, dynamic>>().where((a) => ['applied', 'allotted', 'not_allotted', 'refunded'].contains(a['status'])).toList();
      for (final a in _apps) {
        final id = a['id'] as int;
        _result[id] = _original[id] = _resultOf('${a['status']}');
        final shares = a['shares_allotted'] as int?;
        _shares[id] = TextEditingController(text: shares != null && shares > 0 ? '$shares' : (_lotSize > 0 ? '$_lotSize' : ''));
      }
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  int get _changes => _result.entries.where((e) => e.value != _original[e.key]).length;

  Future<void> _save() async {
    final rows = [
      for (final e in _result.entries)
        if (e.value != _original[e.key]) {'id': e.key, 'result': e.value, 'shares': int.tryParse(_shares[e.key]!.text) ?? 0},
    ];
    if (rows.isEmpty) return;
    final ok = await run(context, () => Api.instance.post('ipos/${widget.ipoId}/allotment', {'rows': rows}), success: 'Allotment saved');
    if (ok && mounted) Navigator.pop(context);
  }

  void _paste() {
    final text = TextEditingController();
    bool rest = true;
    sheet<void>(context, title: 'Paste allotted PANs', builder: (ctx) {
      return StatefulBuilder(builder: (ctx, set) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('One PAN per line. You can add the shares after a PAN, like "ABCDE1234F 12".', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          TextField(controller: text, maxLines: 8, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(hintText: 'ABCDE1234F\nPQRSX5678K 22')),
          CheckboxListTile(contentPadding: EdgeInsets.zero, value: rest, onChanged: (v) => set(() => rest = v ?? true), title: const Text('Mark every other waiting application as not allotted')),
          const SizedBox(height: 8),
          BusyButton(
            label: 'Apply to the list',
            onPressed: () async {
              try {
                final r = await Api.instance.post('ipos/${widget.ipoId}/allotment/paste', {'text': text.text, 'mark_rest': rest});
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                final missing = (r['pans_not_found'] as List).length;
                if (!mounted) return;
                toast(context, '${r['allotted']} allotted · ${r['not_allotted']} not allotted${missing > 0 ? ' · $missing PAN(s) not found here' : ''}');
                dataVersion.value++;
                setState(() => _loading = true);
                await _load();
              } on ApiException catch (e) {
                if (ctx.mounted) toast(ctx, e.message, error: true);
              }
            },
          ),
        ]);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Allotment · ${widget.title}', maxLines: 1, overflow: TextOverflow.ellipsis), actions: [
        TextButton.icon(onPressed: _loading ? null : _paste, icon: const Icon(Icons.content_paste), label: const Text('Paste PANs')),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _apps.isEmpty
                  ? const Empty('No applications to enter a result for')
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
                      for (final a in _apps) _row(a),
                    ]),
      bottomNavigationBar: _changes == 0
          ? null
          : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: BusyButton(label: 'Save $_changes change(s)', icon: Icons.save_outlined, onPressed: _save))),
    );
  }

  Widget _row(Map<String, dynamic> a) {
    final id = a['id'] as int;
    final refunded = a['status'] == 'refunded';
    final value = _result[id]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${a['applicant']?['name']}', style: const TextStyle(fontWeight: FontWeight.w800))),
            Text('${a['applicant']?['pan'] ?? ''}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          if (refunded)
            const Text('Refund already received', style: TextStyle(color: AppColors.muted))
          else
            Row(children: [
              Expanded(
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: const [
                    ButtonSegment(value: 'pending', label: Text('Waiting')),
                    ButtonSegment(value: 'allotted', label: Text('Allotted')),
                    ButtonSegment(value: 'not_allotted', label: Text('No')),
                  ],
                  selected: {value},
                  onSelectionChanged: (s) => setState(() => _result[id] = s.first),
                ),
              ),
              if (value == 'allotted') ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 70,
                  child: TextField(controller: _shares[id], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Shares', isDense: true)),
                ),
              ],
            ]),
        ]),
      ),
    );
  }
}
