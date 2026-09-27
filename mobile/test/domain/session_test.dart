import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/domain/session.dart';

import 'fixtures.dart';

final t1 = DateTime(2026, 9, 26, 10);
final t2 = DateTime(2026, 9, 27, 10);

Session fresh([String week = 'Неделя 1', String day = 'День 1']) =>
    Session.fromPlan(plan(), week, plan().day(day)!);

void main() {
  test('fresh form: reps empty, weight planned, only sets planned this week (R-SET-4, R-SET-5)', () {
    final s = fresh();
    final row = s.exercises.first;
    expect(row.sets.length, 3);
    expect(row.sets[1].reps, '');
    expect(row.sets[1].planReps, '8–12');
    expect(row.sets[1].weight, '30');
    expect(fresh('Неделя 2').exercises.length, 1); // Планка not planned in week 2
    expect(fresh('Неделя 2').exercises.first.sets.length, 2);
  });

  test('R-SET-13: no sets on the selected week → nothing planned', () {
    expect(fresh('Неделя 9').nothingPlanned, isTrue);
    expect(fresh().nothingPlanned, isFalse);
  });

  test('R-CRD-1: cardio form defaults to the first type, duration from the plan', () {
    final c = fresh('Неделя 1', 'Кардио 1').cardio!;
    expect(c.type, cardioTypes.first);
    expect(c.duration, '40');
  });

  test('R-CRD-4: cardio day without duration this week is an empty day', () {
    expect(fresh('Неделя 2', 'Кардио 1').nothingPlanned, isTrue);
  });

  test('R-DRAFT-5: session_id is created on the first edit and then kept', () {
    final s = fresh();
    expect(s.sessionId, '');
    final a = s.editSet(0, 1, t1, reps: '9');
    expect(a.sessionId, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(a.toggleDone(0, 1, t2).sessionId, a.sessionId);
  });

  test('R-SET-8: ✓ toggles done on and off (warm-up too)', () {
    final s = fresh().toggleDone(0, 0, t1);
    expect(s.exercises[0].sets[0].done, isTrue);
    expect(s.toggleDone(0, 0, t1).exercises[0].sets[0].done, isFalse);
  });

  test('R-FIN-6: date = day of the first ✓', () {
    final s = fresh().editSet(0, 1, t1, weight: '31').toggleDone(0, 1, t2).toggleDone(0, 2, DateTime(2026, 9, 28));
    expect(s.date, '2026-09-27');
  });

  test('R-FIN-6: without ✓ the date is the day of the first edit', () {
    expect(fresh().editSet(0, 1, t1, reps: '9').editSet(0, 2, t2, reps: '8').date, '2026-09-26');
    expect(fresh('Неделя 1', 'Кардио 1').editCardio(t1, hr: '120').date, '2026-09-26');
  });

  test('R-SET-3: tap on number toggles warm-up ↔ working, rest kept', () {
    final s = fresh().toggleWarmup(0, 1, t1);
    expect(s.exercises[0].sets[1].isWarmup, isTrue);
    expect(s.exercises[0].sets[1].rest, 120);
  });

  test('R-SET-1: numbers only for working sets; first pending set per card', () {
    final ex = fresh().toggleDone(0, 0, t1).exercises[0];
    expect(ex.numberOf(0), isNull);
    expect(ex.numberOf(1), 1);
    expect(ex.numberOf(2), 2);
    expect(ex.firstPending, 1);
  });

  test('R-SET-2: counter = done/total working sets, warm-ups excluded', () {
    final ex = fresh().toggleDone(0, 0, t1).toggleDone(0, 1, t1).exercises[0];
    expect(ex.workingCount, (done: 1, total: 2));
  });

  test('R-SET-4 / R-SET-5: edits are normalized', () {
    final st = fresh().editSet(0, 1, t1, reps: '1x0', weight: '32,5').exercises[0].sets[1];
    expect(st.reps, '10');
    expect(st.weight, '32.5');
  });

  test('R-SET-9: «+» copies the last working set: plan reps, weight, rest; ✓/RPE/reps empty', () {
    final s = fresh().editSet(0, 2, t1, reps: '9', weight: '35', rpe: '8').toggleDone(0, 2, t1).addSet(0, t1);
    final added = s.exercises[0].sets.last;
    expect(s.exercises[0].sets.length, 4);
    expect(added.isWarmup, isFalse);
    expect(added.planReps, '8–12');
    expect(added.weight, '35');
    expect(added.rest, isNull);
    expect((added.done, added.rpe, added.reps), (false, '', ''));
  });

  test('R-SET-9: no working sets — copy of the last set, added as working', () {
    final s = fresh().toggleWarmup(0, 1, t1).toggleWarmup(0, 2, t1).addSet(0, t1);
    final added = s.exercises[0].sets.last;
    expect(added.isWarmup, isFalse);
    expect(added.rest, isNull); // last set (index 2) has no rest
    expect(added.weight, '30');
  });

  test('R-SET-10: «−» removes the last set, disabled at one, confirm when filled', () {
    var s = fresh();
    expect(s.exercises[0].removeNeedsConfirm, isFalse);
    s = s.editSet(0, 2, t1, rpe: '8');
    expect(s.exercises[0].removeNeedsConfirm, isTrue);
    s = s.removeSet(0, t1);
    expect(s.exercises[0].sets.length, 2);
    expect(s.exercises[1].canRemoveSet, isFalse);
    expect(s.removeSet(1, t1).exercises[1].sets.length, 1);
    expect(fresh().editSet(0, 2, t1, weight: '99').exercises[0].removeNeedsConfirm, isFalse);
  });

  test('R-SEL-2: non-empty = any difference from the plan form', () {
    final f = fresh();
    expect(f.differsFrom(f), isFalse);
    expect(f.toggleDone(0, 0, t1).differsFrom(f), isTrue);
    expect(f.editSet(0, 1, t1, reps: '9').differsFrom(f), isTrue);
    expect(f.editSet(0, 1, t1, weight: '31').differsFrom(f), isTrue);
    expect(f.editSet(0, 1, t1, rpe: '7').differsFrom(f), isTrue);
    expect(f.toggleWarmup(0, 1, t1).differsFrom(f), isTrue);
    expect(f.addSet(0, t1).differsFrom(f), isTrue);
    // ✓ on then off is back to the plan form
    expect(f.toggleDone(0, 0, t1).toggleDone(0, 0, t1).differsFrom(f), isFalse);
    final c = fresh('Неделя 1', 'Кардио 1');
    expect(c.editCardio(t1, type: 'Эллипс').differsFrom(c), isTrue);
  });

  test('R-FIN-2: chosen score is stored in the draft', () {
    expect(fresh().withFeel(7).feel, 7);
  });

  test('R-DRAFT-1: draft round-trips through JSON (incl. sending flag and dates)', () {
    final s = fresh()
        .editSet(0, 1, t1, reps: '9', weight: '31', rpe: '8')
        .toggleDone(0, 1, t2)
        .withFeel(6)
        .withSending(true);
    final back = Session.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
    expect(back.toJson(), s.toJson());
    final c = fresh('Неделя 1', 'Кардио 1').editCardio(t1, hr: '1a30');
    expect(Session.fromJson(jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>).cardio!.hr, '130');
  });
}
