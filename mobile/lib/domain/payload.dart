// saveSession / saveCardio payloads (SPEC R-SET-11/12, R-FIN-*, DATA-CONTRACT)
// and client-side pre-validation with the server's reject codes (SPEC R-FIN-10).

import 'session.dart';

/// R-SET-11: a set is written when it has ✓ or entered reps; weight/RPE alone are not enough.
bool isRecorded(SetEntry s) => s.done || s.reps.isNotEmpty;

/// R-FIN-1: there is something to send (strength — a recorded set; cardio — a duration).
bool hasSomethingToSend(Session s) => s.cardio != null
    ? s.cardio!.duration.isNotEmpty
    : s.exercises.any((e) => e.sets.any(isRecorded));

/// saveSession payload. `feel` goes top-level and the server copies it to every row (R-FIN-2).
Map<String, Object?> sessionPayload(Session s) {
  final sets = <Map<String, Object?>>[];
  for (final e in s.exercises) {
    var index = 0;
    for (final st in e.sets.where(isRecorded)) {
      sets.add({
        'name': e.name,
        // Plans without an "ID" column report the name as exercise_id; send '' then.
        'exercise_id': e.exerciseId == e.name ? '' : e.exerciseId,
        'set_index': ++index, // R-SET-11: contiguous among written sets, per exercise
        'is_warmup': st.isWarmup,
        'reps': st.reps.isNotEmpty ? st.reps : st.planReps, // R-SET-12
        'weight': st.weight,
        'rpe': st.rpe,
        'note': '',
      });
    }
  }
  return {
    'session_id': s.sessionId,
    'plan': s.plan,
    'week': s.week,
    'date': s.date ?? '',
    'day': s.day,
    'status': 'completed', // R-FIN-5
    'feel': s.feel?.toString() ?? '',
    'sets': sets,
  };
}

/// saveCardio payload; note is always empty (R-CRD-3), feel from the finish sheet (R-CRD-2).
Map<String, Object?> cardioPayload(Session s) {
  final c = s.cardio ?? const CardioEntry();
  return {
    'session_id': s.sessionId,
    'plan': s.plan,
    'week': s.week,
    'date': s.date ?? '',
    'day': s.day,
    'type': c.type,
    'duration': c.duration,
    'hr': c.hr,
    'rpe': c.rpe,
    'note': '',
    'feel': s.feel?.toString() ?? '',
  };
}

/// R-FIN-10 limits: identifiers/labels/names ≤100 (as exercise_id in DATA-CONTRACT),
/// set values ≤50, note ≤500.
const maxTextLength = 100;
const maxValueLength = 50;
const maxNoteLength = 500;

String _s(Object? v) => v?.toString() ?? '';

bool _tooLong(Map<String, Object?> m, List<String> keys, int max) => keys.any((k) => _s(m[k]).length > max);

/// '' (if optional) or an integer in [min, max).
bool _intIn(Object? v, int min, int maxExcl, {bool optional = true}) {
  final t = _s(v).trim();
  if (t.isEmpty) return optional;
  if (!RegExp(r'^\d+$').hasMatch(t)) return false;
  final n = int.parse(t);
  return n >= min && n < maxExcl;
}

const _labels = ['session_id', 'plan', 'week', 'date', 'day'];

/// First failing reject code for a saveSession payload, null when it looks valid.
String? validateSessionPayload(Map<String, Object?> p) {
  if (_s(p['session_id']).trim().isEmpty) return 'no_session_id';
  if (_tooLong(p, _labels, maxTextLength)) return 'too_long';
  if (!const {'completed', ''}.contains(_s(p['status']))) return 'bad_status'; // R-FIN-5
  if (!_intIn(p['feel'], 1, 11, optional: false)) return 'bad_feel'; // R-FIN-2: required
  final sets = p['sets'];
  if (sets is! List || sets.isEmpty) return 'no_sets';
  for (final raw in sets) {
    if (raw is! Map<String, Object?>) return 'bad_set';
    if (_tooLong(raw, const ['name', 'exercise_id'], maxTextLength) ||
        _tooLong(raw, const ['reps', 'weight'], maxValueLength) ||
        _tooLong(raw, const ['note'], maxNoteLength)) {
      return 'too_long';
    }
    if (!_intIn(raw['rpe'], 1, 11)) return 'bad_rpe';
  }
  return null;
}

/// First failing reject code for a saveCardio payload, null when it looks valid.
String? validateCardioPayload(Map<String, Object?> p) {
  if (_s(p['session_id']).trim().isEmpty) return 'no_session_id';
  if (_tooLong(p, [..._labels, 'type'], maxTextLength) || _tooLong(p, const ['note'], maxNoteLength)) {
    return 'too_long';
  }
  if (_s(p['duration']).trim().isEmpty) return 'no_duration';
  if (!_intIn(p['duration'], 1, 1000)) return 'bad_duration';
  if (!_intIn(p['hr'], 1, 300)) return 'bad_hr';
  if (!_intIn(p['rpe'], 1, 11)) return 'bad_rpe';
  if (!_intIn(p['feel'], 1, 11)) return 'bad_feel'; // optional in saveCardio
  return null;
}
