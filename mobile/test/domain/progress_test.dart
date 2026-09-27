import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/domain/progress.dart';
import 'package:training_tracker/domain/session.dart';

import 'fixtures.dart';

final json = <String, dynamic>{
  'День 1': {
    'session_id': 'abc',
    'date': '2026-09-26',
    'feel': 7,
    'sets': [
      {'exercise': 'Планка', 'exercise_id': '', 'set_index': 1, 'is_warmup': false, 'reps': '30', 'weight': 'тонк', 'rpe': ''},
      {'exercise': 'Рычажная тяга', 'exercise_id': 'lever-row', 'set_index': 1, 'is_warmup': 'yes', 'reps': '10', 'weight': '11', 'rpe': ''},
      {'exercise': 'Рычажная тяга', 'exercise_id': 'lever-row', 'set_index': 2, 'is_warmup': false, 'reps': '8–12', 'weight': '30', 'rpe': '8'},
    ],
  },
  'Кардио 1': {'session_id': 'c1', 'date': '2026-09-25T00:00:00.000Z', 'type': 'Гребля', 'duration': '35', 'hr': '130', 'rpe': '6', 'feel': ''},
};

Map<String, Session> progress() => parseProgress(json, plan: 'fullbody', week: 'Неделя 1');

void main() {
  test('completed days = keys of the fact (glossary)', () {
    expect(progress().keys, containsAll(['День 1', 'Кардио 1']));
    expect(progress().containsKey('День 2'), isFalse);
  });

  test('R-RO-1: exercises in order of recording, only written sets', () {
    final s = progress()['День 1']!;
    expect(s.exercises.map((e) => e.name), ['Планка', 'Рычажная тяга']);
    expect(s.exercises[1].sets.length, 2);
    expect(s.exercises[1].sets[0].isWarmup, isTrue);
    expect(s.exercises[1].sets[1].rpe, '8');
    expect(s.exercises[1].sets.every((x) => x.done), isTrue);
  });

  test('R-RO-2: banner with date and feel; without feel — date only', () {
    expect(readonlyBanner(progress()['День 1']!), 'Завершена 26.09 · самочувствие 7');
    expect(readonlyBanner(progress()['Кардио 1']!), 'Завершена 25.09');
  });

  test('R-RO-3: cardio read-only keeps the recorded type', () {
    final c = progress()['Кардио 1']!.cardio!;
    expect(c.type, 'Гребля');
    expect((c.duration, c.hr, c.rpe), ('35', '130', '6'));
  });

  test('R-DATA-2: match by exercise_id, by name when the fact has no id', () {
    final day = plan().day('День 1')!;
    final s = progress()['День 1']!;
    expect(matchPlanExercise(day, s.exercises[0])!.name, 'Планка');
    expect(matchPlanExercise(day, s.exercises[1])!.exerciseId, 'lever-row');
    expect(matchPlanExercise(day, const ExerciseEntry(exerciseId: 'renamed', name: 'Планка')), isNull);
    expect(matchPlanExercise(day, const ExerciseEntry(exerciseId: '', name: ' Планка ')), isNotNull);
  });

  test('R-START-9: draft with the same session_id is already in the fact', () {
    const same = Session(sessionId: 'abc', plan: 'fullbody', week: 'Неделя 1', day: 'День 1');
    const other = Session(sessionId: 'zzz', plan: 'fullbody', week: 'Неделя 1', day: 'День 1');
    expect(draftAlreadySent(progress(), same), isTrue);
    expect(draftAlreadySent(progress(), other), isFalse);
  });
}
