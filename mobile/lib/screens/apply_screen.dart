import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../widgets/common.dart';

/// Apply for an IPO for one or many applicants in one go.
class ApplyScreen extends StatefulWidget {
  const ApplyScreen({super.key, required this.ipo});
  final Map<String, dynamic> ipo;

  @override
  State<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends State<ApplyScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _amount;
  final _notes = TextEditingController();
  final _find = TextEditingController();
  int? _account;
  int? _source;
  bool _transferred = false;
  int? _fundingAccount;
  DateTime _date = DateTime.now();
  final Set<int> _picked = {};
  String _q = '';

  @override
  void initState() {
    super.initState();
    final lot = widget.ipo['lot_amount'];
    _amount = TextEditingController(text: lot == null ? '' : '${(lot as num).round()}');
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_picked.isEmpty) {
      toast(context, 'Choose at least one applicant', error: true);
      return;
    }
    final ok = await run(
      context,
      () => Api.instance.post('applications', {
        'ipo_id': widget.ipo['id'],
        'applicant_ids': _picked.toList(),
        'account_id': _account,
        'source_id': _source,
        'amount': double.parse(_amount.text),
        'funding_type': _transferred ? 'transferred' : 'direct',
        'funding_account_id': _transferred ? _fundingAccount : null,
        'applied_date': apiDate(_date),
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      }),
      success: '${_picked.length} application(s) added',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Apply · ${widget.ipo['name']}', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: FutureBuilder(
        future: Future.wait([Lookups.accounts(), Lookups.sources(), Lookups.applicants()]),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final accounts = snap.data![0];
          final sources = snap.data![1];
          final applicants = snap.data![2].where((a) => a['is_active'] == true && (_q.isEmpty || '${a['name']} ${a['pan_number']}'.toLowerCase().contains(_q.toLowerCase()))).toList();

          return Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
              Panel(
                child: Column(children: [
                  MoneyField(controller: _amount, label: 'Amount per application'),
                  const SizedBox(height: 12),
                  Pick<int>(label: 'Bank account', value: _account, items: [for (final a in accounts) (a['id'] as int, '${a['name']}  ·  ${inr(a['balance'])}')], onChanged: (v) => setState(() => _account = v)),
                  const SizedBox(height: 12),
                  Pick<int>(label: 'Whose money (source)', value: _source, allowNone: true, items: [for (final s in sources) (s['id'] as int, '${s['name']}')], onChanged: (v) => setState(() => _source = v)),
                  const SizedBox(height: 12),
                  DateBox(value: _date, label: 'Applied on', onChanged: (d) => setState(() => _date = d)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Money comes from another account'),
                    value: _transferred,
                    onChanged: (v) => setState(() => _transferred = v),
                  ),
                  if (_transferred)
                    Pick<int>(label: 'Funded from', value: _fundingAccount, items: [for (final a in accounts) (a['id'] as int, '${a['name']}')], onChanged: (v) => setState(() => _fundingAccount = v)),
                  const SizedBox(height: 12),
                  TextBox(controller: _notes, label: 'Notes (optional)'),
                ]),
              ),
              SectionTitle('Applicants · ${_picked.length} chosen', trailing: TextButton(
                onPressed: () => setState(() {
                  if (_picked.length == applicants.length) {
                    _picked.clear();
                  } else {
                    _picked.addAll(applicants.map((a) => a['id'] as int));
                  }
                }),
                child: Text(_picked.length == applicants.length && applicants.isNotEmpty ? 'Clear' : 'Select all'),
              )),
              TextField(controller: _find, onChanged: (v) => setState(() => _q = v), decoration: const InputDecoration(hintText: 'Search name or PAN', prefixIcon: Icon(Icons.search))),
              const SizedBox(height: 10),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final a in applicants)
                    CheckboxListTile(
                      dense: true,
                      value: _picked.contains(a['id']),
                      onChanged: (v) => setState(() => v == true ? _picked.add(a['id'] as int) : _picked.remove(a['id'])),
                      title: Text('${a['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${a['pan_number'] ?? 'No PAN'}'),
                    ),
                  if (applicants.isEmpty) const Empty('No applicants found'),
                ]),
              ),
              const SizedBox(height: 20),
              BusyButton(
                label: _picked.isEmpty ? 'Apply' : 'Apply for ${_picked.length}  ·  ${inr((double.tryParse(_amount.text) ?? 0) * _picked.length)}',
                icon: Icons.check_circle_outline,
                onPressed: _submit,
              ),
            ]),
          );
        },
      ),
    );
  }
}
