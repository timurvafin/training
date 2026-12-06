// App state on top of ApiClient / LocalStore / domain (SPEC §4–§12, mobile/docs/design/screens.md).
// Screens read getters and call methods; confirmations, notifications and haptics are injected.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/api.dart';
import '../data/local_store.dart';
import '../domain/payload.dart';
import '../domain/plan.dart';
import '../domain/progress.dart';
import '../domain/rest.dart';
import '../domain/session.dart';

/// Confirmations shown as action sheets (§3): D-GUARD, D-REMOVE-SET, D-RESTART.
enum Confirm { discardDraft, removeSet, restart }

/// Shows the action sheet for [kind]; true = the verb, false = «Отмена».
typedef Confirmer = Future<bool> Function(Confirm kind);

/// Local "rest is over" notification (R-TMR-3, R-TMR-6, R-TMR-7). The implementation asks for
/// permission on the first schedule and does not present it while the app is in the foreground.
abstract interface class RestNotifier {
  Future<void> schedule(DateTime at, String text);
  Future<void> cancel();
}

/// Rest timer Live Activity: countdown on the lock screen and in the Dynamic Island (R-TMR-10).
abstract interface class RestActivity {
  /// Starts the one activity or updates it to [timer] (running or paused).
  Future<void> show(RestTimer timer);

  /// Ends every activity of the app.
  Future<void> end();
}

/// No Live Activity: tests and platforms without it.
class NoRestActivity implements RestActivity {
  const NoRestActivity();
  @override
  Future<void> show(RestTimer timer) async {}
  @override
  Future<void> end() async {}
}

/// R-SET-UI-3.
abstract interface class Haptics {
  /// ✓ of a set — light impact.
  void tap();

  /// RPE, set type, stepper step.
  void selection();

  /// Rest end signal (sound + notification haptic), R-TMR-3; not called when muted.
  void restEnd();

  /// Successful send.
  void success();
}

/// Full-screen states: S-LOADING, S-ERROR, «Войти в Google» (R-START-11), «Нет плана» (R-START-10), S-MAIN.
enum Phase { loading, error, signIn, noPlan, ready }

/// C-SYNC states (R-SYNC-1…4).
enum SyncKind { hidden, sending, sent, offline, rejected, auth, error, hint, staleDraft, offlineDraft }

class SyncLine {
  const SyncLine(this.kind, [this.text = '']);
  final SyncKind kind;
  final String text;

  /// «↻ Повторить» (R-SYNC-2).
  bool get canRetry => kind == SyncKind.offline || kind == SyncKind.rejected || kind == SyncKind.auth;

  static const hidden = SyncLine(SyncKind.hidden);
}

/// R-SYNC-2: reject code → reason text.
String rejectReason(String code) {
  if (code == 'busy') return 'таблица занята';
  if (code == 'no_sheet') return 'нет листа в таблице';
  if (const {'exception', 'bad_request', 'bad_action'}.contains(code)) return 'ошибка сервера';
  if (code.startsWith('bad_')) {
    const fields = {
      'rpe': 'RPE', 'feel': 'самочувствие', 'duration': 'длительность', 'hr': 'пульс', 'reps': 'повторы',
      'weight': 'вес', 'status': 'статус', 'set': 'подход', 'payload': 'запрос',
    };
    final f = code.substring(4);
    return 'неверные данные: ${fields[f] ?? f}';
  }
  return code; // other codes (no_sets, too_long, forbidden, …) as is
}

String _reason(Object e) => switch (e) {
      ApiOffline() => 'нет сети',
      ApiAuthRequired() => 'нужен вход в Google',
      ApiRejected(:final code) => rejectReason(code),
      _ => 'ошибка сервера',
    };

class AppController extends ChangeNotifier with WidgetsBindingObserver {
  AppController({
    required this.api,
    required this.store,
    required this.confirm,
    required this.notifier,
    required this.haptics,
    this.activity = const NoRestActivity(),
    DateTime Function()? now,
    this.saveDelay = const Duration(milliseconds: 300),
    this.retryEvery = const Duration(seconds: 30),
    this.finishDelay = Duration.zero,
    Stream<bool>? network,
  }) : now = now ?? DateTime.now {
    _networkSub = network?.listen((online) {
      if (_offline == !online) return;
      _offline = !online;
      _notify();
    }, onError: (Object _) {});
  }

  final ApiClient api;
  final LocalStore store;
  final Confirmer confirm;
  final RestNotifier notifier;
  final Haptics haptics;
  final RestActivity activity;
  final DateTime Function() now;

  /// R-DRAFT-2: debounce of the draft write (≤ 1 s).
  final Duration saveDelay;

  /// R-FIN-8: auto retry period after a network failure while the app is on screen.
  final Duration retryEvery;

  /// R-START-1: S-LOADING stays this long after the data is in, so the bar can run to 100%.
  final Duration finishDelay;

  Phase _phase = Phase.loading;
  String _loadStatus = '';
  bool _loadDone = false;
  String _startError = '';
  List<String> _plans = const [];
  Plan _plan = const Plan(name: '', weeks: [], days: []);
  String _week = '';
  String _day = '';
  Map<String, Session> _progress = const {};
  Session _form = const Session(plan: '', week: '', day: '');
  Session _session = const Session(plan: '', week: '', day: '');
  Session? _readonly;
  bool _justSent = false;
  bool _weekLoading = false;
  SyncLine? _msg;
  bool _pendingRetry = false;
  RestTimer? _timer;
  bool _signaled = false;
  bool _foreground = true;
  Timer? _saveTimer;
  Timer? _retryTimer;
  StreamSubscription<bool>? _networkSub;
  bool _offline = false;
  bool _disposed = false;

  // ---- read side ----

  Phase get phase => _phase;

  /// S-LOADING status line: the request in flight right now (R-START-1, R-SEL-6).
  String get loadStatus => _loadStatus;

  /// S-LOADING: everything is loaded, the bar runs to 100% (only on success).
  bool get loadDone => _loadDone;

  /// S-ERROR reason (R-START-5).
  String get startError => _startError;

  /// R-START-6: «Черновик сохранён на устройстве» on S-ERROR.
  bool get hasSavedDraft => store.draft != null;

  List<String> get plans => _plans;
  Plan get plan => _plan;
  String get week => _week;
  String get day => _day;

  /// R-SEL-1: ✓ of the day in the title menu.
  bool isCompleted(String dayName) => _progress.containsKey(dayName);

  /// O-WEEK (R-SEL-3).
  bool get weekLoading => _weekLoading;

  /// Editable session of the open day (plan form or draft). Ignore when [readonly] is set.
  Session get session => _session;

  /// S-READONLY: fact of the day (R-RO-1) or the sent snapshot (R-FIN-3).
  Session? get readonly => _readonly;

  bool get sending => _session.sending;

  /// Fields and stepper are active.
  bool get editable => _phase == Phase.ready && _readonly == null && !_session.sending;

  /// R-SET-13, R-CRD-4: S-EMPTY.
  bool get nothingPlanned => _readonly == null && _session.nothingPlanned;

  /// R-FIN-1.
  bool get canFinish => editable && hasSomethingToSend(_session);

  bool get muted => store.muted;

  /// C-BANNER (R-FIN-3, R-FIN-9, R-RO-2); null = hidden. «Начать заново» is shown with [readonly] && ![justSent].
  String? get banner {
    if (_session.sending) return 'Идёт отправка…';
    if (_justSent) return 'Тренировка завершена и отправлена';
    if (_readonly case final r?) return readonlyBanner(r);
    return null;
  }

  bool get justSent => _justSent;

  /// C-SYNC (R-SYNC-4: sending > error > hint); the offline status of the draft (R-SYNC-1) goes before the hint.
  SyncLine get sync {
    if (_msg case final m?) return m;
    if (_offline && editable && !nothingPlanned) return const SyncLine(SyncKind.offlineDraft, 'Нет сети — черновик сохраняется');
    final c = _session.cardio;
    if (editable && c != null && c.duration.isEmpty) return const SyncLine(SyncKind.hint, 'Укажи длительность, чтобы завершить');
    return SyncLine.hidden;
  }

  RestTimer? get timer => _timer;

  /// R-TMR-3/R-TMR-9: over-rest (counting up, only «Готово»).
  bool get overrest => _timer != null && !_timer!.paused && _timer!.left(now()) <= Duration.zero;

  /// Dock «Дальше: …» (design review 2026-09-27): the first set without ✓ from the timer's exercise on,
  /// then the following exercises, then from the top; null when all are done or there is no timer.
  ({int ei, int si})? get nextSet {
    final t = _timer;
    final xs = _session.exercises;
    if (t == null || xs.isEmpty) return null;
    for (var k = 0; k < xs.length; k++) {
      final ei = (t.exerciseIndex + k) % xs.length;
      if (xs[ei].firstPending case final si?) return (ei: ei, si: si);
    }
    return null;
  }

  /// R-SET-1: the one highlighted set of the screen — the first working set without ✓ in day order
  /// (exercises, then sets); warm-ups are skipped; null when every working set is done.
  ({int ei, int si})? get focusSet {
    final xs = _session.exercises;
    for (var ei = 0; ei < xs.length; ei++) {
      final si = xs[ei].sets.indexWhere((s) => !s.isWarmup && !s.done);
      if (si >= 0) return (ei: ei, si: si);
    }
    return null;
  }

  /// Design review 2026-09-27: the set's weight is still the planned one (shown as a plan value, not as entered).
  /// A set added with «+» is compared with the plan's last working set (R-SET-9 copies it).
  bool weightFromPlan(int ei, int si) {
    if (ei >= _form.exercises.length || ei >= _session.exercises.length) return false;
    final plan = _form.exercises[ei].sets;
    if (plan.isEmpty) return false;
    final p = si < plan.length ? plan[si] : plan.lastWhere((s) => !s.isWarmup, orElse: () => plan.last);
    return _session.exercises[ei].sets[si].weight == p.weight;
  }

  // ---- start (R-START-*) ----

  Future<void> start() async {
    final draft = store.draft;
    final d = draft?.session;
    _phase = Phase.loading;
    _msg = null;
    _loading('Вход в Google…');
    try {
      await api.silentToken();
      _loading('Загружаю план…');
      final b = await api.bootstrap(d?.plan ?? store.planName);
      if (b.plans.isEmpty) return _setPhase(Phase.noPlan);
      var plan = b.plan;
      Map<String, Session>? progress = b.progress;
      if (!b.plans.contains(plan.name)) {
        // Requested plan is gone (R-START-2 → first tab).
        _loading('Загружаю план «${b.plans.first}»…');
        plan = await api.getPlan(b.plans.first);
        progress = null;
      }
      if (plan.isEmpty) return _setPhase(Phase.noPlan);
      final fits = d != null && d.plan == plan.name && plan.weeks.contains(d.week) && plan.day(d.day) != null;
      final lastWeek = store.lastWeek, lastDay = store.lastDay;
      _plans = b.plans;
      _plan = plan;
      _week = fits ? d.week : (plan.weeks.contains(lastWeek) ? lastWeek! : plan.weeks.last);
      _day = fits ? d.day : (lastDay != null && plan.day(lastDay) != null ? lastDay : plan.days.first.dayName);
      if (progress == null || _week != b.week) {
        _loading('Загружаю факт недели…');
        progress = await api.getProgress(plan.name, _week);
      }
      _progress = progress;
      var restore = fits ? draft : null;
      if (restore != null && draftAlreadySent(_progress, restore.session)) {
        await _clearDraft(); // R-START-9
        restore = null;
      }
      if (draft?.timer != null && restore == null) _bg(notifier.cancel()); // R-START-7
      _openDay(draft: restore);
      if (_timer == null) _bg(activity.end()); // R-TMR-10: a leftover from the previous run
      if (d != null && !fits) _msg = const SyncLine(SyncKind.staleDraft, 'Черновик не подходит к плану'); // R-START-8
      await _finishLoading();
      _phase = Phase.ready;
      _notify();
      if (_session.sending) {
        // R-FIN-8: left "in flight" by a restart → failure + auto retry.
        _session = _session.withSending(false);
        unawaited(_send());
      }
    } on ApiAuthRequired {
      _setPhase(Phase.signIn);
    } catch (e) {
      _startError = e is ApiOffline ? 'Нет сети' : 'Отказ: ${_reason(e)}';
      _setPhase(Phase.error);
    }
  }

  /// R-START-11: «Войти в Google» → interactive sign-in → bootstrap again.
  Future<void> signIn() async {
    try {
      await api.tokenProvider.token(interactive: true);
    } catch (_) {
      return; // stays on the sign-in screen
    }
    await start();
  }

  /// R-START-8 «Удалить».
  Future<void> deleteStaleDraft() async {
    _msg = null;
    await _clearDraft();
    _notify();
  }

  // ---- selection (R-SEL-*) ----

  Future<void> selectDay(String dayName) async {
    if (dayName == _day || _plan.day(dayName) == null || !await _guard()) return;
    _day = dayName;
    _bg(store.setLastDay(dayName)); // R-SEL-7
    _openDay();
    _notify();
  }

  Future<void> selectWeek(String week) async {
    if (week == _week || !_plan.weeks.contains(week) || !await _guard()) return;
    _weekLoading = true;
    _notify();
    try {
      final p = await api.getProgress(_plan.name, week);
      _week = week;
      _progress = p;
      _bg(store.setLastWeek(week));
      _openDay();
    } catch (e) {
      _msg = SyncLine(SyncKind.error, 'Неделя не загрузилась: ${_reason(e)}'); // R-SEL-3, R-SEL-4
    }
    _weekLoading = false;
    _notify();
  }

  /// R-SEL-6: atomic plan switch under the full-screen loading.
  Future<void> selectPlan(String name) async {
    if (name == _plan.name || !await _guard()) return;
    _phase = Phase.loading;
    _loading('Загружаю план «$name»…');
    try {
      final plan = await api.getPlan(name);
      if (plan.isEmpty) throw ApiRejected('no_weeks', 'в плане нет недель');
      final lastWeek = store.lastWeek, lastDay = store.lastDay;
      final week = plan.weeks.contains(lastWeek) ? lastWeek! : plan.weeks.last;
      _loading('Загружаю факт недели…');
      final progress = await api.getProgress(plan.name, week);
      _plan = plan;
      _week = week;
      _day = lastDay != null && plan.day(lastDay) != null ? lastDay : plan.days.first.dayName;
      _progress = progress;
      _bg(store.setPlanName(plan.name));
      _bg(store.setLastWeek(week));
      _bg(store.setLastDay(_day));
      _openDay();
      await _finishLoading();
    } catch (e) {
      _msg = SyncLine(SyncKind.error, 'План не загрузился: ${e is ApiRejected && e.code == 'no_weeks' ? e.message : _reason(e)}');
    }
    _phase = Phase.ready;
    _notify();
  }

  /// R-SEL-2: non-empty unsent draft → D-GUARD; consent deletes it (R-DRAFT-3) and resets the form.
  Future<bool> _guard() async {
    _act();
    final dirty = _readonly == null && _session.sessionId.isNotEmpty && (_session.sending || _session.differsFrom(_form));
    if (dirty && !await confirm(Confirm.discardDraft)) return false;
    if (_session.sessionId.isNotEmpty) await _clearDraft();
    _pendingRetry = false;
    _session = _form;
    _resetTimer();
    return true;
  }

  /// Opens [_day] of [_week]: draft → editable, fact → read-only (R-START-3), otherwise the plan form.
  void _openDay({Draft? draft}) {
    _resetTimer();
    _form = Session.fromPlan(_plan, _week, _plan.day(_day)!);
    _justSent = false;
    _pendingRetry = false;
    if (draft != null) {
      _session = draft.session;
      _readonly = null;
      final t = draft.timer;
      if (t != null && t.restorable(now())) {
        _timer = t; // R-START-7
        _signaled = !t.paused && t.left(now()) <= Duration.zero;
        _bg(activity.show(t)); // R-TMR-10
      } else if (t != null) {
        _bg(notifier.cancel());
      }
    } else {
      _session = _form;
      _readonly = _progress[_day];
    }
  }

  // ---- editing (§6, §8) ----

  void toggleDone(int ei, int si) {
    if (!editable) return;
    final turningOn = !_session.exercises[ei].sets[si].done;
    _edit(_session.toggleDone(ei, si, now()));
    haptics.tap();
    if (turningOn) {
      _startTimer(ei, si); // R-SET-8, R-TMR-8
    } else if (_timer?.exerciseIndex == ei && _timer?.setIndex == si) {
      timerDismiss(); // R-TMR-11: un-✓ of the set that started the rest
    }
  }

  void toggleWarmup(int ei, int si) {
    if (!editable) return;
    haptics.selection();
    _edit(_session.toggleWarmup(ei, si, now()));
  }

  void editSet(int ei, int si, {String? reps, String? weight, String? rpe}) {
    if (!editable) return;
    if (rpe != null) haptics.selection();
    _edit(_session.editSet(ei, si, now(), reps: reps, weight: weight, rpe: rpe));
  }

  void addSet(int ei) {
    if (!editable) return;
    haptics.selection();
    _edit(_session.addSet(ei, now()));
  }

  /// R-SET-10: D-REMOVE-SET for a filled last set.
  Future<void> removeSet(int ei) async {
    final ex = _session.exercises[ei];
    if (!editable || !ex.canRemoveSet) return;
    if (ex.removeNeedsConfirm && !await confirm(Confirm.removeSet)) return;
    if (!editable) return;
    haptics.selection();
    _edit(_session.removeSet(ei, now()));
  }

  void editCardio({String? type, String? duration, String? hr, String? rpe}) {
    if (!editable) return;
    _edit(_session.editCardio(now(), type: type, duration: duration, hr: hr, rpe: rpe));
  }

  /// R-FIN-2: score chosen in SH-FINISH, kept in the draft even if the sheet is dismissed.
  void setFeel(int feel) {
    if (!editable) return;
    _session = _touched().withFeel(feel);
    _scheduleSave();
    _notify();
  }

  /// An untouched cardio form (duration from the plan) is sendable but has no session_id/date yet (R-DRAFT-5, R-FIN-6).
  Session _touched() => _session.sessionId.isEmpty && _session.cardio != null ? _session.editCardio(now()) : _session;

  void _edit(Session next) {
    _act();
    _session = next;
    _scheduleSave();
    _notify();
  }

  // ---- rest timer (§7) ----

  void _startTimer(int ei, int si) {
    final ex = _session.exercises[ei];
    _timer = RestTimer.start(exercise: ex.name, exerciseIndex: ei, setIndex: si, rest: ex.sets[si].rest, now: now());
    _signaled = false;
    _reschedule();
    _scheduleSave();
    _notify();
  }

  /// R-TMR-2: −15/+15 (hidden in over-rest, R-TMR-9).
  void timerAdjust(int seconds) {
    final t = _timer;
    if (t == null || overrest) return;
    _timer = t.adjust(Duration(seconds: seconds), now());
    if (_timer!.left(now()) > Duration.zero) _signaled = false;
    _reschedule();
    _scheduleSave();
    _notify();
  }

  /// R-TMR-2: tap on the time — pause / resume; R-TMR-6: pause cancels, resume schedules.
  void timerTogglePause() {
    final t = _timer;
    if (t == null || overrest) return;
    _timer = t.togglePause(now());
    _reschedule();
    _scheduleSave();
    _notify();
  }

  /// «Пропустить» / «Готово».
  void timerDismiss() {
    if (_timer == null) return;
    _resetTimer();
    _scheduleSave();
    _notify();
  }

  /// Called every second by the dock while [timer] is set. Zero crossing → signal (R-TMR-3).
  void tick() {
    final t = _timer;
    if (t == null) return;
    if (!_signaled && !t.paused && t.left(now()) <= Duration.zero) {
      _signaled = true;
      if (!muted && _foreground) haptics.restEnd();
    }
    _notify();
  }

  /// ⚙ «Сигнал окончания отдыха», applied at once (R-SET-UI-1); off → no signal and no notification.
  Future<void> setMuted(bool v) async {
    await store.setMuted(v);
    _reschedule();
    _notify();
  }

  /// R-TMR-6 notification and R-TMR-10 Live Activity follow the timer; ⚙ mute touches only the notification.
  void _reschedule() {
    final t = _timer;
    if (t != null) _bg(activity.show(t));
    if (t == null || t.paused || muted || t.left(now()) <= Duration.zero) {
      _bg(notifier.cancel());
    } else {
      _bg(notifier.schedule(t.endsAt!, 'Отдых окончен · ${t.exercise}'));
    }
  }

  /// R-TMR-5.
  void _resetTimer() {
    if (_timer == null) return;
    _timer = null;
    _bg(notifier.cancel());
    _bg(activity.end());
  }

  // ---- finish and send (§9, §11) ----

  /// SH-FINISH «Отправить».
  Future<void> finish(int feel) async {
    if (!canFinish) return;
    _act();
    _session = _touched().withFeel(feel);
    await _send();
  }

  /// ↻ (R-FIN-7); for «нужен вход в Google» signs in first (R-START-11).
  Future<void> retry() async {
    final auth = _msg?.kind == SyncKind.auth;
    _act();
    if (auth) {
      try {
        await api.tokenProvider.token(interactive: true);
      } catch (_) {
        _msg = const SyncLine(SyncKind.auth, 'Отказ: нужен вход в Google');
        return _notify();
      }
    }
    await _send();
  }

  /// R-FIN-3…10: snapshot → validate → save. Failure unlocks with the same session_id.
  Future<void> _send() async {
    if (_phase != Phase.ready || _readonly != null || _session.sending || _session.sessionId.isEmpty) return;
    _pendingRetry = false;
    _resetTimer(); // R-TMR-5: finishing
    final snap = _session.withSending(true);
    _session = snap;
    _msg = const SyncLine(SyncKind.sending, 'Отправляем…');
    _notify();
    await flushDraft();
    final cardio = snap.cardio != null;
    final payload = cardio ? cardioPayload(snap) : sessionPayload(snap);
    final code = cardio ? validateCardioPayload(payload) : validateSessionPayload(payload); // R-FIN-10
    SyncLine? fail;
    if (code != null) {
      fail = SyncLine(SyncKind.rejected, 'Отказ: ${rejectReason(code)}');
    } else {
      try {
        await (cardio ? api.saveCardio(payload) : api.saveSession(payload)); // duplicate = success (R-FIN-4)
      } on ApiOffline {
        fail = const SyncLine(SyncKind.offline, 'Нет сети — не отправлено');
      } on ApiAuthRequired {
        fail = const SyncLine(SyncKind.auth, 'Отказ: нужен вход в Google');
      } catch (e) {
        fail = SyncLine(SyncKind.rejected, 'Отказ: ${_reason(e)}');
      }
    }
    // R-FIN-4: the answer for a session that is no longer open is ignored.
    if (_disposed || _session.sessionId != snap.sessionId || !_session.sending) return;
    if (fail != null) {
      _session = _session.withSending(false);
      _msg = fail;
      _pendingRetry = fail.kind == SyncKind.offline; // R-FIN-8: validation/server rejects do not heal by retry
      _armRetry();
      await flushDraft();
      return _notify();
    }
    await _clearDraft();
    haptics.success();
    final fact = _asFact(snap);
    final (plan, week, day) = (_plan.name, _week, _day);
    _progress = {..._progress, day: fact};
    _readonly = fact;
    _session = _form;
    _justSent = true;
    _msg = const SyncLine(SyncKind.sent, 'Отправлено в таблицу ✓');
    _notify();
    try {
      final p = await api.getProgress(plan, week);
      if (_disposed || (_plan.name, _week, _day) != (plan, week, day) || !_justSent) return;
      _progress = {...p, if (!p.containsKey(day)) day: fact};
      _readonly = _progress[day];
      _justSent = false;
      _notify();
    } catch (_) {
      // R-FIN-3: keep the snapshot; the fact is reread on the next week change.
    }
  }

  /// R-RO-4 «Начать заново» → D-RESTART → fresh form; session_id is created on the first edit.
  Future<void> restart() async {
    if (_readonly == null) return;
    _act();
    if (!await confirm(Confirm.restart)) return;
    _resetTimer();
    _readonly = null;
    _justSent = false;
    _session = _form;
    _notify();
  }

  // ---- lifecycle ----

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      if (_pendingRetry) unawaited(_send()); // R-FIN-8 auto retry on return to the app
    } else {
      _retryTimer?.cancel();
      unawaited(flushDraft());
    }
  }

  /// Writes the pending draft now (R-DRAFT-2); errors are ignored.
  Future<void> flushDraft() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (_readonly != null || _session.sessionId.isEmpty) return;
    try {
      await store.saveDraft(_session, timer: _timer);
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    _retryTimer?.cancel();
    unawaited(_networkSub?.cancel());
    super.dispose();
  }

  // ---- helpers ----

  /// R-FIN-8: no connectivity package — while offline and on screen, retry every [retryEvery];
  /// a failed retry re-arms it. Any user action that clears [_pendingRetry] makes it a no-op.
  void _armRetry() {
    _retryTimer?.cancel();
    if (!_pendingRetry || !_foreground) return;
    _retryTimer = Timer(retryEvery, () {
      if (_pendingRetry && _foreground && !_disposed) unawaited(_send());
    });
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDelay, flushDraft);
  }

  Future<void> _clearDraft() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    try {
      await store.clearDraft();
    } catch (_) {}
  }

  /// R-SYNC-4: a message lives until the next user action (except «Отправляем…»).
  void _act() {
    if (_msg?.kind != SyncKind.sending) _msg = null;
  }

  void _loading(String status) {
    _loadStatus = status;
    _loadDone = false;
    _notify();
  }

  /// Success only: «Почти готово…», the bar runs to 100%, then the caller leaves S-LOADING.
  Future<void> _finishLoading() async {
    _loadStatus = 'Почти готово…';
    _loadDone = true;
    _notify();
    if (finishDelay > Duration.zero) await Future<void>.delayed(finishDelay);
  }

  void _setPhase(Phase p) {
    _phase = p;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// R-SEL-7: best-effort, errors are ignored.
  static void _bg(Future<void> f) => unawaited(f.catchError((_) {}));

  /// Sent snapshot shown read-only until the fact is reread (R-FIN-3, R-RO-1).
  static Session _asFact(Session s) => Session(
        sessionId: s.sessionId,
        plan: s.plan,
        week: s.week,
        day: s.day,
        editDate: s.date,
        feel: s.feel,
        cardio: s.cardio,
        exercises: [
          for (final e in s.exercises)
            if (e.sets.any(isRecorded))
              e.withSets([
                for (final st in e.sets.where(isRecorded))
                  SetEntry(
                    isWarmup: st.isWarmup,
                    reps: st.reps.isNotEmpty ? st.reps : st.planReps,
                    weight: st.weight,
                    rpe: st.rpe,
                    done: true,
                  ),
              ]),
        ],
      );
}
