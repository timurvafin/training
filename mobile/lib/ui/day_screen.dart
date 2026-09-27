// S-MAIN: sticky top (week ▾ · ⚙, day segments, C-SYNC, C-BANNER), the feed of the day
// (S-DAY / S-EMPTY / S-CARDIO / S-READONLY) with «Завершить тренировку» at its end, O-TIMER, O-WEEK.

import 'package:flutter/cupertino.dart';

import '../app/controller.dart';
import '../domain/progress.dart';
import 'cardio_form.dart';
import 'sheets/finish_sheet.dart';
import 'sheets/settings_sheet.dart';
import 'theme.dart';
import 'widgets/banner.dart';
import 'widgets/day_segments.dart';
import 'widgets/exercise_card.dart';
import 'widgets/rest_dock.dart';
import 'widgets/set_row.dart';
import 'widgets/sync_line.dart';
import 'widgets/week_menu.dart';

class DayScreen extends StatelessWidget {
  const DayScreen(this.controller, {super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: controller, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final c = controller;
    final mq = MediaQuery.of(context);
    final instant = mq.disableAnimations;
    final hasDock = c.timer != null;
    return CupertinoPageScaffold(
      child: Stack(children: [
        Column(children: [
          _top(context, mq),
          Expanded(
            child: ListView(
              key: PageStorageKey('feed|${c.plan.name}|${c.week}|${c.day}'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                AppSpace.s4,
                AppSpace.s6,
                AppSpace.s4,
                hasDock ? AppSpace.s6 : AppSpace.s8 + mq.padding.bottom,
              ),
              children: _feed(context),
            ),
          ),
          AnimatedSwitcher(
            duration: Duration(milliseconds: instant ? 150 : 300),
            reverseDuration: Duration(milliseconds: instant ? 150 : 200),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, a) => instant
                ? FadeTransition(opacity: a, child: child)
                : SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: child),
            child: hasDock ? RestDock(key: const ValueKey('dock'), controller: c) : const SizedBox(width: double.infinity),
          ),
        ]),
        if (c.weekLoading) _weekOverlay(context),
      ]),
    );
  }

  /// Sticky top in bar material; scrolls itself instead of overflowing on AX sizes.
  Widget _top(BuildContext context, MediaQueryData mq) {
    final c = controller;
    return Container(
      padding: EdgeInsets.only(top: mq.padding.top),
      decoration: BoxDecoration(
        color: col(context, AppColors.bar),
        border: Border(bottom: BorderSide(color: col(context, AppColors.separator), width: 0.5)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * 0.45),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s4, 0, AppSpace.s4, AppSpace.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Row(children: [
                  Expanded(child: Align(alignment: Alignment.centerLeft, child: WeekMenu(controller: c))),
                  const SizedBox(width: AppSpace.s2),
                  Press(
                    onTap: () => showSettingsSheet(context, c),
                    label: 'Настройки',
                    child: Icon(CupertinoIcons.gear_alt_fill, size: AppTouch.iconMd, color: col(context, AppColors.accent)),
                  ),
                ]),
              ),
              DaySegments(controller: c),
              _progress(context),
              SyncLineView(controller: c),
              DayBanner(controller: c),
            ],
          ),
        ),
      ),
    );
  }

  /// Day progress under the segments (review 2026-09-27): working sets only, editable strength day only.
  Widget _progress(BuildContext context) {
    final c = controller;
    if (c.readonly != null) return const SizedBox.shrink();
    final working = c.session.exercises.expand((e) => e.sets).where((s) => !s.isWarmup);
    final total = working.length;
    if (total == 0) return const SizedBox.shrink();
    final done = working.where((s) => s.done).length;
    final text = 'Выполнено $done из $total рабочих подходов';
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpace.s2),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(text, style: AppText.numeric(AppText.subheadline).copyWith(color: col(context, AppColors.secondaryLabel))),
          const SizedBox(height: AppSpace.s1),
          Container(
            height: 4,
            decoration: ShapeDecoration(color: col(context, AppColors.separator), shape: const StadiumBorder()),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: done / total,
              heightFactor: 1,
              child: ColoredBox(color: col(context, AppColors.success)),
            ),
          ),
        ]),
      ),
    );
  }

  List<Widget> _feed(BuildContext context) {
    final c = controller;
    final key = '${c.plan.name}|${c.week}|${c.day}';
    final ro = c.readonly;
    const gap = SizedBox(height: AppSpace.s6);
    if (ro != null) {
      if (ro.cardio != null) return [CardioForm(controller: c)];
      return [
        for (var ei = 0; ei < ro.exercises.length; ei++) ...[
          ExerciseCard(key: ValueKey('ro|$key|$ei'), controller: c, ei: ei, exercise: ro.exercises[ei], readonly: true),
          gap,
        ],
      ];
    }
    if (c.nothingPlanned) return [_empty(context), _finish(context)];
    final s = c.session;
    if (s.cardio != null) return [CardioForm(controller: c), gap, _finish(context)];
    final day = c.plan.day(c.day);
    return [
      for (var ei = 0; ei < s.exercises.length; ei++) ...[
        ExerciseCard(
          key: ValueKey('ex|$key|$ei'),
          controller: c,
          ei: ei,
          exercise: s.exercises[ei],
          note: day == null ? '' : matchPlanExercise(day, s.exercises[ei])?.note ?? '',
        ),
        gap,
      ],
      _finish(context),
    ];
  }

  /// S-EMPTY (R-SET-13, R-CRD-4).
  Widget _empty(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s8, horizontal: AppSpace.s4),
        child: Column(children: [
          Text('Подходов нет',
              textAlign: TextAlign.center, style: AppText.title3.copyWith(color: col(context, AppColors.label))),
          const SizedBox(height: AppSpace.s2),
          Text(
            'Тренер ещё не заполнил план на эту неделю. Выбери другую неделю или день.',
            textAlign: TextAlign.center,
            style: AppText.callout.copyWith(color: col(context, AppColors.secondaryLabel)),
          ),
        ]),
      );

  /// Decision 3: the only prominent button, at the end of the feed (R-FIN-1).
  Widget _finish(BuildContext context) {
    final c = controller;
    final fg = col(context, AppColors.onAccent);
    final hint = !c.canFinish && c.editable && !c.nothingPlanned && c.session.cardio == null;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Press(
          onTap: c.canFinish ? () => showFinishSheet(context, c) : null,
          label: c.sending ? 'Отправляем…' : 'Завершить тренировку',
          minSize: const Size(0, AppTouch.primary),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s2),
            decoration: ShapeDecoration(
              color: col(context, AppColors.accent),
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(AppRadius.medium)),
            ),
            alignment: Alignment.center,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (!c.sending) ...[Icon(CupertinoIcons.flag_fill, size: AppTouch.iconSm, color: fg), const SizedBox(width: AppSpace.s2)],
              Flexible(
                child: Text(
                  c.sending ? 'Отправляем…' : 'Завершить тренировку',
                  textAlign: TextAlign.center,
                  style: AppText.headline.copyWith(color: fg),
                ),
              ),
            ]),
          ),
        ),
        if (hint)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s2),
            child: Text(
              'Отметь ✓ или введи повторы хотя бы в одном подходе',
              textAlign: TextAlign.center,
              style: AppText.footnote.copyWith(color: col(context, AppColors.secondaryLabel)),
            ),
          ),
      ]),
    );
  }

  /// O-WEEK: light blocking overlay while the week's fact loads (R-SEL-3).
  Widget _weekOverlay(BuildContext context) => Positioned.fill(
        child: ColoredBox(
          color: col(context, AppColors.scrim),
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: Container(
                margin: const EdgeInsets.all(AppSpace.s6),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s5, vertical: AppSpace.s4),
                decoration: ShapeDecoration(
                  color: col(context, AppColors.surfaceElevated),
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(AppRadius.medium)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  CupertinoActivityIndicator(animating: !MediaQuery.disableAnimationsOf(context)),
                  const SizedBox(width: AppSpace.s3),
                  Flexible(
                    child: Text('Загружаем неделю…',
                        style: AppText.subheadline.copyWith(color: col(context, AppColors.label))),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
