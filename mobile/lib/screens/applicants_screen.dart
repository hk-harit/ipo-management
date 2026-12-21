import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class ApplicantsScreen extends StatefulWidget {
  const ApplicantsScreen({super.key});

  @override
  State<ApplicantsScreen> createState() => _ApplicantsScreenState();
}

class _ApplicantsScreenState extends State<ApplicantsScreen> {
  final _search = TextEditingController();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Applicants'), actions: [IconButton(icon: const Icon(Icons.person_add_alt_1_outlined), onPressed: () => _form(context))]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(controller: _search, onSubmitted: (v) => setState(() => _q = v.trim()), decoration: const InputDecoration(hintText: 'Search name or PAN', prefixIcon: Icon(Icons.search))),
        ),
        Expanded(
          child: Live(
            child: Loader<Map<String, dynamic>>(
              key: ValueKey(_q),
              load: () => Api.instance.get('applicants', query: {'q': _q}),
              builder: (context, d, reload) {
                final rows = (d['applicants'] as List).cast<Map<String, dynamic>>();
                if (rows.isEmpty) return ListView(children: const [Empty('No applicants', icon: Icons.person_outline)]);
                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, n) => Panel(
                    onTap: () => _form(context, applicant: rows[n]),
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      CircleAvatar(backgroundColor: AppColors.brand.withValues(alpha: 0.12), child: Text('${rows[n]['name']}'.characters.first.toUpperCase(), style: const TextStyle(color: AppColors.brand, fontWeight: FontWeight.w800))),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${rows[n]['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('${rows[n]['pan_number'] ?? 'No PAN'}${(rows[n]['relation'] ?? '').toString().isEmpty ? '' : ' · ${rows[n]['relation']}'}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                      ])),
                      Text('${rows[n]['applications'] ?? 0} apps', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }

  void _form(BuildContext context, {Map<String, dynamic>? applicant}) {
    final name = TextEditingController(text: applicant?['name'] as String?);
    final relation = TextEditingController(text: applicant?['relation'] as String?);
    final pan = TextEditingController(text: applicant?['pan_number'] as String?);
    final demat = TextEditingController(text: applicant?['demat_account'] as String?);
    final key = GlobalKey<FormState>();
    sheet<void>(context, title: applicant == null ? 'Add applicant' : 'Edit applicant', builder: (ctx) => Form(
          key: key,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextBox(controller: name, label: 'Name', required: true),
            const SizedBox(height: 12),
            TextFormField(
              controller: pan,
              textCapitalization: TextCapitalization.characters,
              maxLength: 10,
              decoration: const InputDecoration(labelText: 'PAN', counterText: ''),
              validator: (v) => (v ?? '').isEmpty || RegExp(r'^[A-Za-z]{5}[0-9]{4}[A-Za-z]$').hasMatch(v!) ? null : 'PAN looks wrong',
            ),
            const SizedBox(height: 12),
            TextBox(controller: relation, label: 'Relation'),
            const SizedBox(height: 12),
            TextBox(controller: demat, label: 'Demat account'),
            const SizedBox(height: 16),
            BusyButton(label: 'Save', onPressed: () async {
              if (!key.currentState!.validate()) return;
              final body = {'name': name.text.trim(), 'relation': relation.text.trim(), 'pan_number': pan.text.trim().isEmpty ? null : pan.text.trim().toUpperCase(), 'demat_account': demat.text.trim()};
              final ok = await run(ctx, () => applicant == null ? Api.instance.post('applicants', body) : Api.instance.put('applicants/${applicant['id']}', body), success: 'Saved');
              if (ok && ctx.mounted) Navigator.pop(ctx);
            }),
          ]),
        ));
  }
}
