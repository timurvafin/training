// S-LOADING (R-START-1, R-SEL-6): title at the optical centre, a thin bar under it, the current step
// as a status line at the bottom. Almost the whole start is one `bootstrap` request, so the bar is
// time-based: it crawls and slows down towards ~90% and runs to 100% only when the data is in.

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'full_screen.dart';

/// Bar value while a request is in flight: ~25% at 1 s, ~60% at 3 s, ~80% at 6 s, never above 90%.
double crawlProgress(Duration elapsed) => 0.04 + 0.86 * (1 - math.exp(-elapsed.inMilliseconds / 3000));

class LoadingScreen extends StatefulWidget {
  const LoadingScreen(this.controller, {super.key});
  final AppController controller;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final AnimationController _finish =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 200))..addListener(_redraw);
  Duration _elapsed = Duration.zero;
  double _from = 0; // bar value when the data came in

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) => setState(() => _elapsed = e))..start();
    c.addListener(_onController);
    _checkDone();
  }

  void _redraw() => setState(() {});

  void _onController() => setState(_checkDone);

  void _checkDone() {
    if (!c.loadDone || _finish.isAnimating || _finish.value > 0) return;
    _from = crawlProgress(_elapsed);
    _ticker.stop();
    _finish.forward();
  }

  @override
  void dispose() {
    c.removeListener(_onController);
    _ticker.dispose();
    _finish.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = c.plan.name.isEmpty; // plan switch keeps the old plan until the new one is in
    final value = c.loadDone ? _from + (1 - _from) * _finish.value : crawlProgress(_elapsed);
    return FullScreen(
      hero: true,
      footer: Semantics(
        liveRegion: true,
        child: Text(
          c.loadStatus,
          textAlign: TextAlign.center,
          style: AppText.footnote.copyWith(color: AppColors.secondaryLabel.resolveFrom(context)),
        ),
      ),
      children: [
        FullTitle(start ? 'Тренировки' : 'Меняем план', align: TextAlign.center),
        Center(child: _Bar(value)),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value);
  final double value;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Загрузка',
        value: '${(value * 100).round()}%',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: Container(
            width: 160,
            height: 3,
            color: CupertinoColors.systemFill.resolveFrom(context), // visible on both backgrounds
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              key: const ValueKey('loading-fill'),
              widthFactor: value.clamp(0, 1),
              heightFactor: 1, // without it the childless ColoredBox gets zero height
              child: ColoredBox(color: AppColors.accent.resolveFrom(context)),
            ),
          ),
        ),
      );
}
