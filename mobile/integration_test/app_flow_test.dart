// Plan 7.2: the whole app on a device/simulator over the demo backend (no OAuth, no network).
// flutter test integration_test -d <simulator id>

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:training_tracker/app/controller.dart';
import 'package:training_tracker/main.dart';

/// Pumps frames until [f] is found (spinners never let pumpAndSettle finish).
Future<void> _until(WidgetTester tester, Finder f, {Duration timeout = const Duration(seconds: 10)}) async {
  final end = DateTime.now().add(timeout);
  while (f.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) throw TestFailure('not found: $f');
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await _until(tester, f);
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 400));
}

/// Scrolls the day feed to «Завершить тренировку» and taps it.
Future<void> _finish(WidgetTester tester) async {
  final f = find.text('Завершить тренировку');
  await tester.dragUntilVisible(f, find.byType(CustomScrollView), const Offset(0, -300));
  await _tap(tester, f);
}

Future<void> _start(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({}); // fresh device: opens «Неделя 3 · День 1» (done)
  await tester.pumpWidget(await buildApp(demo: true, notifier: _Silent()));
  await _until(tester, find.textContaining('Завершена 24.09'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('strength: day 2 → sets → rest → finish → read-only → restart', (tester) async {
    await _start(tester);
    expect(find.text('Начать заново'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel(RegExp(r'Сменить день или неделю$'))); // the title menu
    await _tap(tester, find.bySemanticsLabel(RegExp(r'^День 2')));
    await _until(tester, find.text('Румынская тяга'));
    await tester.enterText(find.byType(CupertinoTextField).first, '14'); // reps of the first set
    await tester.pump();
    await _tap(tester, find.bySemanticsLabel('Отметить подход 1').first);

    await _until(tester, find.text('Пропустить'));
    expect(find.text('Разминка плеч резинкой · подход 1'), findsOneWidget);
    await _tap(tester, find.text('Пропустить'));
    expect(find.text('Пропустить'), findsNothing);

    await _finish(tester);
    await _until(tester, find.text('Как прошла в целом?'));
    await _tap(tester, find.text('7'));
    await _tap(tester, find.text('Отправить'));

    await _until(tester, find.textContaining(RegExp(r'^Завершена \d\d\.\d\d · самочувствие 7$')));
    expect(find.byType(CupertinoTextField), findsNothing);
    await _tap(tester, find.bySemanticsLabel(RegExp(r'Сменить день или неделю$'))); // the title menu
    expect(find.bySemanticsLabel('День 2, завершён'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel(RegExp(r'Сменить день или неделю$'))); // close

    await _tap(tester, find.text('Начать заново'));
    await _until(tester, find.text('Начать тренировку заново?'));
    await _tap(tester, find.text('Начать заново').last); // the action sheet verb
    await _until(tester, find.byType(CupertinoTextField));
    expect(find.textContaining('Завершена'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('cardio: duration → finish → read-only', (tester) async {
    await _start(tester);
    await _tap(tester, find.bySemanticsLabel(RegExp(r'Сменить день или неделю$'))); // the title menu
    await _tap(tester, find.bySemanticsLabel(RegExp(r'^Кардио 1')));
    await _until(tester, find.text('Длительность, мин'));
    expect(find.text('45'), findsOneWidget); // from the plan
    await tester.enterText(find.byType(CupertinoTextField).first, '50');
    await tester.pump();

    await _finish(tester);
    await _until(tester, find.text('Как прошла в целом?'));
    await _tap(tester, find.text('6'));
    await _tap(tester, find.text('Отправить'));

    await _until(tester, find.textContaining(RegExp(r'^Завершена \d\d\.\d\d · самочувствие 6$')));
    expect(find.byType(CupertinoTextField), findsNothing);
    expect(find.textContaining('50'), findsWidgets);
    await tester.pump(const Duration(seconds: 1));
  });
}

/// No permission alert over the app during the run.
class _Silent implements RestNotifier {
  @override
  Future<void> schedule(DateTime at, String text) async {}
  @override
  Future<void> cancel() async {}
}
