import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:training_tracker/app/controller.dart';
import 'package:training_tracker/data/api.dart';
import 'package:training_tracker/data/auth.dart';
import 'package:training_tracker/data/local_store.dart';
import 'package:training_tracker/ui/day_screen.dart';
import 'package:training_tracker/ui/theme.dart';
import 'package:training_tracker/ui/widgets/rest_dock.dart';
import 'package:training_tracker/ui/widgets/set_row.dart';

import '../domain/fixtures.dart';

class _Tokens implements TokenProvider {
  @override
  Future<String> token({bool interactive = false}) async => 'tok';
}

class _Notifier implements RestNotifier {
  @override
  Future<void> schedule(DateTime at, String text) async {}
  @override
  Future<void> cancel() async {}
}

class _Haptics implements Haptics {
  @override
  void tap() {}
  @override
  void selection() {}
  @override
  void restEnd() {}
  @override
  void success() {}
}

/// Real ApiClient over MockClient + LocalStore over mock prefs; opens «Неделя 1 · День 1».
Future<AppController> _controller({Map<String, dynamic>? plan, Map<String, dynamic> progress = const {}}) async {
  SharedPreferences.setMockInitialValues({'last_week': 'Неделя 1', 'last_day': 'День 1'});
  final p = {...(plan ?? planJson), 'plan': 'fullbody'};
  final client = MockClient((req) async {
    final action = (jsonDecode(req.body) as Map)['action'];
    final Object result = switch (action) {
      'bootstrap' => {'plans': ['fullbody'], 'plan': p, 'prefs': {}, 'progress': progress},
      'getPlan' => p,
      'getProgress' => progress,
      _ => {'ok': true, 'written': 1},
    };
    return http.Response(jsonEncode({'ok': true, 'result': result}), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});
  });
  final c = AppController(
    api: ApiClient('https://x/exec', _Tokens(), client: client),
    store: await LocalStore.open(),
    confirm: (_) async => true,
    notifier: _Notifier(),
    haptics: _Haptics(),
    saveDelay: const Duration(milliseconds: 10),
  );
  await c.start();
  expect(c.phase, Phase.ready);
  return c;
}

Future<void> _pump(WidgetTester tester, AppController c, {double width = 393, double height = 852, double scale = 1}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = Size(width * 3, height * 3);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(CupertinoApp(theme: appTheme, home: DayScreen(c)));
  await tester.pump();
}

/// Lets the draft debounce and animations finish so no timer is left pending.
Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle(const Duration(milliseconds: 50));

/// Scrolls the feed until [f] is built and on screen (the list is lazy).
Future<void> _reveal(WidgetTester tester, Finder f) async {
  await tester.dragUntilVisible(f, find.byType(CustomScrollView), const Offset(0, -200));
  await tester.pump();
}

final _finish = find.text('Завершить тренировку');
final _menu = find.bySemanticsLabel(RegExp(r'Сменить день или неделю$'));

/// Opens (or closes) the week · day title menu.
Future<void> _toggleMenu(WidgetTester tester) async {
  await tester.tap(_menu);
  await _settle(tester);
}
const _hint = 'Отметь ✓ или введи повторы хотя бы в одном подходе';

Press _pressOf(WidgetTester tester, Finder f) =>
    tester.widget<Press>(find.ancestor(of: f, matching: find.byType(Press)).first);

/// Long values: ~40-char names, `12×90lbs`, a text weight, long week label, cardio day.
Map<String, dynamic> _longPlan() {
  Map<String, dynamic> set(bool warm, String reps, String weight) => {
        'is_warmup': warm,
        'rest': 180,
        'byWeek': {'Неделя 1': {'reps': reps, 'weight': weight}},
      };
  return {
    'weeks': ['Неделя 1', 'Неделя 16 (разгрузка)'],
    'days': [
      {
        'day_id': '1',
        'day_name': 'День 1',
        'exercises': [
          {
            'exercise_id': 'split',
            'name': 'Болгарские сплит-приседания с гантелями',
            'note': 'Длинная заметка тренера: отдых 2–3 минуты, RIR 2, заднюю ногу ставь на скамью, корпус чуть вперёд.',
            'sets': [set(true, '10', '12×90lbs'), set(false, '8–12', '12×90lbs'), set(false, '8–12', '12×90lbs')],
          },
          {
            'exercise_id': 'lat',
            'name': 'Тяга верхнего блока узким нейтральным хватом',
            'sets': [set(false, '10–12', 'тонкая резинка'), set(false, '10–12', '142.5')],
          },
        ],
      },
      {'day_id': '2', 'day_name': 'День 2', 'exercises': []},
      {'day_id': 'Кардио 1', 'day_name': 'Кардио 1', 'exercises': []},
    ],
  };
}

void main() {
  testWidgets('renders the day: header, title menu, cards, keyboards, disabled finish', (tester) async {
    final c = await _controller();
    await _pump(tester, c);

    expect(find.text('fullbody · 0 из 3 подходов'), findsOneWidget);
    expect(find.bySemanticsLabel('Неделя 1, День 1. Сменить день или неделю'), findsOneWidget);
    // R-SEL-1: days, then weeks, in one menu.
    await _toggleMenu(tester);
    expect(find.text('Кардио 1'), findsOneWidget);
    expect(find.text('Неделя 2'), findsOneWidget);
    await _toggleMenu(tester);
    expect(find.text('Рычажная тяга'), findsOneWidget);
    expect(find.text('Планка'), findsOneWidget);
    expect(find.text('0 из 2'), findsOneWidget);
    expect(find.text('RIR 2'), findsOneWidget); // coach note from the plan

    // R-SET-4 / decision 9: number pad for reps, numbers and punctuation for weight.
    final fields = tester.widgetList<CupertinoTextField>(find.byType(CupertinoTextField)).toList();
    final reps = fields.where((f) => f.placeholder == '8–12').first;
    final weight = fields.where((f) => f.placeholder == 'своё').first;
    expect(reps.keyboardType, TextInputType.number);
    expect(weight.keyboardType, const TextInputType.numberWithOptions(signed: true, decimal: true));

    // R-FIN-1: nothing recorded → disabled, with the hint.
    await _reveal(tester, _finish);
    expect(_pressOf(tester, _finish).onTap, isNull);
    expect(find.text(_hint), findsOneWidget);
    await _settle(tester);
  });

  testWidgets('«кг» only next to a numeric weight', (tester) async {
    final c = await _controller();
    await _pump(tester, c);
    // Рычажная тяга: 11, 30, 30 → three «кг»; Планка «тонк» → none.
    expect(find.text('кг'), findsNWidgets(3));
    expect(find.text('тонк'), findsOneWidget);
    await _settle(tester);
  });

  testWidgets('✓ shows the rest dock and enables finish; «Пропустить» hides it', (tester) async {
    final c = await _controller();
    await _pump(tester, c);

    await tester.tap(find.bySemanticsLabel('Отметить подход 1').first);
    await _settle(tester);
    expect(c.timer, isNotNull);
    expect(find.text('Пропустить'), findsOneWidget);
    expect(find.text('2:00'), findsOneWidget); // rest 120 s
    expect(find.text('Рычажная тяга · подход 1'), findsOneWidget);
    expect(find.text('1 из 2'), findsOneWidget);

    await tester.tap(find.text('Пропустить'));
    await _settle(tester);
    expect(c.timer, isNull);
    expect(find.text('Пропустить'), findsNothing);

    await _reveal(tester, _finish);
    expect(_pressOf(tester, _finish).onTap, isNotNull);
    expect(find.text(_hint), findsNothing);
  });

  testWidgets('✓ semantics: label is the action, value is the state', (tester) async {
    final c = await _controller();
    await _pump(tester, c);
    final check = find.bySemanticsLabel('Отметить подход 1').first;
    expect(tester.getSemantics(check), isSemantics(label: 'Отметить подход 1', value: 'не выполнен', isButton: true));

    await tester.tap(check);
    await _settle(tester);
    expect(tester.getSemantics(check), isSemantics(label: 'Отметить подход 1', value: 'выполнен'));
    c.timerDismiss();
    await _settle(tester);
  });

  testWidgets('tap on # turns the set into a warm-up and back', (tester) async {
    final c = await _controller();
    await _pump(tester, c);
    expect(find.byIcon(CupertinoIcons.flame_fill), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp(r'^Подход 1, отдых 120 с')));
    await _settle(tester);
    expect(c.session.exercises[0].sets[1].isWarmup, isTrue);
    expect(find.byIcon(CupertinoIcons.flame_fill), findsNWidgets(2));
    expect(c.timer, isNull); // R-SET-3: no timer

    await tester.tap(find.bySemanticsLabel(RegExp(r'^Разминка, отдых 120 с')));
    await _settle(tester);
    expect(find.byIcon(CupertinoIcons.flame_fill), findsOneWidget);
  });

  testWidgets('stepper adds and removes a set; «−» is disabled with one set', (tester) async {
    final c = await _controller();
    await _pump(tester, c);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Добавить подход').first);
    await _settle(tester);
    expect(c.session.exercises[0].sets, hasLength(4));
    expect(find.text('4'), findsOneWidget);

    await _reveal(tester, find.bySemanticsLabel('Убрать подход').first);
    await tester.tap(find.bySemanticsLabel('Убрать подход').first);
    await _settle(tester);
    expect(c.session.exercises[0].sets, hasLength(3));

    // Планка has a single set.
    final minus = tester.widgetList<Press>(find.byType(Press)).where((p) => p.label == 'Убрать подход').toList();
    expect(minus.last.onTap, isNull);
  });

  testWidgets('typing reps and a comma weight updates the session', (tester) async {
    final c = await _controller();
    await _pump(tester, c);
    final fields = find.byType(CupertinoTextField);
    await tester.enterText(fields.at(2), '1a0'); // reps of «Подход 1»
    await tester.enterText(fields.at(3), '32,5');
    await _settle(tester);
    expect(c.session.exercises[0].sets[1].reps, '10');
    expect(c.session.exercises[0].sets[1].weight, '32.5');
    await _reveal(tester, _finish);
    expect(_pressOf(tester, _finish).onTap, isNotNull);
  });

  testWidgets('read-only day: banner with «Начать заново», ✓ in the menu, no fields', (tester) async {
    final c = await _controller(progress: {
      'День 1': {
        'session_id': 's1',
        'date': '2026-09-26',
        'feel': 7,
        'sets': [
          {'exercise': 'Рычажная тяга', 'exercise_id': 'lever-row', 'set_index': 1, 'is_warmup': false, 'reps': '10', 'weight': '30', 'rpe': '8'},
        ],
      },
    });
    await _pump(tester, c);
    expect(c.readonly, isNotNull);
    expect(find.text('Завершена 26.09 · самочувствие 7'), findsOneWidget);
    expect(find.text('Начать заново'), findsOneWidget);
    await _toggleMenu(tester);
    expect(find.bySemanticsLabel('День 1, завершён'), findsOneWidget);
    await _toggleMenu(tester);
    expect(find.byType(CupertinoTextField), findsNothing);
    expect(find.text('1 рабочий'), findsOneWidget);
    expect(_finish, findsNothing);
    // Audit 2.14: the fact holds only done sets, so no ✓ column.
    expect(find.descendant(of: find.byType(SetRow), matching: find.byIcon(CupertinoIcons.checkmark_circle_fill)), findsNothing);

    await tester.tap(find.text('Начать заново'));
    await _settle(tester);
    expect(c.readonly, isNull);
    expect(find.byType(CupertinoTextField), findsWidgets);
  });

  testWidgets('empty day shows «Подходов нет» with a disabled finish', (tester) async {
    final c = await _controller(plan: _longPlan());
    await _pump(tester, c);
    await _toggleMenu(tester);
    await tester.tap(find.bySemanticsLabel('День 2'));
    await _settle(tester);
    expect(find.bySemanticsLabel('Неделя 1, День 2. Сменить день или неделю'), findsOneWidget);
    expect(find.text('Подходов нет'), findsOneWidget);
    expect(_pressOf(tester, _finish).onTap, isNull);
  });

  testWidgets('dark mode resolves dock and row tokens', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final c = await _controller();
    await _pump(tester, c);
    await tester.tap(find.bySemanticsLabel('Отметить подход 1').first);
    await _settle(tester);
    final skip = find.ancestor(of: find.text('Пропустить'), matching: find.byType(Container)).first;
    final deco = tester.widget<Container>(skip).decoration! as ShapeDecoration;
    expect(deco.color!.toARGB32(), 0xFF3A3A3C);
    c.timerDismiss();
    await _settle(tester);
  });

  group('design review 2026-09-27', () {
    TextStyle fieldStyle(WidgetTester tester, String text) => tester
        .widget<CupertinoTextField>(find.ancestor(of: find.text(text), matching: find.byType(CupertinoTextField)).first)
        .style!;
    BoxDecoration rowDeco(WidgetTester tester, String label) => tester
        .widget<AnimatedContainer>(
            find.descendant(of: find.bySemanticsLabel(label), matching: find.byType(AnimatedContainer)).first)
        .decoration! as BoxDecoration;

    testWidgets('plan weight is regular/secondary, an edited one semibold/label', (tester) async {
      final c = await _controller();
      await _pump(tester, c);
      final secondary = AppColors.secondaryLabel.color.toARGB32();
      expect(c.weightFromPlan(0, 1), isTrue);
      expect(fieldStyle(tester, '11').fontWeight, FontWeight.w400);
      expect(fieldStyle(tester, '11').color!.toARGB32(), secondary);

      c.editSet(0, 0, weight: '12.5');
      await tester.pump();
      expect(c.weightFromPlan(0, 0), isFalse);
      expect(fieldStyle(tester, '12.5').fontWeight, FontWeight.w600);
      expect(fieldStyle(tester, '12.5').color!.toARGB32(), AppColors.label.color.toARGB32());

      // «+» copies the last working set: still the plan's weight.
      c.addSet(0);
      await tester.pump();
      expect(c.weightFromPlan(0, 3), isTrue);
      await _settle(tester);
    });

    testWidgets('one tinted next row per screen; chip, day progress and «Дальше»', (tester) async {
      final c = await _controller();
      await _pump(tester, c);
      expect(find.text('fullbody · 0 из 3 подходов'), findsOneWidget);
      // R-SET-1: the first working set without ✓ of the day; the warm-up and Планка are not tinted.
      final next = find.bySemanticsLabel(RegExp(r', следующий$'));
      expect(next, findsOneWidget);
      expect(rowDeco(tester, 'Подход 1, следующий').color!.toARGB32(), AppColors.focusNext.color.toARGB32());

      await tester.tap(find.bySemanticsLabel('Отметить подход 1').first);
      await _settle(tester);
      expect(rowDeco(tester, 'Подход 1, выполнен').color, isNull);
      expect(find.bySemanticsLabel('Подход 2, следующий'), findsOneWidget);
      expect(next, findsOneWidget);
      expect(find.text('1 из 2'), findsOneWidget);
      expect(find.text('fullbody · 1 из 3 подходов'), findsOneWidget);
      // Next pending set: the warm-up of the same exercise, so no exercise name.
      expect(find.text('Дальше: разминка · 10×11 кг', findRichText: true), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Отметить подход 2').first);
      await _settle(tester);
      expect(find.text('2 из 2'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.checkmark_circle_fill), findsWidgets);
      expect(find.text('Дальше: разминка · 10×11 кг', findRichText: true), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Отметить разминку').first);
      await _settle(tester);
      expect(find.text('Дальше: Планка · подход 1 · 30×тонк', findRichText: true), findsOneWidget);
      c.timerDismiss();
      await _settle(tester);
    });

    testWidgets('top is clear over the feed start and gets the blurred bar once scrolled', (tester) async {
      final c = await _controller();
      await _pump(tester, c);
      expect(tester.widget<BackdropFilter>(find.byType(BackdropFilter)).enabled, isFalse);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await _settle(tester);
      expect(tester.widget<BackdropFilter>(find.byType(BackdropFilter)).enabled, isTrue);
    });

    testWidgets('Increase Contrast: the scrolled top is opaque, without the blur', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final c = await _controller();
      await _pump(tester, c);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await _settle(tester);
      expect(tester.widget<BackdropFilter>(find.byType(BackdropFilter)).enabled, isFalse);
    });

    testWidgets('warm-up done, working sets not: chip «0 из 2 + разм. ✓»', (tester) async {
      final c = await _controller();
      await _pump(tester, c);
      await tester.tap(find.bySemanticsLabel('Отметить разминку').first);
      await _settle(tester);
      expect(find.text('0 из 2 + разм. ✓'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Выполнено 0 из 2 рабочих, разминка выполнена')), findsOneWidget);
      c.timerDismiss();
      await _settle(tester);
    });

    testWidgets('dark: ✓ chip on doneBackground', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final c = await _controller();
      await _pump(tester, c);

      c.toggleDone(1, 0); // Планка: its only working set
      c.timerDismiss();
      await _settle(tester);
      final chip = find.ancestor(of: find.text('1 из 1'), matching: find.byType(Container)).first;
      final chipDeco = tester.widget<Container>(chip).decoration! as ShapeDecoration;
      expect(chipDeco.color!.toARGB32(), 0xFF0F2A16);
    });
  });

  testWidgets('keyboard up: bar «↑ ↓ Готово» moves between fields, the dock is one line', (tester) async {
    final c = await _controller();
    await _pump(tester, c);
    await tester.tap(find.bySemanticsLabel('Отметить подход 1').first);
    await _settle(tester);
    expect(find.text('−15'), findsOneWidget);

    await tester.tap(find.byType(CupertinoTextField).at(2)); // reps of «Подход 1»
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
    await _settle(tester);
    final focused = find.byType(EditableText).at(2);
    expect(tester.widget<EditableText>(focused).focusNode.hasFocus, isTrue);
    expect(find.text('Пропустить'), findsOneWidget);
    expect(find.text('−15'), findsNothing);
    expect(tester.getSize(find.byType(RestDock)).height, lessThan(AppTouch.dock + 16)); // one line

    await tester.tap(find.bySemanticsLabel('Следующее поле'));
    await _settle(tester);
    expect(tester.widget<EditableText>(find.byType(EditableText).at(3)).focusNode.hasFocus, isTrue); // weight

    await tester.tap(find.bySemanticsLabel('Предыдущее поле'));
    await _settle(tester);
    expect(tester.widget<EditableText>(focused).focusNode.hasFocus, isTrue);

    await tester.tap(find.text('Готово'));
    tester.view.resetViewInsets();
    await _settle(tester);
    expect(tester.widget<EditableText>(focused).focusNode.hasFocus, isFalse);
    expect(find.text('Готово'), findsNothing);
    expect(find.text('−15'), findsOneWidget);
    c.timerDismiss();
    await _settle(tester);
  });

  for (final width in [375.0, 393.0]) {
    for (final scale in [1.0, 2.0, 3.1]) {
      testWidgets('no overflow: long values, width $width, text ×$scale', (tester) async {
        final c = await _controller(plan: _longPlan());
        await _pump(tester, c, width: width, height: 812, scale: scale);
        expect(tester.takeException(), isNull);

        // Dock on top of long rows.
        final check = find.bySemanticsLabel('Отметить подход 1').first;
        await _reveal(tester, check);
        await tester.tap(check);
        await _settle(tester);
        expect(c.timer, isNotNull);
        expect(tester.takeException(), isNull);

        // Walk the whole feed so every card is laid out.
        for (var i = 0; i < 12; i++) {
          await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
          await tester.pump();
          expect(tester.takeException(), isNull);
        }

        // Paused and over-rest dock variants.
        c.timerTogglePause();
        await tester.pump();
        expect(find.text('Пауза — нажми на время'), findsOneWidget);
        c.timerTogglePause();
        c.timerAdjust(-600);
        await tester.pump();
        expect(find.text('Готово'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _settle(tester);
      });
    }
  }
}

