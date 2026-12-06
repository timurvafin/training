// S-MAIN: pinned top (week · day ▾ · ⚙, plan and progress, C-SYNC, C-BANNER) over the feed of the day
// (S-DAY / S-EMPTY / S-CARDIO / S-READONLY) with «Завершить тренировку» at its end, O-TIMER, O-WEEK,
// and the keyboard bar «↑ ↓ Готово» while a field is edited.

import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

import '../app/controller.dart';
import '../domain/progress.dart';
import 'cardio_form.dart';
import 'sheets/finish_sheet.dart';
import 'sheets/settings_sheet.dart';
import 'theme.dart';
import 'widgets/banner.dart';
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
    final keyboard = mq.viewInsets.bottom > 0;
    return CupertinoPageScaffold(
      child: Stack(children: [
        Column(children: [
          Expanded(
            child: CustomScrollView(
              key: PageStorageKey('feed|${c.plan.name}|${c.week}|${c.day}'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                // The feed scrolls under the pinned top (scroll edge appearance, see _EdgeBar).
                PinnedHeaderSliver(child: _top(context, mq)),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpace.s4,
                    AppSpace.s6,
                    AppSpace.s4,
                    hasDock || keyboard ? AppSpace.s6 : AppSpace.s8 + mq.padding.bottom,
                  ),
                  sliver: SliverList.list(children: _feed(context)),
                ),
              ],
            ),
          ),
          AnimatedSwitcher(
            duration: Duration(milliseconds: instant ? 150 : 300),
            reverseDuration: Duration(milliseconds: instant ? 150 : 200),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, a) => instant
                ? FadeTransition(opacity: a, child: child)
                : SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: child),
            // Keyboard up: a one-line dock, so the field being edited keeps its room.
            child: hasDock
                ? RestDock(key: const ValueKey('dock'), controller: c, compact: keyboard)
                : const SizedBox(width: double.infinity),
          ),
          if (keyboard) const KeyboardBar(),
        ]),
        if (c.weekLoading) _weekOverlay(context),
      ]),
    );
  }

  /// Pinned top: title menu centred between a spacer and ⚙, plan · progress, sync line, banner;
  /// scrolls itself instead of overflowing on AX sizes.
  Widget _top(BuildContext context, MediaQueryData mq) {
    final c = controller;
    final (done, total) = _workingProgress();
    final secondary = col(context, AppColors.secondaryLabel);
    return _EdgeBar(
      progress: total == 0 ? null : done / total,
      child: Padding(
        padding: EdgeInsets.only(top: mq.padding.top),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: mq.size.height * 0.45),
          child: SingleChildScrollView(
            key: const PageStorageKey('top'), // not the feed's offset
            padding: const EdgeInsets.fromLTRB(AppSpace.s4, 0, AppSpace.s4, AppSpace.s2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min),
                  child: Row(children: [
                    const SizedBox(width: AppTouch.min + AppSpace.s2),
                    Expanded(child: Center(child: WeekMenu(controller: c))),
                    const SizedBox(width: AppSpace.s2),
                    Press(
                      onTap: () => showSettingsSheet(context, c),
                      label: 'Настройки',
                      child: Icon(CupertinoIcons.gear_alt, size: AppTouch.iconMd, color: col(context, AppColors.accent)),
                    ),
                  ]),
                ),
                Semantics(
                  label: total == 0 ? 'План ${c.plan.name}' : 'План ${c.plan.name}. Выполнено $done из $total рабочих подходов',
                  excludeSemantics: true,
                  child: Text(
                    total == 0 ? c.plan.name : '${c.plan.name} · $done из $total подходов',
                    textAlign: TextAlign.center,
                    style: AppText.numeric(AppText.footnote).copyWith(color: secondary),
                  ),
                ),
                SyncLineView(controller: c),
                DayBanner(controller: c),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Day progress (review 2026-09-27): working sets only, editable strength day only; (0, 0) = none.
  (int, int) _workingProgress() {
    final c = controller;
    if (c.readonly != null) return (0, 0);
    final working = c.session.exercises.expand((e) => e.sets).where((s) => !s.isWarmup);
    return (working.where((s) => s.done).length, working.length);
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

/// Scroll edge appearance (HIG navigation bars): over the top of the feed the bar is clear, without a line;
/// once the feed scrolls under it — bar material over a blur and a hairline. [progress] (0…1) is drawn
/// as a thin line on the bottom edge instead of the hairline. Increase Contrast: opaque surfaceElevated without
/// the blur — Flutter has no Reduce Transparency flag, highContrast is the nearest one it exposes.
class _EdgeBar extends StatefulWidget {
  const _EdgeBar({required this.child, this.progress});
  final Widget child;
  final double? progress;

  @override
  State<_EdgeBar> createState() => _EdgeBarState();
}

class _EdgeBarState extends State<_EdgeBar> {
  ScrollPosition? _position;
  bool _under = false;

  bool get _scrolled {
    final p = _position;
    return p != null && p.hasPixels && p.pixels > 0.5;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = Scrollable.maybeOf(context)?.position;
    if (p == _position) return;
    _position?.removeListener(_check);
    _position = p?..addListener(_check);
    _under = _scrolled;
  }

  void _check() {
    if (_scrolled == _under) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _check());
      return;
    }
    if (mounted) setState(() => _under = _scrolled);
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opaque = MediaQuery.highContrastOf(context);
    final bar = col(context, opaque ? AppColors.surfaceElevated : AppColors.bar);
    final progress = widget.progress;
    final edge = progress == null
        ? Container(height: 0.5, color: _under ? col(context, AppColors.separator) : null)
        : Semantics(
            excludeSemantics: true, // the plan line says it
            child: Container(
              height: 2,
              color: col(context, AppColors.fill),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: progress,
                heightFactor: 1,
                child: ColoredBox(color: col(context, AppColors.success)),
              ),
            ),
          );
    return ClipRect(
      child: BackdropFilter(
        enabled: _under && !opaque,
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 150),
          color: _under ? bar : bar.withAlpha(0),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            widget.child,
            edge,
          ]),
        ),
      ),
    );
  }
}

/// Bar over the number pad, which has no Return key (HIG virtual keyboards): ↑ ↓ move between fields
/// (reps → weight → next set), «Готово» closes the keyboard. A text-field tap region, so its taps do not
/// unfocus the field first.
class KeyboardBar extends StatelessWidget {
  const KeyboardBar({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = col(context, AppColors.accent);
    Widget arrow(IconData icon, String label, bool Function(FocusNode) move) => Press(
          onTap: () {
            final f = FocusManager.instance.primaryFocus;
            if (f != null) move(f);
          },
          label: label,
          child: Icon(icon, size: AppTouch.iconMd, color: accent),
        );
    return TextFieldTapRegion(
      child: Container(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
        decoration: BoxDecoration(
          color: col(context, AppColors.bar),
          border: Border(top: BorderSide(color: col(context, AppColors.separator), width: 0.5)),
        ),
        child: Row(children: [
          arrow(CupertinoIcons.chevron_up, 'Предыдущее поле', (f) => f.previousFocus()),
          arrow(CupertinoIcons.chevron_down, 'Следующее поле', (f) => f.nextFocus()),
          const Spacer(),
          Press(
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            label: 'Готово',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s3),
              child: Center(widthFactor: 1, child: Text('Готово', style: AppText.headline.copyWith(color: accent))),
            ),
          ),
        ]),
      ),
    );
  }
}
