import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:training_tracker/data/local_store.dart';
import 'package:training_tracker/domain/rest.dart';
import 'package:training_tracker/domain/session.dart';

import '../domain/fixtures.dart';

final now = DateTime(2026, 9, 27, 10);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('prefs round-trip (R-DRAFT-6)', () async {
    final s = await LocalStore.open();
    expect(s.planName, isNull);
    expect(s.muted, isFalse);
    await s.setPlanName('fullbody');
    await s.setLastWeek('Неделя 2');
    await s.setLastDay('День 1');
    await s.setMuted(true);
    final again = await LocalStore.open();
    expect([again.planName, again.lastWeek, again.lastDay, again.muted], ['fullbody', 'Неделя 2', 'День 1', true]);
  });

  test('draft with timer: save, load, clear (R-DRAFT-1, R-DRAFT-3, R-DRAFT-4)', () async {
    final s = await LocalStore.open();
    expect(s.draft, isNull);
    final session = Session.fromPlan(plan(), 'Неделя 1', plan().day('День 1')!).toggleDone(0, 1, now).withFeel(7).withSending(true);
    final timer = RestTimer.start(exercise: 'Рычажная тяга', exerciseIndex: 0, setIndex: 1, rest: 120, now: now);
    await s.saveDraft(session, timer: timer);
    final d = (await LocalStore.open()).draft!;
    expect(d.session.toJson(), session.toJson());
    expect(d.timer!.toJson(), timer.toJson());
    await s.saveDraft(session);
    expect(s.draft!.timer, isNull);
    await s.clearDraft();
    expect(s.draft, isNull);
  });

  test('unreadable draft → null', () async {
    SharedPreferences.setMockInitialValues({'draft': '{oops'});
    expect((await LocalStore.open()).draft, isNull);
  });

  group('RestTimer', () {
    RestTimer t() => RestTimer.start(exercise: 'X', exerciseIndex: 0, setIndex: 0, rest: null, now: now);
    Duration s(int n) => Duration(seconds: n);

    test('R-TMR-1/4: 90 s default, absolute end, negative in over-rest', () {
      expect(t().total, s(90));
      expect(t().left(now.add(s(30))), s(60));
      expect(t().left(now.add(s(100))), s(-10));
    });

    test('R-TMR-2: ±15 never below zero; pause keeps the remainder', () {
      expect(t().adjust(s(15), now).left(now), s(105));
      expect(t().adjust(s(-15), now.add(s(80))).left(now.add(s(80))), Duration.zero);
      final p = t().togglePause(now.add(s(30)));
      expect(p.paused, isTrue);
      expect(p.left(now.add(s(500))), s(60));
      expect(p.adjust(s(15), now).left(now), s(75));
      final r = p.togglePause(now.add(s(500)));
      expect(r.left(now.add(s(510))), s(50));
      expect(RestTimer.fromJson(p.toJson()).toJson(), p.toJson());
    });

    test('R-START-7: restored if ended ≤ 10 min ago or paused', () {
      expect(t().restorable(now.add(s(90 + 600))), isTrue);
      expect(t().restorable(now.add(s(90 + 601))), isFalse);
      expect(t().togglePause(now).restorable(now.add(const Duration(hours: 5))), isTrue);
    });
  });
}
