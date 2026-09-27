import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/domain/payload.dart';
import 'package:training_tracker/domain/session.dart';

import 'fixtures.dart';

final t = DateTime(2026, 9, 26);
Session fresh([String day = 'День 1']) => Session.fromPlan(plan(), 'Неделя 1', plan().day(day)!);

List<Map<String, Object?>> setsOf(Session s) => (sessionPayload(s)['sets'] as List).cast();

void main() {
  test('R-SET-11: written when ✓ or reps; weight/RPE alone not written; warm-ups written', () {
    final s = fresh()
        .toggleDone(0, 0, t) // warm-up ✓
        .editSet(0, 1, t, weight: '40', rpe: '8') // weight + RPE only
        .editSet(0, 2, t, reps: '9'); // reps without ✓
    final sets = setsOf(s);
    expect(sets.length, 2);
    expect(sets[0]['is_warmup'], isTrue);
    expect(sets[1]['reps'], '9');
  });

  test('R-SET-11: set_index is contiguous among written sets, per exercise', () {
    final s = fresh().toggleDone(0, 0, t).toggleDone(0, 2, t).toggleDone(1, 0, t);
    expect(setsOf(s).map((e) => e['set_index']), [1, 2, 1]);
  });

  test('R-SET-12: ✓ without reps is written with planned reps, range as is', () {
    final sets = setsOf(fresh().toggleDone(0, 1, t).toggleDone(0, 2, t).editSet(0, 2, t, reps: '11'));
    expect(sets[0]['reps'], '8–12');
    expect(sets[1]['reps'], '11');
  });

  test('R-FIN-1: nothing to send without recorded sets / duration', () {
    expect(hasSomethingToSend(fresh()), isFalse);
    expect(hasSomethingToSend(fresh().editSet(0, 1, t, weight: '50')), isFalse);
    expect(hasSomethingToSend(fresh().editSet(0, 1, t, reps: '8')), isTrue);
    final c = fresh('Кардио 1');
    expect(hasSomethingToSend(c), isTrue);
    expect(hasSomethingToSend(c.editCardio(t, duration: '')), isFalse);
  });

  test('R-FIN-5: status is always completed; feel top-level (R-FIN-2)', () {
    final p = sessionPayload(fresh().toggleDone(0, 1, t).withFeel(7));
    expect(p['status'], 'completed');
    expect(p['feel'], '7');
    expect(p['date'], '2026-09-26');
    expect(p['day'], 'День 1');
    expect(p['plan'], 'fullbody');
    expect(p['week'], 'Неделя 1');
  });

  test('ADR-0002: exercise_id sent only when the plan has a slug', () {
    final sets = setsOf(fresh().toggleDone(0, 1, t).toggleDone(1, 0, t));
    expect(sets[0]['exercise_id'], 'lever-row');
    expect(sets[1]['exercise_id'], '');
    expect(sets[1]['name'], 'Планка');
  });

  test('R-CRD-2 / R-CRD-3: cardio payload has feel and an empty note', () {
    final p = cardioPayload(fresh('Кардио 1').editCardio(t, hr: '128', rpe: '6').withFeel(8));
    expect(p, containsPair('duration', '40'));
    expect(p, containsPair('hr', '128'));
    expect(p, containsPair('type', 'Ходьба с уклоном'));
    expect(p['note'], '');
    expect(p['feel'], '8');
    expect(validateCardioPayload(p), isNull);
  });

  group('R-FIN-10: client validation mirrors DATA-CONTRACT codes', () {
    Map<String, Object?> good() => sessionPayload(fresh().toggleDone(0, 1, t).withFeel(7));

    test('valid session passes', () => expect(validateSessionPayload(good()), isNull));
    test('no_session_id', () => expect(validateSessionPayload({...good(), 'session_id': ''}), 'no_session_id'));
    test('too_long', () {
      expect(validateSessionPayload({...good(), 'plan': 'x' * 101}), 'too_long');
      final p = good();
      (p['sets'] as List).first['weight'] = 'x' * 51;
      expect(validateSessionPayload(p), 'too_long');
    });
    test('bad_status', () => expect(validateSessionPayload({...good(), 'status': 'partial'}), 'bad_status'));
    test('bad_feel: required integer 1–10', () {
      for (final f in ['', '0', '11', '7.5', 'x']) {
        expect(validateSessionPayload({...good(), 'feel': f}), 'bad_feel', reason: f);
      }
      expect(validateSessionPayload({...good(), 'feel': '10'}), isNull);
    });
    test('no_sets', () => expect(validateSessionPayload({...good(), 'sets': []}), 'no_sets'));
    test('bad_rpe: empty or integer 1–10', () {
      final p = good();
      (p['sets'] as List).first['rpe'] = '11';
      expect(validateSessionPayload(p), 'bad_rpe');
      (p['sets'] as List).first['rpe'] = '1';
      expect(validateSessionPayload(p), isNull);
    });

    Map<String, Object?> cardio() => cardioPayload(fresh('Кардио 1').editCardio(t, rpe: '7').withFeel(5));
    test('cardio no_duration / bad_duration (>0, <1000)', () {
      expect(validateCardioPayload({...cardio(), 'duration': ''}), 'no_duration');
      expect(validateCardioPayload({...cardio(), 'duration': '0'}), 'bad_duration');
      expect(validateCardioPayload({...cardio(), 'duration': '1000'}), 'bad_duration');
      expect(validateCardioPayload({...cardio(), 'duration': '999'}), isNull);
    });
    test('cardio bad_hr (optional, >0, <300)', () {
      expect(validateCardioPayload({...cardio(), 'hr': ''}), isNull);
      expect(validateCardioPayload({...cardio(), 'hr': '300'}), 'bad_hr');
      expect(validateCardioPayload({...cardio(), 'hr': '0'}), 'bad_hr');
      expect(validateCardioPayload({...cardio(), 'hr': '299'}), isNull);
    });
    test('cardio bad_rpe / bad_feel (feel optional)', () {
      expect(validateCardioPayload({...cardio(), 'rpe': '0'}), 'bad_rpe');
      expect(validateCardioPayload({...cardio(), 'feel': ''}), isNull);
      expect(validateCardioPayload({...cardio(), 'feel': '11'}), 'bad_feel');
    });
  });
}
