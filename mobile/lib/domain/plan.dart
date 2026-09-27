// Plan model parsed from the getPlan JSON (DATA-CONTRACT "getPlan()").
// The server parses sheet cells, so reps/weight arrive already split.

/// Glossary: a cardio day's name starts with «Кардио», case-insensitive.
bool isCardioName(String name) => name.trim().toLowerCase().startsWith('кардио');

/// Lenient JSON readers: Apps Script may send numbers or strings.
String jsonStr(Object? v) => v == null ? '' : v.toString().trim();

int? jsonInt(Object? v) {
  if (v is num) return v.toInt();
  final m = RegExp(r'\d+').firstMatch(jsonStr(v));
  return m == null ? null : int.parse(m.group(0)!);
}

bool jsonBool(Object? v) =>
    v == true || v == 1 || const {'yes', 'да', 'true', '1'}.contains(jsonStr(v).toLowerCase());

/// Planned `повт×вес` of one set for one week.
class PlanCell {
  const PlanCell(this.reps, this.weight);
  final String reps;
  final String weight;
}

class PlanSet {
  const PlanSet({required this.isWarmup, this.rest, this.byWeek = const {}});
  final bool isWarmup;

  /// Seconds from the "Отдых" column; null when absent (R-TMR-1 falls back to 90).
  final int? rest;
  final Map<String, PlanCell> byWeek;

  /// Cell for [week], null when the set is not planned that week (`—`/empty).
  PlanCell? at(String week) {
    final c = byWeek[week];
    if (c == null || c.reps == '—' || (c.reps.isEmpty && c.weight.isEmpty)) return null;
    return c;
  }

  factory PlanSet.fromJson(Map<String, dynamic> j) {
    final weeks = (j['byWeek'] as Map?) ?? const {};
    return PlanSet(
      isWarmup: jsonBool(j['is_warmup']),
      rest: j['rest'] == null || jsonStr(j['rest']).isEmpty ? null : jsonInt(j['rest']),
      byWeek: {
        for (final MapEntry(:key, :value) in weeks.entries)
          '$key': PlanCell(jsonStr((value as Map)['reps']), jsonStr(value['weight'])),
      },
    );
  }
}

class Exercise {
  const Exercise({required this.exerciseId, required this.name, this.note = '', this.sets = const []});

  /// Slug from the "ID" column, or the name when the plan has none (ADR-0002).
  final String exerciseId;
  final String name;

  /// Coach note from the cell comment on column B (R-SET-1); optional field `note`.
  final String note;
  final List<PlanSet> sets;

  factory Exercise.fromJson(Map<String, dynamic> j) {
    final name = jsonStr(j['name']);
    final id = jsonStr(j['exercise_id']);
    return Exercise(
      exerciseId: id.isEmpty ? name : id,
      name: name,
      note: jsonStr(j['note']),
      sets: [for (final s in (j['sets'] as List? ?? const [])) PlanSet.fromJson(s as Map<String, dynamic>)],
    );
  }
}

class Day {
  const Day({required this.dayId, required this.dayName, this.exercises = const []});
  final String dayId;

  /// Key used in saveSession/saveCardio `day` and getProgress (`День 1`).
  final String dayName;
  final List<Exercise> exercises;

  bool get isCardioDay => isCardioName(dayId) || isCardioName(dayName);

  factory Day.fromJson(Map<String, dynamic> j) => Day(
        dayId: jsonStr(j['day_id']),
        dayName: jsonStr(j['day_name']).isEmpty ? jsonStr(j['day_id']) : jsonStr(j['day_name']),
        exercises: [for (final e in (j['exercises'] as List? ?? const [])) Exercise.fromJson(e as Map<String, dynamic>)],
      );
}

class Plan {
  const Plan({required this.name, required this.weeks, required this.days});

  /// Label written to `plan` (tab name without the `План: ` prefix).
  final String name;
  final List<String> weeks;
  final List<Day> days;

  /// R-START-10: no weeks means "no plan".
  bool get isEmpty => weeks.isEmpty || days.isEmpty;

  Day? day(String dayName) => days.where((d) => d.dayName == dayName).firstOrNull;

  factory Plan.fromJson(Map<String, dynamic> j, {required String name}) => Plan(
        name: name,
        weeks: [for (final w in (j['weeks'] as List? ?? const [])) jsonStr(w)],
        days: [for (final d in (j['days'] as List? ?? const [])) Day.fromJson(d as Map<String, dynamic>)],
      );
}
