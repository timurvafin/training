// getProgress response → completed days and read-only sessions (SPEC §10, R-START-9, R-DATA-2).

import 'format.dart';
import 'plan.dart';
import 'session.dart';

/// Parses `{ [day]: fact }` into one read-only Session per completed day.
/// Strength fact: `{session_id, date, feel, sets: [{exercise, exercise_id, set_index, is_warmup, reps, weight, rpe, note}]}`.
/// Cardio fact: `{cardio: true, session_id, date, feel, type, duration, hr, rpe, note}` (DATA-CONTRACT getProgress).
Map<String, Session> parseProgress(Map<String, dynamic> json, {required String plan, required String week}) => {
      for (final MapEntry(:key, :value) in json.entries)
        if (value is Map<String, dynamic>) key: _readonly(value, plan: plan, week: week, day: key),
    };

Session _readonly(Map<String, dynamic> j, {required String plan, required String week, required String day}) {
  final date = jsonStr(j['date']);
  final feel = jsonInt(j['feel']);
  final base = (sessionId: jsonStr(j['session_id']), date: date.length >= 10 ? date.substring(0, 10) : date);
  if (jsonBool(j['cardio']) || isCardioName(day)) {
    return Session(
      sessionId: base.sessionId,
      plan: plan,
      week: week,
      day: day,
      editDate: base.date,
      feel: feel,
      // R-RO-3: the recorded type is kept even if it is not one of the three options.
      cardio: CardioEntry(
        type: jsonStr(j['type']),
        duration: jsonStr(j['duration']),
        hr: jsonStr(j['hr']),
        rpe: jsonStr(j['rpe']),
      ),
    );
  }
  // R-RO-1: exercises in order of recording, only written sets.
  final byKey = <String, ExerciseEntry>{};
  for (final raw in (j['sets'] as List? ?? const [])) {
    final s = raw as Map<String, dynamic>;
    final name = jsonStr(s['exercise']);
    final id = jsonStr(s['exercise_id']);
    final key = id.isEmpty ? 'name:$name' : 'id:$id';
    final set = SetEntry(
      isWarmup: jsonBool(s['is_warmup']),
      reps: jsonStr(s['reps']),
      weight: jsonStr(s['weight']),
      rpe: jsonStr(s['rpe']),
      done: true,
    );
    final ex = byKey[key] ?? ExerciseEntry(exerciseId: id, name: name);
    byKey[key] = ex.withSets([...ex.sets, set]);
  }
  return Session(
    sessionId: base.sessionId,
    plan: plan,
    week: week,
    day: day,
    editDate: base.date,
    feel: feel,
    exercises: byKey.values.toList(),
  );
}

/// R-DATA-2 / ADR-0002: fact ↔ plan by exercise_id; by name when the fact has no id.
Exercise? matchPlanExercise(Day day, ExerciseEntry fact) {
  final id = fact.exerciseId.trim();
  final name = fact.name.trim();
  return day.exercises
      .where((e) => id.isNotEmpty ? e.exerciseId.trim() == id : e.name.trim() == name)
      .firstOrNull;
}

/// R-START-9: the draft is already in the fact (lost response) — same session_id.
bool draftAlreadySent(Map<String, Session> progress, Session draft) =>
    draft.sessionId.isNotEmpty && progress[draft.day]?.sessionId == draft.sessionId;

/// R-RO-2: «Завершена 26.09 · самочувствие 7»; without feel — date only.
String readonlyBanner(Session s) {
  final head = 'Завершена ${ddmm(s.date ?? '')}';
  return s.feel == null ? head : '$head · самочувствие ${s.feel}';
}
