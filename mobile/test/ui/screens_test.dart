import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/app/controller.dart';
import 'package:training_tracker/domain/session.dart';
import 'package:training_tracker/ui/screens/error_screen.dart';
import 'package:training_tracker/ui/screens/loading_screen.dart';
import 'package:training_tracker/ui/screens/no_plan_screen.dart';
import 'package:training_tracker/ui/screens/sign_in_screen.dart';

import 'harness.dart';

void main() {
  testWidgets('S-LOADING start (R-START-1): title, status of the real step, no step list', (tester) async {
    final r = await rig(prefs: {'plan_name': 'fullbody'}, start: false);
    final gate = Completer<void>();
    r.server.gate = gate.future;
    final started = r.c.start(); // bootstrap is in flight
    await pumpHost(tester, LoadingScreen(r.c));
    expect(find.text('Тренировки'), findsOneWidget);
    expect(find.text('Загружаю план…'), findsOneWidget);
    expect(find.text('Планы'), findsNothing);
    expect(r.c.loadDone, isFalse);
    await tester.pump(const Duration(seconds: 3));
    final fill = tester.getSize(find.byKey(const ValueKey('loading-fill')));
    expect(fill.height, greaterThan(0)); // the fill is drawn, not a zero-height box
    expect(fill.width, greaterThan(0.4 * 160));
    gate.complete();
    await started;
    expect(r.c.phase, Phase.ready);
  });

  testWidgets('S-LOADING plan switch (R-SEL-6): «Меняем план», status with the target plan', (tester) async {
    final r = await rig();
    final gate = Completer<void>();
    r.server.gate = gate.future;
    final switched = r.c.selectPlan('Восстановление');
    await pumpHost(tester, LoadingScreen(r.c));
    expect(find.text('Меняем план'), findsOneWidget);
    expect(find.text('Загружаю план «Восстановление»…'), findsOneWidget);
    gate.complete();
    await switched;
    expect(r.c.plan.name, 'Восстановление');
  });

  test('S-LOADING bar crawls towards ~90% while the request runs, never reaches 100%', () {
    final v = [for (final s in [0, 1, 3, 6, 10, 60]) crawlProgress(Duration(seconds: s))];
    for (var i = 1; i < v.length; i++) {
      expect(v[i], greaterThan(v[i - 1]));
    }
    expect(v[3], greaterThan(0.6)); // 6 s: most of the way
    expect(v.last, lessThan(0.91));
  });

  testWidgets('silent sign-in that hangs ends on S-ERROR «Нет сети» (R-START-5), not an endless loading', (tester) async {
    final r = await rig(start: false);
    r.tokens.gate = Completer<void>().future; // never completes
    final started = r.c.start();
    await tester.pump();
    expect(r.c.loadStatus, 'Вход в Google…');
    await tester.pump(const Duration(seconds: 31));
    await started;
    expect(r.c.phase, Phase.error);
    expect(r.c.startError, 'Нет сети');
  });

  testWidgets('S-ERROR network (R-START-5): reason, «Повторить» → bootstrap again', (tester) async {
    final server = Server()..fail['bootstrap'] = 'offline';
    final r = await rig(server: server);
    expect(r.c.phase, Phase.error);
    await pumpHost(tester, ErrorScreen(r.c));
    expect(find.text('Не загрузилось'), findsOneWidget);
    expect(find.text('Нет сети. Проверь подключение и повтори.'), findsOneWidget);
    expect(find.text('Черновик сохранён на устройстве'), findsNothing);
    server.fail.clear();
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(r.c.phase, Phase.ready);
  });

  testWidgets('S-ERROR rejected with a local draft (R-START-6)', (tester) async {
    final server = Server()..fail['bootstrap'] = 'busy';
    final r = await rig(server: server, start: false);
    await r.store.saveDraft(const Session(sessionId: 's1', plan: 'fullbody', week: 'Неделя 1', day: 'День 1'));
    await r.c.start();
    await pumpHost(tester, ErrorScreen(r.c));
    expect(find.text('Отказ: таблица занята.'), findsOneWidget);
    expect(find.text('Черновик сохранён на устройстве'), findsOneWidget);
  });

  testWidgets('«Нет плана» (R-START-10): hint about /new-plan, «Повторить»', (tester) async {
    final server = Server()..plans = [];
    final r = await rig(server: server);
    expect(r.c.phase, Phase.noPlan);
    await pumpHost(tester, NoPlanScreen(r.c));
    expect(find.text('Нет плана'), findsOneWidget);
    expect(find.textContaining('new-plan'), findsWidgets);
    server.plans = ['fullbody'];
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(r.c.phase, Phase.ready);
  });

  testWidgets('«Войти в Google» (R-START-11): interactive sign-in, then bootstrap', (tester) async {
    final r = await rig();
    await pumpHost(tester, SignInScreen(r.c));
    final before = r.server.calls.length;
    await tester.tap(find.widgetWithText(CupertinoButton, 'Войти в Google'));
    await tester.pumpAndSettle();
    expect(r.tokens.interactive, 1);
    expect(r.server.calls.skip(before), contains('bootstrap'));
  });

  for (final dark in [false, true]) {
    testWidgets('no overflow at 375 pt, text ×2${dark ? ', dark' : ''}', (tester) async {
      final server = Server()..fail['bootstrap'] = 'busy';
      final r = await rig(server: server, prefs: {'plan_name': 'Длинное название плана для проверки переноса'});
      final b = dark ? Brightness.dark : Brightness.light;
      for (final w in <Widget>[LoadingScreen(r.c), ErrorScreen(r.c), NoPlanScreen(r.c), SignInScreen(r.c)]) {
        await pumpHost(tester, w, textScale: 2, brightness: b);
        expect(tester.takeException(), isNull, reason: '${w.runtimeType}');
      }
    });
  }
}
