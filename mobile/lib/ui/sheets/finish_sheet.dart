// SH-FINISH «Как прошла в целом?» (R-FIN-2, R-CRD-2): score 1–10, warning, «Отправить» only with a score.
// Medium detent; swipe down / «Отмена» = cancel; the picked score stays in the draft (setFeel).

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../screens/full_screen.dart';
import '../theme.dart';
import 'sheet.dart';

/// Completes after the sheet closes and, on «Отправить», after the send attempt.
Future<void> showFinishSheet(BuildContext context, AppController controller) async {
  final feel = await showAppSheet<int>(context, (_) => _FinishSheet(controller));
  if (feel != null) await controller.finish(feel);
}

class _FinishSheet extends StatefulWidget {
  const _FinishSheet(this.controller);
  final AppController controller;

  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  late int? _score = widget.controller.session.feel; // R-FIN-7: preselected after a failed send

  void _pick(int v) {
    widget.controller.haptics.selection();
    widget.controller.setFeel(v);
    setState(() => _score = v);
  }

  @override
  Widget build(BuildContext context) {
    final label2 = AppColors.secondaryLabel.resolveFrom(context);
    final foot = AppText.footnote.copyWith(color: label2);
    return SheetFrame(
      label: 'Завершение тренировки',
      nav: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: NavButton('Отмена', onPressed: () => Navigator.of(context).pop()),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: AppSpace.s1),
          Semantics(
            header: true,
            child: Text('Как прошла в целом?',
                style: AppText.title2.copyWith(color: AppColors.label.resolveFrom(context))),
          ),
          const SizedBox(height: AppSpace.s1),
          Text('Самочувствие всей тренировки, 1–10', style: foot),
          const SizedBox(height: AppSpace.s4),
          for (final row in const [
            [1, 2, 3, 4, 5],
            [6, 7, 8, 9, 10],
          ]) ...[
            if (row.first > 1) const SizedBox(height: AppSpace.s2),
            Row(children: [
              for (final v in row) ...[
                if (v != row.first) const SizedBox(width: AppSpace.s2),
                Expanded(child: _Score(v, selected: _score == v, onTap: () => _pick(v))),
              ],
            ]),
          ],
          const SizedBox(height: AppSpace.s2),
          ExcludeSemantics(
            child: Row(children: [
              Expanded(child: Text('1 — Легко', style: foot)),
              const SizedBox(width: AppSpace.s2),
              Expanded(child: Text('10 — На пределе', style: foot, textAlign: TextAlign.end)),
            ]),
          ),
          const SizedBox(height: AppSpace.s4),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(CupertinoIcons.lock_fill, size: AppTouch.iconSm, color: label2),
            ),
            const SizedBox(width: AppSpace.s2),
            Expanded(
              child: Text('После отправки день закроется для правки. Начать заново можно будет из баннера.',
                  style: AppText.callout.copyWith(color: label2)),
            ),
          ]),
        ]),
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s5),
        child: PrimaryButton(
          label: 'Отправить',
          onPressed: _score == null ? null : () => Navigator.of(context).pop(_score),
        ),
      ),
    );
  }
}

class _Score extends StatelessWidget {
  const _Score(this.value, {required this.selected, required this.onTap});
  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent.resolveFrom(context);
    final hint = switch (value) { 1 => ', легко', 10 => ', на пределе', _ => '' };
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: 'Самочувствие $value$hint',
      excludeSemantics: true,
      onTap: onTap,
      child: CupertinoButton(
        onPressed: onTap,
        padding: EdgeInsets.zero,
        pressedOpacity: 0.6,
        minimumSize: const Size(AppTouch.min, AppTouch.dock),
        color: selected ? accent : AppColors.fill.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.small),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: selected ? accent : AppColors.controlBorder.resolveFrom(context)),
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.dock, minWidth: double.infinity),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$value',
                  style: AppText.setValue.copyWith(
                    color: selected ? AppColors.onAccent.resolveFrom(context) : AppColors.label.resolveFrom(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
