import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';

/// Loads data once, shows a spinner / error with retry, supports pull-to-refresh.
/// The builder must return a scrollable (ListView) so pull-to-refresh works.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<Loader<T>> createState() => LoaderState<T>();
}

class LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final d = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_data == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.muted),
            const SizedBox(height: 12),
            Text('$_error', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            OutlinedButton.icon(onPressed: reload, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ]),
        ),
      );
    }
    return RefreshIndicator(onRefresh: reload, child: widget.builder(context, _data as T, reload));
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final inner = Padding(padding: padding, child: child);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? inner : InkWell(onTap: onTap, child: inner),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink))),
          if (trailing != null) trailing!,
        ]),
      );
}

class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key, this.color, this.big = false, this.align = CrossAxisAlignment.start});
  final String label;
  final String value;
  final Color? color;
  final bool big;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: align, children: [
        Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 3),
        Text(value, style: TextStyle(fontSize: big ? 22 : 15, fontWeight: FontWeight.w800, color: color ?? AppColors.ink)),
      ]);
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (Color c, String label) = switch (status) {
      'applied' => (AppColors.info, 'Waiting'),
      'allotted' => (AppColors.good, 'Allotted'),
      'partial_allotted' => (AppColors.good, 'Part allotted'),
      'sold' => (const Color(0xFF7C3AED), 'Sold'),
      'not_allotted' => (AppColors.warn, 'Refund due'),
      'refunded' => (AppColors.muted, 'Refunded'),
      'open' => (AppColors.good, 'Open'),
      'upcoming' => (AppColors.info, 'Upcoming'),
      'closed' => (AppColors.muted, 'Closed'),
      'listed' => (AppColors.muted, 'Listed'),
      _ => (AppColors.muted, status),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

class Empty extends StatelessWidget {
  const Empty(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 42, color: AppColors.line),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
        ]),
      );
}

void toast(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? AppColors.bad : AppColors.ink,
      behavior: SnackBarBehavior.floating,
    ));
}

/// Runs an API action, reports errors, returns true on success.
Future<bool> run(BuildContext context, Future<dynamic> Function() action, {String? success}) async {
  try {
    await action();
    Lookups.clear();
    dataVersion.value++;
    if (context.mounted && success != null) toast(context, success);
    return true;
  } on ApiException catch (e) {
    if (context.mounted) toast(context, e.message, error: true);
    return false;
  }
}

/// A bottom sheet that lifts above the keyboard.
Future<T?> sheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
          ]),
          const SizedBox(height: 8),
          builder(ctx),
        ]),
      ),
    ),
  );
}

Future<bool> confirm(BuildContext context, String title, String body, {String ok = 'Yes'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(90, 42)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

// ---- form fields ----

class MoneyField extends StatelessWidget {
  const MoneyField({super.key, required this.controller, this.label = 'Amount', this.required = true});
  final TextEditingController controller;
  final String label;
  final bool required;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        decoration: InputDecoration(labelText: label, prefixText: '₹ '),
        validator: (v) => required && (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Enter $label' : null,
      );
}

class TextBox extends StatelessWidget {
  const TextBox({super.key, required this.controller, required this.label, this.keyboard, this.required = false, this.lines = 1, this.caps = false});
  final TextEditingController controller;
  final String label;
  final TextInputType? keyboard;
  final bool required;
  final int lines;
  final bool caps;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: lines,
        textCapitalization: caps ? TextCapitalization.characters : TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label),
        validator: required ? (v) => (v ?? '').trim().isEmpty ? 'Enter $label' : null : null,
      );
}

class DateBox extends StatelessWidget {
  const DateBox({super.key, required this.value, required this.onChanged, this.label = 'Date'});
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: value,
            firstDate: DateTime(2020),
            lastDate: DateTime.now().add(const Duration(days: 365)),
          );
          if (d != null) onChanged(d);
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18)),
          child: Text(dateText(apiDate(value))),
        ),
      );
}

class Pick<T> extends StatelessWidget {
  const Pick({super.key, required this.label, required this.value, required this.items, required this.onChanged, this.allowNone = false});
  final String label;
  final T? value;
  final List<(T, String)> items;
  final ValueChanged<T?> onChanged;
  final bool allowNone;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
        initialValue: items.any((e) => e.$1 == value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          if (allowNone) DropdownMenuItem<T>(value: null, child: Text('— none —', style: TextStyle(color: AppColors.muted))),
          for (final e in items) DropdownMenuItem<T>(value: e.$1, child: Text(e.$2, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: onChanged,
        validator: allowNone ? null : (v) => v == null ? 'Choose $label' : null,
      );
}

/// Filled primary button that shows a spinner while its async work runs.
class BusyButton extends StatefulWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.icon});
  final String label;
  final Future<void> Function() onPressed;
  final IconData? icon;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: _busy
            ? null
            : () async {
                setState(() => _busy = true);
                try {
                  await widget.onPressed();
                } finally {
                  if (mounted) setState(() => _busy = false);
                }
              },
        child: _busy
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (widget.icon != null) ...[Icon(widget.icon, size: 18), const SizedBox(width: 8)],
                Text(widget.label),
              ]),
      );
}

/// Loads the lists the forms need (accounts, sources, applicants) once.
class Lookups {
  static List<Map<String, dynamic>>? _accounts;
  static List<Map<String, dynamic>>? _sources;
  static List<Map<String, dynamic>>? _applicants;

  static void clear() {
    _accounts = null;
    _sources = null;
    _applicants = null;
  }

  static Future<List<Map<String, dynamic>>> accounts({bool fresh = false}) async {
    if (fresh || _accounts == null) {
      final r = await Api.instance.get('accounts');
      _accounts = List<Map<String, dynamic>>.from(r['accounts'] as List).where((a) => a['is_active'] == true).toList();
    }
    return _accounts!;
  }

  static Future<List<Map<String, dynamic>>> sources({bool fresh = false}) async {
    if (fresh || _sources == null) {
      final r = await Api.instance.get('sources');
      _sources = List<Map<String, dynamic>>.from(r['sources'] as List);
    }
    return _sources!;
  }

  static Future<List<Map<String, dynamic>>> applicants({bool fresh = false}) async {
    if (fresh || _applicants == null) {
      final r = await Api.instance.get('applicants');
      _applicants = List<Map<String, dynamic>>.from(r['applicants'] as List);
    }
    return _applicants!;
  }
}

/// Bumped after every successful write; screens rebuild their Loader when it changes.
final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);

/// Wrap a screen body so it reloads after any write elsewhere in the app.
class Live extends StatelessWidget {
  const Live({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: dataVersion,
        builder: (_, v, _) => KeyedSubtree(key: ValueKey(v), child: child),
      );
}
