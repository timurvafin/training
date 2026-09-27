// Walks the demo app through the key screens and prints `SHOT:<name>`, then holds the frame
// so the host can take `xcrun simctl io <id> screenshot` (see README «Демо-режим»).
// No `_test` suffix: `flutter test integration_test` skips it (it only pauses).

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:training_tracker/app/controller.dart';
import 'package:training_tracker/main.dart';

const _prefix = String.fromEnvironment('SHOT_PREFIX');

Future<void> _until(WidgetTester tester, Finder f) async {
  final end = DateTime.now().add(const Duration(seconds: 10));
  while (f.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) throw TestFailure('not found: $f');
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await _until(tester, f);
  await tester.tap(f);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump();
  // ignore: avoid_print
  print('SHOT:$_prefix$name');
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 3)));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('screenshots', (tester) async {
    await (await SharedPreferences.getInstance()).clear();
    await tester.pumpWidget(await buildApp(demo: true, notifier: _Silent()));
    await _until(tester, find.textContaining('Завершена 24.09'));
    await _shot(tester, '07-readonly');

    await _tap(tester, find.bySemanticsLabel(RegExp(r'^День 2')));
    await _shot(tester, '01-day');

    await _tap(tester, find.bySemanticsLabel('Подход 1 выполнен').first);
    await _shot(tester, '02-timer');
    await _tap(tester, find.text('Пропустить'));

    final finish = find.text('Завершить тренировку');
    await tester.dragUntilVisible(finish, find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    await _shot(tester, '01c-day-end');
    await _tap(tester, finish);
    await _tap(tester, find.text('7'));
    await _shot(tester, '05-finish');
    await _tap(tester, find.text('Отмена'));

    await _tap(tester, find.bySemanticsLabel('Настройки').first);
    await _shot(tester, '13-settings');
    await _tap(tester, find.text('Отмена'));

    await _tap(tester, find.bySemanticsLabel(RegExp(r'^Кардио 1')));
    await _tap(tester, find.text('Сбросить прогресс')); // D-GUARD for the day-2 draft
    await _until(tester, find.text('Длительность, мин'));
    await _shot(tester, '10-cardio');

    await _tap(tester, find.bySemanticsLabel('Неделя: Неделя 3, план fullbody. Сменить неделю'));
    await _shot(tester, '08-week-menu');
    await _tap(tester, find.text('Неделя 2'));
    await _until(tester, find.textContaining('Завершена 22.09'));
    await _shot(tester, '11b-readonly-cardio');
    expect(find.byType(CupertinoTextField), findsNothing);
  });
}

/// No permission alert over the app during the run.
class _Silent implements RestNotifier {
  @override
  Future<void> schedule(DateTime at, String text) async {}
  @override
  Future<void> cancel() async {}
}
