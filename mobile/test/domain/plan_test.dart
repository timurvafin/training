import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/domain/plan.dart';

import 'fixtures.dart';

void main() {
  test('getPlan JSON parses weeks, days, exercises, sets with split reps/weight', () {
    final p = plan();
    expect(p.weeks, ['Неделя 1', 'Неделя 2']);
    final ex = p.day('День 1')!.exercises.first;
    expect(ex.exerciseId, 'lever-row');
    expect(ex.note, 'RIR 2');
    expect(ex.sets[0].isWarmup, isTrue);
    expect(ex.sets[1].at('Неделя 2')!.weight, '32.5');
    expect(ex.sets[1].at('Неделя 1')!.reps, '8–12');
    expect(ex.sets[2].at('Неделя 2'), isNull);
  });

  test('set.rest is optional (DATA-CONTRACT "Отдых")', () {
    final sets = plan().day('День 1')!.exercises.first.sets;
    expect(sets[1].rest, 120);
    expect(sets[2].rest, isNull);
    expect(PlanSet.fromJson({'rest': '120с'}).rest, 120);
  });

  test('ADR-0002: missing exercise_id falls back to the name', () {
    expect(Exercise.fromJson({'name': 'Жим'}).exerciseId, 'Жим');
  });

  test('glossary: cardio day name starts with «Кардио», case-insensitive', () {
    expect(plan().day('Кардио 1')!.isCardioDay, isTrue);
    expect(plan().day('День 1')!.isCardioDay, isFalse);
    expect(isCardioName('кардио 2'), isTrue);
  });

  test('`—` or empty cell means the set is not planned that week', () {
    final s = PlanSet.fromJson({'byWeek': {'Н1': {'reps': '—', 'weight': ''}, 'Н2': {'reps': '', 'weight': ''}}});
    expect(s.at('Н1'), isNull);
    expect(s.at('Н2'), isNull);
  });

  test('R-START-10: a plan without weeks is empty', () {
    expect(Plan.fromJson({'weeks': [], 'days': []}, name: 'x').isEmpty, isTrue);
    expect(plan().isEmpty, isFalse);
  });
}
