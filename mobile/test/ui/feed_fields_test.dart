import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:training_tracker/app/controller.dart';
import 'package:training_tracker/data/demo_backend.dart';
import 'package:training_tracker/data/local_store.dart';
import 'package:training_tracker/ui/day_screen.dart';
import 'package:training_tracker/ui/theme.dart';

import 'harness.dart';

void main() {
  // Found on the simulator: a field's text Scrollable restored the feed's PageStorage offset
  // (same PageStorageKey path) and the weight «60» showed as «)» after scrolling.
  testWidgets('fields rebuilt while the feed scrolls keep their text in view', (tester) async {
    SharedPreferences.setMockInitialValues({'last_week': 'Неделя 3', 'last_day': 'День 2'});
    final c = AppController(
        api: demoApi(), store: await LocalStore.open(), confirm: (_) async => true, notifier: FakeNotifier(), haptics: FakeHaptics());
    await tester.runAsync(c.start);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(CupertinoApp(theme: appTheme, home: DayScreen(c)));
    await tester.dragUntilVisible(find.text('Завершить тренировку'), find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pump();
    final offsets = [for (final s in tester.stateList<EditableTextState>(find.byType(EditableText))) s.renderEditable.offset.pixels];
    expect(offsets, isNotEmpty);
    expect(offsets, everyElement(0.0));
  });
}
