import 'package:intl/intl.dart';

/// Rupees in Indian grouping: 1452086 -> ₹14,52,086. Paise only when asked for.
String inr(num? value, {bool paise = false}) {
  if (value == null) return '—';
  final negative = value < 0;
  final abs = value.abs();
  final fixed = abs.toStringAsFixed(paise ? 2 : 0);
  final parts = fixed.split('.');
  var digits = parts[0];
  if (digits.length > 3) {
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    digits = '${groups.join(',')},$last3';
  }
  final out = parts.length > 1 ? '$digits.${parts[1]}' : digits;
  return '${negative ? '−' : ''}₹$out';
}

/// "₹1.2L" / "₹3.4Cr" for tight spaces.
String inrShort(num? value) {
  if (value == null) return '—';
  final a = value.abs();
  final sign = value < 0 ? '−' : '';
  if (a >= 10000000) return '$sign₹${(a / 10000000).toStringAsFixed(2)}Cr';
  if (a >= 100000) return '$sign₹${(a / 100000).toStringAsFixed(2)}L';
  if (a >= 1000) return '$sign₹${(a / 1000).toStringAsFixed(1)}K';
  return '$sign₹${a.toStringAsFixed(0)}';
}

double num0(dynamic v) => v == null ? 0 : (v as num).toDouble();

String dateText(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final d = DateTime.tryParse(iso);
  return d == null ? iso : DateFormat('d MMM yyyy').format(d.toLocal());
}

String dateShort(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final d = DateTime.tryParse(iso);
  return d == null ? iso : DateFormat('d MMM').format(d.toLocal());
}

String apiDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

const statusLabels = {
  'applied': 'Waiting for result',
  'allotted': 'Allotted',
  'partial_allotted': 'Part allotted',
  'sold': 'Sold',
  'not_allotted': 'Not allotted · refund due',
  'refunded': 'Refunded',
};
