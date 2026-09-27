import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/data/demo_backend.dart';

void main() {
  test('demo backend: plan, seeded fact, save → fact, same session_id → duplicate', () async {
    final api = demoApi();
    final b = await api.bootstrap();
    expect(b.plans, ['fullbody', 'Восстановление']);
    expect(b.plan.weeks, hasLength(4));
    expect([for (final d in b.plan.days) d.dayName], ['День 1', 'День 2', 'День 3', 'Кардио 1']);
    expect(b.plan.days.last.isCardioDay, isTrue);

    final w3 = await api.getProgress('fullbody', demoWeek);
    expect(w3.keys, ['День 1']);
    expect(w3['День 1']!.feel, 6);

    final payload = {
      'session_id': 's1', 'plan': 'fullbody', 'week': demoWeek, 'date': '2026-09-27', 'day': 'День 2', 'status': 'completed', 'feel': '7',
      'sets': [
        {'name': 'Румынская тяга', 'exercise_id': 'rdl', 'set_index': 1, 'is_warmup': false, 'reps': '8', 'weight': '80', 'rpe': '8', 'note': ''},
      ],
    };
    expect(await api.saveSession(payload), (written: 1, duplicate: false));
    expect(await api.saveSession(payload), (written: 0, duplicate: true));
    final d2 = (await api.getProgress('fullbody', demoWeek))['День 2']!;
    expect(d2.feel, 7);
    expect(d2.exercises.single.sets.single.weight, '80');
  });
}
