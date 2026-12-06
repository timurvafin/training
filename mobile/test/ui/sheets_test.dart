import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:training_tracker/ui/sheets/finish_sheet.dart';
import 'package:training_tracker/ui/sheets/settings_sheet.dart';

import 'harness.dart';

bool isChecked(WidgetTester tester, String label) =>
    isSemantics(isChecked: true).matches(tester.getSemantics(find.bySemanticsLabel(label)), {});

void main() {
  setUp(() => PackageInfo.setMockInitialValues(
      appName: 'x', packageName: 'x', version: '1.0.0', buildNumber: '12', buildSignature: '', installerStore: null));

  group('SH-FINISH', () {
    testWidgets('«Отправить» inactive without a score; score → setFeel; send', (tester) async {
      final r = await rig();
      r.c.toggleDone(0, 1);
      await pumpHost(tester, opener((ctx) => showFinishSheet(ctx, r.c)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Как прошла в целом?'), findsOneWidget);
      expect(find.text('1 — Легко'), findsOneWidget);
      expect(find.text('10 — На пределе'), findsOneWidget);
      expect(find.textContaining('закроется для правки'), findsOneWidget);

      await tester.tap(find.text('Отправить'));
      await tester.pumpAndSettle();
      expect(find.text('Как прошла в целом?'), findsOneWidget); // inactive

      await tester.tap(find.text('7'));
      await tester.pump();
      expect(r.c.session.feel, 7);
      expect(r.haptics.log, contains('selection'));
      expect(isChecked(tester, 'Самочувствие 7'), isTrue);
      expect(isChecked(tester, 'Самочувствие 3'), isFalse);

      await tester.tap(find.text('Отправить'));
      await tester.pumpAndSettle();
      expect(find.text('Как прошла в целом?'), findsNothing);
      expect(r.server.saved.single['feel'], '7');
    });

    testWidgets('«Отмена» and swipe down cancel; the score stays preselected (R-FIN-2)', (tester) async {
      final r = await rig();
      r.c.toggleDone(0, 1);
      await pumpHost(tester, opener((ctx) => showFinishSheet(ctx, r.c)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('4'));
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(find.text('Как прошла в целом?'), findsNothing);
      expect(r.server.saved, isEmpty);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(isChecked(tester, 'Самочувствие 4'), isTrue);
      await tester.drag(find.text('Отмена'), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.text('Как прошла в целом?'), findsNothing);
      expect(r.server.saved, isEmpty);
      await tester.pump(const Duration(seconds: 1)); // draft debounce
    });

    testWidgets('pulling the body down closes the sheet (R-FIN-2, HIG sheets)', (tester) async {
      final r = await rig();
      r.c.toggleDone(0, 1);
      await pumpHost(tester, opener((ctx) => showFinishSheet(ctx, r.c)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Как прошла в целом?'), const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(find.text('Как прошла в целом?'), findsOneWidget); // short pull snaps back
      await tester.drag(find.text('Как прошла в целом?'), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.text('Как прошла в целом?'), findsNothing);
      expect(r.server.saved, isEmpty);
      await tester.pump(const Duration(seconds: 1)); // draft debounce
    });

    testWidgets('cardio uses the same sheet (R-CRD-2)', (tester) async {
      final r = await rig(prefs: {'last_week': 'Неделя 1', 'last_day': 'Кардио 1'});
      expect(r.c.session.cardio, isNotNull);
      await pumpHost(tester, opener((ctx) => showFinishSheet(ctx, r.c)));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('6'));
      await tester.pump();
      await tester.tap(find.text('Отправить'));
      await tester.pumpAndSettle();
      expect(r.server.calls, contains('saveCardio'));
      expect(r.server.saved.single['feel'], '6');
    });
  });

  group('SH-SETTINGS', () {
    Future<Rig> open(WidgetTester tester, {bool denied = false, double textScale = 1, Brightness b = Brightness.light}) async {
      final r = await rig();
      r.notifier.isDenied = denied;
      await pumpHost(tester, opener((ctx) => showSettingsSheet(ctx, r.c)), textScale: textScale, brightness: b);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return r;
    }

    CupertinoButton save(WidgetTester tester) =>
        tester.widget(find.ancestor(of: find.text('Сохранить'), matching: find.byType(CupertinoButton)));

    testWidgets('plan is applied only by «Сохранить» (R-SET-UI-1, R-SEL-6)', (tester) async {
      final r = await open(tester);
      expect(find.text('fullbody'), findsOneWidget);
      expect(save(tester).onPressed, isNull);
      await tester.tap(find.text('Восстановление'));
      await tester.pump();
      expect(save(tester).onPressed, isNotNull);
      expect(r.c.plan.name, 'fullbody');
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(r.c.plan.name, 'Восстановление');
      expect(r.store.planName, 'Восстановление');
    });

    testWidgets('«Отмена» drops the picked plan', (tester) async {
      final r = await open(tester);
      await tester.tap(find.text('Восстановление'));
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(find.text('Настройки'), findsNothing);
      expect(r.c.plan.name, 'fullbody');
    });

    testWidgets('rest signal switch applies at once; build line', (tester) async {
      final r = await open(tester);
      expect(r.c.muted, isFalse);
      await tester.tap(find.byType(CupertinoSwitch));
      await tester.pump();
      expect(r.c.muted, isTrue);
      expect(r.store.muted, isTrue);
      await tester.tap(find.text('Сигнал окончания отдыха'));
      await tester.pump();
      expect(r.c.muted, isFalse);
      expect(find.textContaining('Версия 1.0.0 (12)'), findsOneWidget);
      expect(find.textContaining('Google Sheets'), findsNothing); // R-SET-UI-2
    });

    testWidgets('notifications denied → row opens iOS Settings (R-TMR-7)', (tester) async {
      final r = await open(tester, denied: true);
      await tester.ensureVisible(find.text('Уведомления выключены — открыть Настройки'));
      await tester.tap(find.text('Уведомления выключены — открыть Настройки'));
      expect(r.notifier.opened, 1);
    });

    testWidgets('no notification row when allowed', (tester) async {
      await open(tester);
      expect(find.textContaining('Уведомления выключены'), findsNothing);
    });

    testWidgets('grabber toggles medium ↔ large', (tester) async {
      await open(tester);
      final h = tester.getSize(find.byType(AnimatedContainer)).height;
      await tester.tap(find.bySemanticsLabel('Развернуть'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(AnimatedContainer)).height, greaterThan(h));
    });
  });

  for (final dark in [false, true]) {
    testWidgets('no overflow at 375 pt, text ×2${dark ? ', dark' : ''}', (tester) async {
      final b = dark ? Brightness.dark : Brightness.light;
      final r = await rig();
      r.c.toggleDone(0, 1);
      r.notifier.isDenied = true;
      await pumpHost(tester, opener((ctx) => showFinishSheet(ctx, r.c)), textScale: 2, brightness: b);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();

      await pumpHost(tester, opener((ctx) => showSettingsSheet(ctx, r.c)), textScale: 2, brightness: b);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.bySemanticsLabel('Развернуть'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 1));
    });
  }

  // XL Dynamic Type (app-vs-prototype.md): actions stay on screen and on one line.
  for (final (w, scale) in [(375.0, 2.0), (375.0, 3.1), (393.0, 2.0), (393.0, 3.1)]) {
    testWidgets('XL: finish actions visible without scrolling, settings buttons on one line ($w pt, ×$scale)',
        (tester) async {
      final r = await rig();
      r.c.toggleDone(0, 1);
      final screen = Offset.zero & Size(w, 812);
      bool onScreen(String t) {
        final rect = tester.getRect(find.text(t));
        return screen.contains(rect.topLeft) && screen.contains(rect.bottomRight - const Offset(0.01, 0.01));
      }

      await pumpHost(tester, opener((ctx) => showFinishSheet(ctx, r.c)), width: w, textScale: scale);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(onScreen('Отмена'), isTrue);
      expect(onScreen('Отправить'), isTrue);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();

      await pumpHost(tester, opener((ctx) => showSettingsSheet(ctx, r.c)), width: w, textScale: scale);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final cancel = tester.getRect(find.text('Отмена')), save = tester.getRect(find.text('Сохранить'));
      expect(onScreen('Отмена') && onScreen('Сохранить'), isTrue);
      expect(cancel.center.dy, moreOrLessEquals(save.center.dy, epsilon: 1)); // one line
      expect(cancel.right, lessThanOrEqualTo(save.left));
      expect(save.right, greaterThan(w * 0.8)); // «Сохранить» at the trailing edge, not wrapped to the left
      expect(tester.getRect(find.text('Настройки').last).top, greaterThanOrEqualTo(cancel.bottom)); // title below
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
