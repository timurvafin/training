import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:training_tracker/app/controller.dart';
import 'package:training_tracker/data/api.dart';
import 'package:training_tracker/data/auth.dart';
import 'package:training_tracker/data/local_store.dart';
import 'package:training_tracker/domain/payload.dart';
import 'package:training_tracker/domain/plan.dart';
import 'package:training_tracker/domain/progress.dart';
import 'package:training_tracker/domain/rest.dart';
import 'package:training_tracker/domain/session.dart';

import '../domain/fixtures.dart';

class FakeTokens implements TokenProvider {
  int interactive = 0;
  @override
  Future<String> token({bool interactive = false}) async {
    if (interactive) this.interactive++;
    return 'tok';
  }
}

/// ApiClient with canned answers; `fail*` throw the given error once set.
class FakeApi extends ApiClient {
  FakeApi() : super('https://x/exec', FakeTokens());

  Plan planFor(String name) => Plan.fromJson(planJson, name: name);
  List<String> plans = ['fullbody', 'other'];
  Object? failBootstrap, failProgress, failPlan, failSave;
  final saved = <Map<String, Object?>>[];
  final progressCalls = <String>[];

  /// Fact per week, as parsed sessions.
  final fact = <String, Map<String, Session>>{};

  @override
  Future<Bootstrap> bootstrap([String? planName]) async {
    if (failBootstrap case final e?) throw e;
    final name = planName != null && plans.contains(planName) ? planName : plans.firstOrNull ?? '';
    final p = planFor(name);
    return (plans: plans, plan: p, week: p.weeks.last, progress: fact[p.weeks.last] ?? const <String, Session>{});
  }

  @override
  Future<Plan> getPlan(String planName) async {
    if (failPlan case final e?) throw e;
    return planFor(planName);
  }

  @override
  Future<Map<String, Session>> getProgress(String plan, String week) async {
    progressCalls.add(week);
    if (failProgress case final e?) throw e;
    return fact[week] ?? const {};
  }

  @override
  Future<({int written, bool duplicate})> saveSession(Map<String, Object?> payload) => _save(payload);
  @override
  Future<({int written, bool duplicate})> saveCardio(Map<String, Object?> payload) => _save(payload);

  Future<({int written, bool duplicate})> _save(Map<String, Object?> p) async {
    if (failSave case final e?) throw e;
    final dup = saved.any((s) => s['session_id'] == p['session_id']);
    saved.add(p);
    // The server now has it: the fact of that week contains the day.
    final sets = [
      for (final s in (p['sets'] as List? ?? const []).cast<Map<String, Object?>>())
        {...s, 'exercise': s['name']},
    ];
    fact[p['week'] as String] = {
      ...?fact[p['week']],
      ...parseProgress({
        p['day'] as String: {'session_id': p['session_id'], 'date': p['date'], 'feel': p['feel'], 'sets': sets, ...p},
      }, plan: p['plan'] as String, week: p['week'] as String),
    };
    return (written: dup ? 0 : 1, duplicate: dup);
  }
}

class FakeNotifier implements RestNotifier {
  final log = <String>[];
  DateTime? at;
  @override
  Future<void> schedule(DateTime at, String text) async {
    this.at = at;
    log.add('schedule $text');
  }

  @override
  Future<void> cancel() async {
    at = null;
    log.add('cancel');
  }
}

class FakeActivity implements RestActivity {
  final log = <String>[];
  RestTimer? shown;
  @override
  Future<void> show(RestTimer timer) async {
    shown = timer;
    log.add('show ${timer.exercise}');
  }

  @override
  Future<void> end() async {
    shown = null;
    log.add('end');
  }
}

class FakeHaptics implements Haptics {
  final log = <String>[];
  @override
  void tap() => log.add('tap');
  @override
  void selection() => log.add('selection');
  @override
  void restEnd() => log.add('restEnd');
  @override
  void success() => log.add('success');
}

var clock = DateTime(2026, 9, 27, 10);

class Rig {
  Rig(this.api, this.store, {this.retryEvery = const Duration(seconds: 30)});
  final Duration retryEvery;
  final FakeApi api;
  final LocalStore store;
  final notifier = FakeNotifier();
  final haptics = FakeHaptics();
  final activity = FakeActivity();
  final network = StreamController<bool>.broadcast();
  final asked = <Confirm>[];
  bool answer = true;

  late final c = AppController(
    api: api,
    store: store,
    notifier: notifier,
    haptics: haptics,
    activity: activity,
    now: () => clock,
    retryEvery: retryEvery,
    network: network.stream,
    confirm: (k) async {
      asked.add(k);
      return answer;
    },
  );
}

Future<Rig> rig({FakeApi? api, Map<String, Object> prefs = const {}, Duration? retryEvery}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final store = await LocalStore.open();
  final r = Rig(api ?? FakeApi(), store, retryEvery: retryEvery ?? const Duration(seconds: 30));
  await r.c.start();
  return r;
}

/// Same device after the app was killed: new controller over the same storage.
/// [flush] = false when the test wrote the stored draft by hand.
Future<Rig> relaunch(Rig old, {bool flush = true}) async {
  if (flush) await old.c.flushDraft();
  old.c.dispose();
  final r = Rig(old.api, await LocalStore.open());
  await r.c.start();
  return r;
}

void main() {
  setUp(() => clock = DateTime(2026, 9, 27, 10));

  test('R-START-1/2/3: bootstrap → last week, first day, plan form', () async {
    final r = await rig();
    final c = r.c;
    expect(c.phase, Phase.ready);
    expect([c.plan.name, c.week, c.day], ['fullbody', 'Неделя 2', 'День 1']);
    expect(c.readonly, isNull);
    expect(c.sync.kind, SyncKind.hidden);
    expect(r.api.progressCalls, isEmpty); // fact came with bootstrap
  });

  test('R-START-2: local prefs pick plan/week/day; other week → getProgress under loading', () async {
    final r = await rig(prefs: {'plan_name': 'other', 'last_week': 'Неделя 1', 'last_day': 'Кардио 1'});
    expect([r.c.plan.name, r.c.week, r.c.day], ['other', 'Неделя 1', 'Кардио 1']);
    expect(r.api.progressCalls, ['Неделя 1']);
  });

  test('R-START-5/6: bootstrap offline → error screen, draft kept note; retry works', () async {
    final api = FakeApi()..failBootstrap = ApiOffline('x');
    final r = await rig(api: api);
    expect(r.c.phase, Phase.error);
    expect(r.c.startError, 'Нет сети');
    expect(r.c.hasSavedDraft, isFalse);
    api.failBootstrap = null;
    await r.c.start();
    expect(r.c.phase, Phase.ready);
  });

  test('R-START-10: no plan tabs → noPlan', () async {
    final r = await rig(api: FakeApi()..plans = []);
    expect(r.c.phase, Phase.noPlan);
  });

  test('R-START-11: auth required → signIn; signIn runs interactive login and bootstraps', () async {
    final api = FakeApi()..failBootstrap = ApiAuthRequired();
    final r = await rig(api: api);
    expect(r.c.phase, Phase.signIn);
    api.failBootstrap = null;
    await r.c.signIn();
    expect((api.tokenProvider as FakeTokens).interactive, 1);
    expect(r.c.phase, Phase.ready);
  });

  test('R-SET-8, R-TMR-1/3/6, R-FIN-3, R-DRAFT-3: ✓ → timer → finish → sent → read-only', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    final c = r.c;
    c.toggleDone(0, 1);
    expect(c.session.sessionId, isNotEmpty); // R-DRAFT-5
    expect(c.timer!.total, const Duration(seconds: 120));
    expect(r.notifier.log, ['schedule Отдых окончен · Рычажная тяга']);
    expect(r.haptics.log, ['tap']);

    clock = clock.add(const Duration(seconds: 121));
    c.tick();
    expect(c.overrest, isTrue);
    expect(r.haptics.log.last, 'restEnd');
    c.tick();
    expect(r.haptics.log.where((h) => h == 'restEnd'), hasLength(1)); // one signal per rest

    await c.flushDraft();
    expect(r.store.draft!.session.sessionId, c.session.sessionId);
    expect(c.canFinish, isTrue);

    final sid = c.session.sessionId;
    await c.finish(7);
    expect(r.api.saved.single['session_id'], sid);
    expect(r.api.saved.single['feel'], '7');
    expect(r.api.saved.single['date'], '2026-09-27'); // R-FIN-6
    expect(c.timer, isNull); // R-TMR-5
    expect(r.notifier.log.last, 'cancel');
    expect(r.store.draft, isNull);
    expect(c.sync.kind, SyncKind.sent);
    expect(c.isCompleted('День 1'), isTrue);
    expect(c.readonly!.sessionId, sid);
    expect(c.editable, isFalse);
    expect(c.canFinish, isFalse);
    expect(c.banner, 'Завершена 27.09 · самочувствие 7'); // fact reread → R-RO-2
    expect(r.haptics.log.last, 'success');
  });

  test('R-FIN-3: fact reread fails → read-only from the snapshot, just-sent banner', () async {
    final api = FakeApi();
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    r.c.editSet(0, 1, reps: '10');
    api.failProgress = ApiOffline('x');
    await r.c.finish(6);
    expect(r.c.banner, 'Тренировка завершена и отправлена');
    expect(r.c.isCompleted('День 1'), isTrue);
    expect(r.c.readonly!.exercises.single.sets.single.reps, '10');
  });

  test('R-FIN-7/8, R-SYNC-2: offline → unlocked, ↻ resends current state with same session_id', () async {
    final api = FakeApi()..failSave = ApiOffline('timeout');
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    final c = r.c;
    c.toggleDone(0, 1);
    final sid = c.session.sessionId;
    await c.finish(8);
    expect(c.sync.kind, SyncKind.offline);
    expect(c.sync.canRetry, isTrue);
    expect(c.editable, isTrue);
    expect(c.canFinish, isTrue);
    expect(c.session.feel, 8);
    expect(r.store.draft!.session.sending, isFalse);

    c.editSet(0, 2, reps: '9'); // edit after failure goes into the retry
    api.failSave = null;
    await c.retry();
    expect(api.saved.single['session_id'], sid);
    expect((api.saved.single['sets'] as List), hasLength(2));
    expect(api.saved.single['feel'], '8');
    expect(c.readonly, isNotNull);
  });

  test('R-FIN-8: offline failure is auto-retried when the app returns to the foreground', () async {
    final api = FakeApi()..failSave = ApiOffline('x');
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    await r.c.finish(5);
    api.failSave = null;
    r.c.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(api.saved, isEmpty);
    r.c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(api.saved, hasLength(1));
    expect(r.c.sync.kind, SyncKind.sent);
  });

  test('R-FIN-8: while offline and on screen, the send is retried every period; not in background', () async {
    const period = Duration(milliseconds: 20);
    final api = FakeApi()..failSave = ApiOffline('x');
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'}, retryEvery: period);
    r.c.toggleDone(0, 1);
    await r.c.finish(5);
    expect(api.saved, isEmpty);
    await Future<void>.delayed(period * 3);
    expect(r.c.sync.kind, SyncKind.offline); // still failing, still retrying
    r.c.didChangeAppLifecycleState(AppLifecycleState.paused);
    api.failSave = null;
    await Future<void>.delayed(period * 3);
    expect(api.saved, isEmpty); // no retries in background
    r.c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    api.failSave = ApiOffline('x');
    await pumpEventQueue();
    api.failSave = null;
    await Future<void>.delayed(period * 3);
    expect(api.saved, hasLength(1));
    expect(r.c.sync.kind, SyncKind.sent);
  });

  test('R-FIN-8: server reject is not auto-retried by the period', () async {
    const period = Duration(milliseconds: 20);
    final api = FakeApi()..failSave = ApiRejected('busy', 'lock');
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'}, retryEvery: period);
    r.c.toggleDone(0, 1);
    await r.c.finish(7);
    api.failSave = null;
    await Future<void>.delayed(period * 3);
    expect(api.saved, isEmpty);
  });

  test('R-FIN-8, R-DRAFT-1: draft left "sending" after a kill is retried on start', () async {
    final api = FakeApi()..failSave = ApiOffline('x');
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    await r.c.flushDraft();
    await r.store.saveDraft(r.c.session.withFeel(7).withSending(true)); // killed mid-send
    api.failSave = null;
    final r2 = await relaunch(r, flush: false);
    await pumpEventQueue();
    expect(api.saved.single['session_id'], r.c.session.sessionId);
    expect(r2.c.readonly, isNotNull);
  });

  test('R-SYNC-2, R-FIN-7: server reject → «Отказ: таблица занята», no auto retry', () async {
    final api = FakeApi()..failSave = ApiRejected('busy', 'lock');
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    await r.c.finish(7);
    expect(r.c.sync.kind, SyncKind.rejected);
    expect(r.c.sync.text, 'Отказ: таблица занята');
    expect(r.c.canFinish, isTrue);
    r.c.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(api.saved, isEmpty);
  });

  test('R-FIN-10: client validation fails → reject without a request', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    await r.c.finish(11);
    expect(r.c.sync.text, 'Отказ: неверные данные: самочувствие');
    expect(r.api.saved, isEmpty);
  });

  test('R-START-11: send needs Google login → ↻ signs in first, then resends', () async {
    final api = FakeApi()..failSave = ApiAuthRequired();
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    await r.c.finish(7);
    expect(r.c.sync.kind, SyncKind.auth);
    expect(r.c.sync.text, 'Отказ: нужен вход в Google');
    api.failSave = null;
    await r.c.retry();
    expect((api.tokenProvider as FakeTokens).interactive, 1);
    expect(api.saved, hasLength(1));
  });

  test('R-FIN-4: duplicate answer is a success', () async {
    final api = FakeApi();
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    final s = r.c.session.withFeel(7);
    await api.saveSession(sessionPayload(s)); // server already has it
    await r.c.finish(7);
    expect(r.c.sync.kind, SyncKind.sent);
  });

  test('R-SYNC-1: offline while editing → «Нет сети — черновик сохраняется»; back online → hidden', () async {
    final r = await rig();
    final c = r.c;
    expect(c.sync.kind, SyncKind.hidden);
    r.network.add(false);
    await pumpEventQueue();
    expect(c.sync.kind, SyncKind.offlineDraft);
    expect(c.sync.text, 'Нет сети — черновик сохраняется');
    expect(c.sync.canRetry, isFalse);
    r.network.add(true);
    await pumpEventQueue();
    expect(c.sync.kind, SyncKind.hidden);
  });

  test('R-SEL-2: guard refused → nothing changes; consent → draft deleted, day switched', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    final c = r.c;
    c.toggleDone(0, 1);
    await c.flushDraft();
    r.answer = false;
    await c.selectDay('Кардио 1');
    expect(r.asked, [Confirm.discardDraft]);
    expect(c.day, 'День 1');
    expect(c.session.exercises[0].sets[1].done, isTrue);
    expect(c.timer, isNotNull);

    r.answer = true;
    await c.selectDay('Кардио 1');
    expect(c.day, 'Кардио 1');
    expect(r.store.draft, isNull);
    expect(c.timer, isNull); // R-TMR-5
    expect(r.store.lastDay, 'Кардио 1'); // R-SEL-7
    expect(c.session.cardio!.duration, '40');
  });

  test('R-SEL-2: toggled back to the plan form → no guard', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    r.c.toggleDone(0, 1);
    await r.c.selectDay('Кардио 1');
    expect(r.asked, isEmpty);
    expect(r.c.day, 'Кардио 1');
  });

  test('R-SEL-3/4/5: week change loads the fact; failure keeps the old week with an error', () async {
    final api = FakeApi();
    final r = await rig(api: api);
    await r.c.selectDay('Кардио 1');
    expect(api.progressCalls, isEmpty); // R-SEL-5
    api.failProgress = ApiOffline('x');
    await r.c.selectWeek('Неделя 1');
    expect(r.c.week, 'Неделя 2');
    expect(r.c.sync.kind, SyncKind.error);
    expect(r.c.sync.text, 'Неделя не загрузилась: нет сети');
    api.failProgress = null;
    await r.c.selectWeek('Неделя 1');
    expect(r.c.week, 'Неделя 1');
    expect(r.c.sync.kind, SyncKind.hidden);
    expect(r.store.lastWeek, 'Неделя 1');
  });

  test('R-SEL-6: plan switch failure → stays on the old plan with an error; success writes plan_name', () async {
    final api = FakeApi()..failPlan = ApiRejected('exception', 'x');
    final r = await rig(api: api);
    await r.c.selectPlan('other');
    expect(r.c.phase, Phase.ready);
    expect(r.c.plan.name, 'fullbody');
    expect(r.c.sync.text, 'План не загрузился: ошибка сервера');
    expect(r.store.planName, isNull);
    api.failPlan = null;
    await r.c.selectPlan('other');
    expect(r.c.plan.name, 'other');
    expect(r.store.planName, 'other');
  });

  test('R-START-4/7, R-DRAFT-2/4: draft and timer restored after a kill', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    await r.c.selectDay('Кардио 1');
    await r.c.selectDay('День 1');
    r.c.editSet(0, 1, reps: '11', rpe: '8');
    r.c.toggleDone(0, 1);
    clock = clock.add(const Duration(seconds: 30));
    final r2 = await relaunch(r);
    final c = r2.c;
    expect([c.week, c.day], ['Неделя 1', 'День 1']);
    expect(c.session.sessionId, r.c.session.sessionId);
    expect(c.session.exercises[0].sets[1].reps, '11');
    expect(c.timer!.left(clock), const Duration(seconds: 90));
  });

  test('R-START-7: timer ended more than 10 min ago is dropped and its notification cancelled', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    clock = clock.add(const Duration(minutes: 13));
    final r2 = await relaunch(r);
    expect(r2.c.timer, isNull);
    expect(r2.notifier.log, ['cancel']);
    expect(r2.c.session.exercises[0].sets[1].done, isTrue);
  });

  test('R-START-9: draft already in the fact (lost answer) → deleted, read-only', () async {
    final api = FakeApi();
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    await r.c.flushDraft();
    await api.saveSession(sessionPayload(r.c.session.withFeel(7))); // server wrote it, answer lost
    final r2 = await relaunch(r);
    expect(r2.c.readonly!.sessionId, r.c.session.sessionId);
    expect(r2.store.draft, isNull);
  });

  test('R-START-9: fact of the day has another session_id → draft wins, editable', () async {
    final api = FakeApi();
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    await r.c.flushDraft();
    final other = Session.fromPlan(r.c.plan, 'Неделя 1', r.c.plan.day('День 1')!).toggleDone(0, 1, clock).withFeel(5);
    await api.saveSession(sessionPayload(other));
    final r2 = await relaunch(r);
    expect(r2.c.readonly, isNull);
    expect(r2.c.session.sessionId, r.c.session.sessionId);
  });

  test('R-START-8: draft does not fit the plan → R-START-2 + «Удалить»; kept until consent', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    await r.c.flushDraft();
    final d = r.store.draft!;
    await r.store.saveDraft(Session.fromJson({...d.session.toJson(), 'day': 'Удалённый день'}));
    final r2 = await relaunch(r, flush: false);
    expect(r2.c.sync.kind, SyncKind.staleDraft);
    expect(r2.c.day, 'День 1');
    expect(r2.c.session.sessionId, isEmpty);
    expect(r2.store.draft, isNotNull);
    await r2.c.deleteStaleDraft();
    expect(r2.store.draft, isNull);
  });

  test('R-RO-4: «Начать заново» asks, then a fresh editable session with a new session_id', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    r.c.toggleDone(0, 1);
    final first = r.c.session.sessionId;
    await r.c.finish(7);
    r.answer = false;
    await r.c.restart();
    expect(r.c.readonly, isNotNull);
    r.answer = true;
    await r.c.restart();
    expect(r.asked, [Confirm.restart, Confirm.restart]);
    expect(r.c.readonly, isNull);
    r.c.toggleDone(0, 1);
    expect(r.c.session.sessionId, isNot(first));
  });

  test('R-SET-10: removing a filled last set asks; refusal keeps it', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    r.c.editSet(0, 2, reps: '8');
    r.answer = false;
    await r.c.removeSet(0);
    expect(r.c.session.exercises[0].sets, hasLength(3));
    r.answer = true;
    await r.c.removeSet(0);
    expect(r.c.session.exercises[0].sets, hasLength(2));
    await r.c.removeSet(1); // one set left → no-op
    expect(r.c.session.exercises[1].sets, hasLength(1));
  });

  test('R-TMR-2/6/8/9: ±15, pause, restart on another ✓, over-rest locks controls', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    final c = r.c;
    c.toggleDone(0, 0); // warm-up, 45 s
    expect(c.timer!.total, const Duration(seconds: 45));
    c.timerAdjust(15);
    expect(r.notifier.at, clock.add(const Duration(seconds: 60)));
    c.timerTogglePause();
    expect(r.notifier.log.last, 'cancel');
    c.timerTogglePause();
    expect(r.notifier.log.last, startsWith('schedule'));
    c.toggleDone(0, 1); // R-TMR-8
    expect(c.timer!.setIndex, 1);
    expect(c.timer!.total, const Duration(seconds: 120));
    clock = clock.add(const Duration(seconds: 130));
    c.timerAdjust(15); // R-TMR-9: hidden in over-rest
    expect(c.overrest, isTrue);
    c.timerDismiss();
    expect(c.timer, isNull);
    expect(r.notifier.log.last, 'cancel');
  });

  test('R-TMR-10: Live Activity follows start, +15, pause and «Пропустить»; mute keeps it', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    final a = r.activity;
    expect(a.log, ['end']); // launch without a timer clears a leftover
    r.c.toggleDone(0, 1);
    expect(a.shown!.endsAt, clock.add(r.c.timer!.total));
    r.c.timerAdjust(15);
    expect(a.shown!.endsAt, r.c.timer!.endsAt);
    r.c.timerTogglePause();
    expect(a.shown!.paused, isTrue);
    await r.c.setMuted(true);
    expect(a.shown, isNotNull);
    r.c.timerDismiss();
    expect(a.log.last, 'end');
    expect(a.shown, isNull);
  });

  test('R-SET-8, R-TMR-11: un-✓ of the set that started the rest stops it; an earlier set does not', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    final c = r.c;
    c.toggleDone(0, 0);
    c.toggleDone(0, 1);
    c.toggleDone(0, 0); // earlier set → timer keeps running
    expect(c.timer!.setIndex, 1);
    c.toggleDone(0, 1);
    expect(c.timer, isNull);
    expect(r.notifier.log.last, 'cancel');
    expect(r.activity.log.last, 'end');
  });

  test('R-TMR-3: muted → no signal and no notification', () async {
    final r = await rig(prefs: {'last_week': 'Неделя 1'});
    await r.c.setMuted(true);
    r.c.toggleDone(0, 1);
    expect(r.notifier.log.where((l) => l.startsWith('schedule')), isEmpty);
    clock = clock.add(const Duration(seconds: 200));
    r.c.tick();
    expect(r.haptics.log, isNot(contains('restEnd')));
  });

  test('R-CRD-2, R-SYNC-3: cardio without duration shows the hint, finish sends saveCardio', () async {
    final api = FakeApi();
    final r = await rig(api: api, prefs: {'last_week': 'Неделя 1', 'last_day': 'Кардио 1'});
    r.c.editCardio(duration: '');
    expect(r.c.sync.kind, SyncKind.hint);
    expect(r.c.canFinish, isFalse);
    r.c.editCardio(duration: '35', hr: '120');
    await r.c.finish(6);
    expect(api.saved.single['duration'], '35');
    expect(api.saved.single['feel'], '6');
    expect(r.c.isCompleted('Кардио 1'), isTrue);
  });
}
