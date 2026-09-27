// Input normalization and display formatting (SPEC §6, §8, §10).

final _numeric = RegExp(r'^\d+(\.\d+)?$');
final _digits = RegExp(r'\d+');

/// R-SET-6: weight is a plain number (`60`, `62.5`) — only then "кг" is shown.
bool isNumericWeight(String weight) => _numeric.hasMatch(weight.trim());

/// R-SET-6: unit label for a weight value, null for text (`90lbs`, `тонк`) or empty.
String? weightUnit(String weight) => isNumericWeight(weight) ? 'кг' : null;

/// R-SET-5: the first comma becomes a dot; everything else is kept as typed.
String normalizeWeight(String input) => input.replaceFirst(',', '.');

/// R-SET-4, R-CRD-1: reps, duration and heart rate accept digits only.
String digitsOnly(String input) => input.replaceAll(RegExp(r'\D'), '');

/// R-CRD-1: planned cardio duration `40 мин` → `40` (first number), empty if none.
String durationFromPlan(String cell) => _digits.firstMatch(cell)?.group(0) ?? '';

/// Local calendar day as `YYYY-MM-DD` (DATA-CONTRACT `date`).
String ymd(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${_two(t.month)}-${_two(t.day)}';

/// `2026-09-26` (or an ISO timestamp) → `26.09` for banners (R-RO-2).
String ddmm(String date) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(date);
  return m == null ? date : '${m.group(3)}.${m.group(2)}';
}

String _two(int n) => n.toString().padLeft(2, '0');
