// Session / local draft model and its edit operations (SPEC §6, §8, §9, §12).
// Immutable: every operation returns a new Session.

import 'dart:convert';
import 'dart:math';

import 'format.dart';
import 'plan.dart';

/// R-CRD-1: cardio kinds, the first one is the default.
const cardioTypes = ['Ходьба с уклоном', 'Эллипс', 'Велотренажёр'];

/// Random UUID v4 for `session_id` (DATA-CONTRACT).
String newSessionId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

class SetEntry {
  const SetEntry({
    required this.isWarmup,
    this.rest,
    this.planReps = '',
    this.reps = '',
    this.weight = '',
    this.rpe = '',
    this.done = false,
  });

  final bool isWarmup;
  final int? rest;

  /// Planned reps as in the cell (`10`, `8–12`): placeholder (R-SET-4) and fallback (R-SET-12).
  final String planReps;

  /// Entered reps, digits only; empty until typed.
  final String reps;
  final String weight;

  /// '' or `6`…`10` (R-SET-7), stored as the wire string.
  final String rpe;
  final bool done;

  SetEntry copyWith({bool? isWarmup, String? reps, String? weight, String? rpe, bool? done}) => SetEntry(
        isWarmup: isWarmup ?? this.isWarmup,
        rest: rest,
        planReps: planReps,
        reps: reps ?? this.reps,
        weight: weight ?? this.weight,
        rpe: rpe ?? this.rpe,
        done: done ?? this.done,
      );

  /// R-SET-10: a set counts as filled when it has ✓, reps or RPE.
  bool get isFilled => done || reps.isNotEmpty || rpe.isNotEmpty;

  Map<String, Object?> toJson() => {
        'is_warmup': isWarmup,
        'rest': rest,
        'plan_reps': planReps,
        'reps': reps,
        'weight': weight,
        'rpe': rpe,
        'done': done,
      };

  factory SetEntry.fromJson(Map<String, dynamic> j) => SetEntry(
        isWarmup: j['is_warmup'] == true,
        rest: j['rest'] as int?,
        planReps: j['plan_reps'] as String? ?? '',
        reps: j['reps'] as String? ?? '',
        weight: j['weight'] as String? ?? '',
        rpe: j['rpe'] as String? ?? '',
        done: j['done'] == true,
      );
}

class ExerciseEntry {
  const ExerciseEntry({required this.exerciseId, required this.name, this.sets = const []});

  /// Plan exercise_id (slug or name); '' for fact rows written without an id.
  final String exerciseId;
  final String name;
  final List<SetEntry> sets;

  ExerciseEntry withSets(List<SetEntry> sets) => ExerciseEntry(exerciseId: exerciseId, name: name, sets: sets);

  /// R-SET-2: done / total working sets; warm-ups are not counted.
  ({int done, int total}) get workingCount {
    final working = sets.where((s) => !s.isWarmup);
    return (done: working.where((s) => s.done).length, total: working.length);
  }

  /// R-SET-1: index of the first set without ✓ (highlighted), null if all done.
  int? get firstPending {
    final i = sets.indexWhere((s) => !s.done);
    return i < 0 ? null : i;
  }

  /// R-SET-1: set numbers are shown for working sets only; null for a warm-up.
  int? numberOf(int setIndex) =>
      sets[setIndex].isWarmup ? null : sets.take(setIndex + 1).where((s) => !s.isWarmup).length;

  /// R-SET-10: "−" is disabled with one set left.
  bool get canRemoveSet => sets.length > 1;

  /// R-SET-10: removing the last set asks for confirmation when it is filled.
  bool get removeNeedsConfirm => sets.isNotEmpty && sets.last.isFilled;

  Map<String, Object?> toJson() =>
      {'exercise_id': exerciseId, 'name': name, 'sets': [for (final s in sets) s.toJson()]};

  factory ExerciseEntry.fromJson(Map<String, dynamic> j) => ExerciseEntry(
        exerciseId: j['exercise_id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        sets: [for (final s in j['sets'] as List? ?? const []) SetEntry.fromJson(s as Map<String, dynamic>)],
      );
}

class CardioEntry {
  const CardioEntry({this.type = 'Ходьба с уклоном', this.duration = '', this.hr = '', this.rpe = ''});
  final String type;

  /// Minutes, digits only.
  final String duration;
  final String hr;
  final String rpe;

  CardioEntry copyWith({String? type, String? duration, String? hr, String? rpe}) => CardioEntry(
        type: type ?? this.type,
        duration: duration ?? this.duration,
        hr: hr ?? this.hr,
        rpe: rpe ?? this.rpe,
      );

  Map<String, Object?> toJson() => {'type': type, 'duration': duration, 'hr': hr, 'rpe': rpe};

  factory CardioEntry.fromJson(Map<String, dynamic> j) => CardioEntry(
        type: j['type'] as String? ?? cardioTypes.first,
        duration: j['duration'] as String? ?? '',
        hr: j['hr'] as String? ?? '',
        rpe: j['rpe'] as String? ?? '',
      );
}

class Session {
  const Session({
    this.sessionId = '',
    required this.plan,
    required this.week,
    required this.day,
    this.editDate,
    this.doneDate,
    this.feel,
    this.sending = false,
    this.exercises = const [],
    this.cardio,
  });

  /// '' until the first edit (R-DRAFT-5).
  final String sessionId;
  final String plan;
  final String week;
  final String day;

  /// R-FIN-6: day of the first edit and of the first ✓ (`YYYY-MM-DD`).
  final String? editDate;
  final String? doneDate;

  /// Chosen overall score 1–10, kept across finish-sheet reopenings (R-FIN-2).
  final int? feel;

  /// "In flight" flag; survives restarts and means "retry" (R-FIN-8, R-DRAFT-1).
  final bool sending;
  final List<ExerciseEntry> exercises;

  /// Non-null for a cardio day that has a planned duration.
  final CardioEntry? cardio;

  /// R-FIN-6: training date = first ✓, otherwise first edit.
  String? get date => doneDate ?? editDate;

  /// R-SET-13, R-CRD-4: nothing planned for this week.
  bool get nothingPlanned => exercises.isEmpty && cardio == null;

  /// Fresh form for a day/week from the plan: reps empty, weight = planned (R-SET-4, R-SET-5, R-CRD-1).
  factory Session.fromPlan(Plan plan, String week, Day day) {
    if (day.isCardioDay) {
      final cell = day.exercises.expand((e) => e.sets).map((s) => s.at(week)).nonNulls.firstOrNull;
      final duration = cell == null ? '' : durationFromPlan(cell.reps.isNotEmpty ? cell.reps : cell.weight);
      return Session(
        plan: plan.name,
        week: week,
        day: day.dayName,
        cardio: duration.isEmpty ? null : CardioEntry(type: cardioTypes.first, duration: duration),
      );
    }
    return Session(plan: plan.name, week: week, day: day.dayName, exercises: [
      for (final e in day.exercises)
        if (e.sets.any((s) => s.at(week) != null))
          ExerciseEntry(exerciseId: e.exerciseId, name: e.name, sets: [
            for (final s in e.sets)
              if (s.at(week) case final c?)
                SetEntry(isWarmup: s.isWarmup, rest: s.rest, planReps: c.reps, weight: c.weight),
          ]),
    ]);
  }

  Session _copy({
    String? sessionId,
    String? editDate,
    String? doneDate,
    int? feel,
    bool? sending,
    List<ExerciseEntry>? exercises,
    CardioEntry? cardio,
  }) =>
      Session(
        sessionId: sessionId ?? this.sessionId,
        plan: plan,
        week: week,
        day: day,
        editDate: editDate ?? this.editDate,
        doneDate: doneDate ?? this.doneDate,
        feel: feel ?? this.feel,
        sending: sending ?? this.sending,
        exercises: exercises ?? this.exercises,
        cardio: cardio ?? this.cardio,
      );

  /// Every user edit: creates session_id on the first one (R-DRAFT-5), stamps dates (R-FIN-6).
  Session _edited(DateTime now, {List<ExerciseEntry>? exercises, CardioEntry? cardio, bool checked = false}) =>
      _copy(
        sessionId: sessionId.isEmpty ? newSessionId() : null,
        editDate: editDate ?? ymd(now),
        doneDate: checked ? (doneDate ?? ymd(now)) : null,
        exercises: exercises,
        cardio: cardio,
      );

  List<ExerciseEntry> _withExercise(int ei, List<SetEntry> sets) =>
      [for (var i = 0; i < exercises.length; i++) i == ei ? exercises[i].withSets(sets) : exercises[i]];

  Session _setAt(int ei, int si, SetEntry s, DateTime now, {bool checked = false}) {
    final sets = [...exercises[ei].sets]..[si] = s;
    return _edited(now, exercises: _withExercise(ei, sets), checked: checked);
  }

  /// R-SET-8: toggles ✓; turning it on stamps the training date (R-FIN-6). Timer is the UI's job.
  Session toggleDone(int ei, int si, DateTime now) {
    final s = exercises[ei].sets[si];
    return _setAt(ei, si, s.copyWith(done: !s.done), now, checked: !s.done);
  }

  /// R-SET-3: warm-up ↔ working; rest is kept.
  Session toggleWarmup(int ei, int si, DateTime now) {
    final s = exercises[ei].sets[si];
    return _setAt(ei, si, s.copyWith(isWarmup: !s.isWarmup), now);
  }

  /// Field edits; inputs are normalized per R-SET-4 (digits) and R-SET-5 (comma).
  Session editSet(int ei, int si, DateTime now, {String? reps, String? weight, String? rpe}) =>
      _setAt(
        ei,
        si,
        exercises[ei].sets[si].copyWith(
          reps: reps == null ? null : digitsOnly(reps),
          weight: weight == null ? null : normalizeWeight(weight),
          rpe: rpe,
        ),
        now,
      );

  /// R-SET-9: copy of the last working set (planned reps, weight, rest; ✓/RPE/reps empty).
  /// No working sets — copy of the last set, added as working.
  Session addSet(int ei, DateTime now) {
    final sets = exercises[ei].sets;
    final src = sets.lastWhere((s) => !s.isWarmup, orElse: () => sets.last);
    final copy = SetEntry(isWarmup: false, rest: src.rest, planReps: src.planReps, weight: src.weight);
    return _edited(now, exercises: _withExercise(ei, [...sets, copy]));
  }

  /// R-SET-10: removes the last set; no-op with one set left. Confirmation is the UI's job.
  Session removeSet(int ei, DateTime now) {
    final ex = exercises[ei];
    if (!ex.canRemoveSet) return this;
    return _edited(now, exercises: _withExercise(ei, ex.sets.sublist(0, ex.sets.length - 1)));
  }

  /// R-CRD-1: cardio field edits; duration and HR are digits only.
  Session editCardio(DateTime now, {String? type, String? duration, String? hr, String? rpe}) => _edited(
        now,
        cardio: (cardio ?? const CardioEntry()).copyWith(
          type: type,
          duration: duration == null ? null : digitsOnly(duration),
          hr: hr == null ? null : digitsOnly(hr),
          rpe: rpe,
        ),
      );

  /// R-FIN-2: remember the chosen score in the draft.
  Session withFeel(int feel) => _copy(feel: feel);

  Session withSending(bool sending) => _copy(sending: sending);

  /// R-SEL-2: the draft is non-empty when its fields differ from the plan form
  /// (✓, reps, weight, RPE, set type, set count, cardio fields).
  bool differsFrom(Session planForm) => jsonEncode(_content()) != jsonEncode(planForm._content());

  Map<String, Object?> _content() =>
      {'exercises': [for (final e in exercises) e.toJson()], 'cardio': cardio?.toJson()};

  /// Local draft (R-DRAFT-1). Timer state is added by the timer layer (R-DRAFT-4).
  Map<String, Object?> toJson() => {
        'session_id': sessionId,
        'plan': plan,
        'week': week,
        'day': day,
        'edit_date': editDate,
        'done_date': doneDate,
        'feel': feel,
        'sending': sending,
        ..._content(),
      };

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        sessionId: j['session_id'] as String? ?? '',
        plan: j['plan'] as String? ?? '',
        week: j['week'] as String? ?? '',
        day: j['day'] as String? ?? '',
        editDate: j['edit_date'] as String?,
        doneDate: j['done_date'] as String?,
        feel: j['feel'] as int?,
        sending: j['sending'] == true,
        exercises: [
          for (final e in j['exercises'] as List? ?? const []) ExerciseEntry.fromJson(e as Map<String, dynamic>),
        ],
        cardio: j['cardio'] == null ? null : CardioEntry.fromJson(j['cardio'] as Map<String, dynamic>),
      );
}
