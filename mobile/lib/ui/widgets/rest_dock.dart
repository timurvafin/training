// O-TIMER: rest dock (R-TMR-1…5, R-TMR-9). Dynamic Type is capped at 1.6× (tokens §2).
// [RestDock.compact] — one line (time + «Пропустить»/«Готово») while the keyboard is up.

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../../domain/format.dart';
import '../../domain/rest.dart';
import '../theme.dart';
import 'set_row.dart';

String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// Countdown `2:29` (ceil) or over-rest `+0:04` (R-TMR-3).
String timerText(Duration left) => left > Duration.zero
    ? _mmss((left.inMilliseconds / 1000).ceil())
    : '+${_mmss((-left).inSeconds)}';

/// «подход 2 · 8×80 кг» / «Румынская тяга · разминка · 10×40 кг» for [AppController.nextSet]
/// (review 2026-09-27); the exercise name is left out when it is the timer's own exercise.
String? nextLine(AppController c) {
  final n = c.nextSet;
  final t = c.timer;
  if (n == null || t == null) return null;
  final ex = c.session.exercises[n.ei];
  final s = ex.sets[n.si];
  final num = ex.numberOf(n.si);
  final reps = s.reps.isNotEmpty ? s.reps : s.planReps;
  final w = s.weight.isEmpty ? '' : (isNumericWeight(s.weight) ? '${s.weight} кг' : s.weight);
  return [
    if (n.ei != t.exerciseIndex) ex.name,
    num == null ? 'разминка' : 'подход $num',
    w.isEmpty ? '$reps повт' : '$reps×$w',
  ].join(' · ');
}

class RestDock extends StatelessWidget {
  const RestDock({super.key, required this.controller, this.compact = false});
  final AppController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = controller.timer;
    if (t == null) return const SizedBox.shrink();
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(textScaler: AppText.dockScaler(context)),
      // Top bar ≤ 45 % + dock ≤ 50 %: the feed never collapses on AX sizes.
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * 0.5),
        child: Builder(builder: (context) => _dock(context, t, mq.padding.bottom)),
      ),
    );
  }

  Widget _dock(BuildContext context, RestTimer t, double safeBottom) {
    final c = controller;
    final left = t.left(c.now());
    final over = c.overrest;
    final paused = t.paused;
    final light = CupertinoTheme.brightnessOf(context) == Brightness.light;
    final accent = col(context, AppColors.accent);
    final timeColor = col(context, over ? AppColors.warning : (paused ? AppColors.secondaryLabel : AppColors.accent));
    final barColor = col(context, over ? AppColors.overrestBar : (paused ? AppColors.secondaryLabel : AppColors.accent));
    final total = t.total.inMilliseconds;
    final frac = over ? 1.0 : (total <= 0 ? 0.0 : (left.inMilliseconds / total).clamp(0.0, 1.0));
    final large = MediaQuery.textScalerOf(context).scale(17) / 17 > 1.25;

    // «Румынская тяга · подход 1» / «· разминка».
    final ex = t.exerciseIndex < c.session.exercises.length ? c.session.exercises[t.exerciseIndex] : null;
    final valid = ex != null && t.setIndex < ex.sets.length;
    final n = valid ? ex.numberOf(t.setIndex) : null;
    final what = !valid ? '' : (n == null ? ' · разминка' : ' · подход $n');

    final time = Text(timerText(left), style: AppText.timerDisplay.copyWith(color: timeColor, height: 1));
    final timeBox = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.dock, minWidth: 140),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (paused) ...[Icon(CupertinoIcons.play_fill, size: 24, color: timeColor), const SizedBox(width: AppSpace.s2)],
        time,
      ]),
    );

    Widget button(String text, VoidCallback onTap, {IconData? icon, String? label, bool filled = false}) {
      final fg = col(context, filled ? AppColors.onAccent : AppColors.accent);
      return Press(
        onTap: onTap,
        label: label ?? text,
        minSize: const Size(AppTouch.dock, AppTouch.dock),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTouch.dock),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s3),
          decoration: ShapeDecoration(
            color: filled ? accent : col(context, AppColors.dockButton),
            shape: const StadiumBorder(),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: AppTouch.iconSm, color: fg), const SizedBox(width: AppSpace.s1)],
              Text(text, maxLines: 1, style: AppText.headline.copyWith(color: fg)),
            ]),
          ),
        ),
      );
    }

    const gap = SizedBox(width: AppSpace.s3);
    final Widget buttons;
    if (over) {
      buttons = SizedBox(width: double.infinity, child: button('Готово', c.timerDismiss, filled: true));
    } else {
      final minus = button('−15', () => c.timerAdjust(-15), label: 'Минус 15 секунд');
      final plus = button('+15', () => c.timerAdjust(15), label: 'Плюс 15 секунд');
      final skip = button('Пропустить', c.timerDismiss, icon: CupertinoIcons.forward_end_fill);
      buttons = large
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [Expanded(child: minus), gap, Expanded(child: plus)]),
              const SizedBox(height: AppSpace.s3),
              skip,
            ])
          : Row(children: [
              Expanded(flex: 10, child: minus),
              gap,
              Expanded(flex: 10, child: plus),
              gap,
              Expanded(flex: 14, child: skip),
            ]);
    }

    final secondary = col(context, AppColors.secondaryLabel);
    final timeArea = over
        ? Semantics(liveRegion: true, label: 'Переотдых ${timerText(left)}', excludeSemantics: true, child: timeBox)
        : Press(
            onTap: c.timerTogglePause,
            label: '${paused ? 'Продолжить отдых' : 'Пауза'}, осталось ${timerText(left)}',
            minSize: const Size(AppTouch.dock, AppTouch.dock),
            child: timeBox,
          );
    if (compact) return _compact(context, c, left, timeColor, button);
    final meta = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${t.exercise}$what',
          style: AppText.subheadline.copyWith(fontWeight: FontWeight.w600, color: col(context, AppColors.label))),
      Text(
        over ? 'Отдых окончен' : (paused ? 'Пауза — нажми на время' : 'Отдых'),
        style: AppText.footnote.copyWith(
          color: over ? col(context, AppColors.warning) : secondary,
          fontWeight: over ? FontWeight.w600 : null,
        ),
      ),
    ]);
    final next = nextLine(c);
    return Semantics(
      container: true,
      label: 'Таймер отдыха',
      explicitChildNodes: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(AppSpace.s4, 0, AppSpace.s4, safeBottom + AppSpace.s2),
        decoration: BoxDecoration(
          color: col(context, AppColors.bar),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.large)),
          border: Border(top: BorderSide(color: col(context, AppColors.separator), width: 0.5)),
          boxShadow: light ? const [BoxShadow(color: Color(0x0F000000), offset: Offset(0, -1), blurRadius: 8)] : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: 'Отдых',
              value: over ? 'окончен' : timerText(left),
              excludeSemantics: true,
              child: Container(
                height: 4,
                margin: const EdgeInsets.only(top: AppSpace.s3, bottom: AppSpace.s2),
                decoration: ShapeDecoration(color: col(context, AppColors.fill), shape: const StadiumBorder()),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(widthFactor: frac, heightFactor: 1, child: ColoredBox(color: barColor)),
              ),
            ),
            // On AX sizes the dock is capped (see build) and this part scrolls; the buttons stay visible.
            Flexible(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (large)
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: timeArea),
                      meta,
                    ])
                  else
                    Row(children: [timeArea, gap, Expanded(child: meta)]),
                  if (next != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.s2),
                      child: Text.rich(
                        TextSpan(children: [
                          const TextSpan(text: 'Дальше: '),
                          TextSpan(
                            text: next,
                            style: TextStyle(fontWeight: FontWeight.w600, color: col(context, AppColors.label)),
                          ),
                        ]),
                        style: AppText.numeric(AppText.subheadline).copyWith(color: secondary),
                      ),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: AppSpace.s2),
            buttons,
          ],
        ),
      ),
    );
  }

  /// Keyboard up: time (tap — pause) and «Пропустить», or «Готово» in over-rest. A text-field tap region,
  /// so its buttons do not close the keyboard.
  Widget _compact(
    BuildContext context,
    AppController c,
    Duration left,
    Color timeColor,
    Widget Function(String, VoidCallback, {IconData? icon, String? label, bool filled}) button,
  ) {
    final over = c.overrest;
    final paused = c.timer!.paused;
    final time = Row(mainAxisSize: MainAxisSize.min, children: [
      if (paused) ...[Icon(CupertinoIcons.play_fill, size: AppTouch.iconSm, color: timeColor), const SizedBox(width: AppSpace.s1)],
      Text(timerText(left), style: AppText.numeric(AppText.title2).copyWith(color: timeColor, fontWeight: FontWeight.w600)),
    ]);
    return TextFieldTapRegion(
      child: Semantics(
        container: true,
        label: 'Таймер отдыха',
        explicitChildNodes: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s1),
          decoration: BoxDecoration(
            color: col(context, AppColors.bar),
            border: Border(top: BorderSide(color: col(context, AppColors.separator), width: 0.5)),
          ),
          // A Column: the buttons' Containers would otherwise stretch to the dock's max height.
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  heightFactor: 1,
                  child: over
                      ? Semantics(liveRegion: true, label: 'Переотдых ${timerText(left)}', excludeSemantics: true, child: time)
                      : Press(
                          onTap: c.timerTogglePause,
                          label: '${paused ? 'Продолжить отдых' : 'Пауза'}, осталось ${timerText(left)}',
                          child: Align(alignment: Alignment.centerLeft, widthFactor: 1, heightFactor: 1, child: time),
                        ),
                ),
              ),
              const SizedBox(width: AppSpace.s3),
              over
                  ? button('Готово', c.timerDismiss, filled: true)
                  : button('Пропустить', c.timerDismiss, icon: CupertinoIcons.forward_end_fill),
            ]),
          ]),
        ),
      ),
    );
  }
}
