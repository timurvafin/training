import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/app/controller.dart';
import 'package:training_tracker/ui/cardio_form.dart';

import '../domain/fixtures.dart';
import 'harness.dart';

const _cardioPrefs = {'last_week': 'Неделя 1', 'last_day': 'Кардио 1'};

/// The fixture plan with a coach note on the cardio day.
Server _server() {
  final days = [...(planJson['days'] as List)];
  final cardio = Map<String, dynamic>.of(days[1] as Map<String, dynamic>);
  cardio['exercises'] = [
    {...(cardio['exercises'] as List).first as Map<String, dynamic>, 'note': 'Зона 2: можно говорить фразами. Пульс ~120–130.'},
  ];
  days[1] = cardio;
  return Server()..plan = {...planJson, 'days': days};
}

Widget _page(AppController c) => CupertinoPageScaffold(
      child: SafeArea(
        child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: CardioForm(controller: c)),
      ),
    );

void main() {
  testWidgets('R-CRD-1: fields prefilled from the plan; digits only; edits reach the session', (tester) async {
    final r = await rig(server: _server(), prefs: _cardioPrefs);
    await pumpHost(tester, _page(r.c));
    expect(find.text('Кардио 1'), findsOneWidget);
    expect(find.text('Ходьба с уклоном'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);
    expect(find.text('Длительность, мин'), findsOneWidget);

    await tester.enterText(find.byType(CupertinoTextField).last, '12a8');
    expect(r.c.session.cardio!.hr, '128');
    await tester.enterText(find.byType(CupertinoTextField).first, '');
    await tester.pump();
    expect(r.c.session.cardio!.duration, '');
    expect(r.c.sync.kind, SyncKind.hint); // «Укажи длительность»
    await tester.pump(const Duration(seconds: 1)); // draft debounce
  });

  testWidgets('kind and RPE are pull-down menus with the current item checked', (tester) async {
    final r = await rig(server: _server(), prefs: _cardioPrefs);
    await pumpHost(tester, _page(r.c));
    await tester.tap(find.bySemanticsLabel('Вид: Ходьба с уклоном'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Эллипс'));
    await tester.pumpAndSettle();
    expect(r.c.session.cardio!.type, 'Эллипс');

    await tester.tap(find.bySemanticsLabel('RPE: не указано'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9'));
    await tester.pumpAndSettle();
    expect(r.c.session.cardio!.rpe, '9');
    expect(find.bySemanticsLabel('RPE: 9, тяжело'), findsOneWidget);
    expect(r.haptics.log.where((e) => e == 'selection'), hasLength(2));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('coach note is one line and expands on tap', (tester) async {
    final r = await rig(server: _server(), prefs: _cardioPrefs);
    await pumpHost(tester, _page(r.c));
    Text note() => tester.widget(find.textContaining('Зона 2'));
    expect(note().maxLines, 1);
    await tester.tap(find.textContaining('Зона 2'));
    await tester.pump();
    expect(note().maxLines, isNull);
  });

  testWidgets('R-RO-3: read-only shows the recorded kind even outside the three', (tester) async {
    final server = _server()
      ..fact['Неделя 1'] = {
        'Кардио 1': {
          'cardio': true, 'session_id': 'x', 'date': '2026-09-26', 'feel': 7, //
          'type': 'Беговая дорожка', 'duration': '40', 'hr': '', 'rpe': '7',
        },
      };
    final r = await rig(server: server, prefs: _cardioPrefs);
    expect(r.c.readonly, isNotNull);
    await pumpHost(tester, _page(r.c));
    expect(find.text('Беговая дорожка'), findsOneWidget);
    expect(find.text('40 мин'), findsOneWidget);
    expect(find.text('—'), findsOneWidget); // no HR
    expect(find.bySemanticsLabel('RPE: 7'), findsOneWidget);
    expect(find.byType(CupertinoTextField), findsNothing);
  });

  testWidgets('R-CRD-4: no duration this week → nothing (the day screen shows S-EMPTY)', (tester) async {
    final r = await rig(server: _server(), prefs: {'last_day': 'Кардио 1'}); // Неделя 2 has no cardio cell
    expect(r.c.nothingPlanned, isTrue);
    await pumpHost(tester, _page(r.c));
    expect(find.text('Кардио 1'), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('no overflow at 375 pt, text ×2${dark ? ', dark' : ''}', (tester) async {
      final b = dark ? Brightness.dark : Brightness.light;
      final r = await rig(server: _server(), prefs: _cardioPrefs);
      await pumpHost(tester, _page(r.c), textScale: 2, brightness: b);
      expect(tester.takeException(), isNull);
      await tester.tap(find.textContaining('Зона 2'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  for (final (w, scale) in [(375.0, 2.0), (375.0, 3.1), (393.0, 2.0), (393.0, 3.1)]) {
    testWidgets('XL: kind «Ходьба с уклоном» is not truncated ($w pt, ×$scale)', (tester) async {
      final r = await rig(server: _server(), prefs: _cardioPrefs);
      await pumpHost(tester, _page(r.c), width: w, textScale: scale);
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text('Ходьба с уклоном'));
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      final p = tester.renderObject<RenderParagraph>(find.text('Ходьба с уклоном'));
      expect(p.didExceedMaxLines, isFalse);
      // All glyphs laid out inside the paragraph box.
      final end = p.getOffsetForCaret(const TextPosition(offset: 'Ходьба с уклоном'.length), Rect.zero);
      expect(end.dy, lessThan(p.size.height));
      expect(tester.getRect(find.text('Ходьба с уклоном')).right, lessThanOrEqualTo(w));
    });
  }
}
