// S-LOADING (R-START-1, R-SEL-6): title, load steps with the current one marked, progress bar.

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'full_screen.dart';

class LoadingScreen extends StatelessWidget {
  const LoadingScreen(this.controller, {super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final c = controller;
          final start = c.plan.name.isEmpty; // plan switch keeps the old plan until the new one is in
          final planStep = c.loadingPlan.isEmpty ? 'План' : 'План «${c.loadingPlan}»';
          final steps = start ? ['Планы', planStep, 'Факт недели'] : [planStep, 'Факт недели'];
          final cur = c.loadStep.clamp(0, steps.length - 1);
          return FullScreen(children: [
            FullTitle(start ? 'Тренировки' : 'Меняем план'),
            for (final (i, s) in steps.indexed) _Step(s, done: i < cur, current: i == cur),
            _Progress(cur / steps.length),
          ]);
        },
      );
}

class _Step extends StatelessWidget {
  const _Step(this.text, {required this.done, required this.current});
  final String text;
  final bool done, current;

  @override
  Widget build(BuildContext context) {
    final label2 = AppColors.secondaryLabel.resolveFrom(context);
    final Widget mark = done
        ? Icon(CupertinoIcons.checkmark_circle_fill, size: AppTouch.iconMd, color: AppColors.success.resolveFrom(context))
        : current
            ? CupertinoActivityIndicator(radius: 9, animating: !MediaQuery.disableAnimationsOf(context))
            : Icon(CupertinoIcons.circle, size: AppTouch.iconMd, color: label2);
    return Semantics(
      liveRegion: current,
      label: done ? '$text — готово' : current ? '$text — загружается' : text,
      excludeSemantics: true,
      child: Row(children: [
        SizedBox(width: AppTouch.iconMd, child: Center(child: mark)),
        const SizedBox(width: AppSpace.s3),
        Expanded(
          child: Text(
            text,
            style: AppText.body.copyWith(
              color: current ? AppColors.label.resolveFrom(context) : label2,
              fontWeight: current ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ]),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.value);
  final double value;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Загрузка',
        value: '${(value * 100).round()}%',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: Container(
            height: 4,
            color: AppColors.fill.resolveFrom(context),
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: value,
              child: ColoredBox(color: AppColors.accent.resolveFrom(context)),
            ),
          ),
        ),
      );
}
