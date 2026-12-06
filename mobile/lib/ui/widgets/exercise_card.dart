// C-EXERCISE: name, counter, coach note, set rows, stepper (R-SET-1, 2, 9, 10); read-only variant (R-RO-1).

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../../domain/format.dart';
import '../../domain/session.dart';
import '../theme.dart';
import 'set_row.dart';

class ExerciseCard extends StatefulWidget {
  const ExerciseCard({
    super.key,
    required this.controller,
    required this.ei,
    required this.exercise,
    this.note = '',
    this.readonly = false,
  });

  final AppController controller;
  final int ei;
  final ExerciseEntry exercise;

  /// Coach note from the plan (cell comment on column B).
  final String note;
  final bool readonly;

  @override
  State<ExerciseCard> createState() => _ExerciseCardState();
}

class _ExerciseCardState extends State<ExerciseCard> {
  bool _noteOpen = false;

  @override
  Widget build(BuildContext context) {
    final ex = widget.exercise;
    final ro = widget.readonly;
    final secondary = col(context, AppColors.secondaryLabel);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: col(context, AppColors.surface),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(AppRadius.medium)),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final wrapped = needsWrap(context, box.maxWidth, ex.sets, editable: !ro);
        final focus = widget.controller.focusSet;
        final next = ro || focus == null || focus.ei != widget.ei ? null : focus.si;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s4, AppSpace.s4, AppSpace.s2),
              child: _header(context, ex.name),
            ),
            if (!ro && widget.note.isNotEmpty) _noteRow(context, secondary),
            if (!wrapped)
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s1),
                  child: DefaultTextStyle(
                    style: AppText.footnote.copyWith(color: secondary),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    child: Row(children: [
                      const SizedBox(width: 44 + AppSpace.s2),
                      const Expanded(flex: 10, child: Text('Повт')),
                      const SizedBox(width: AppSpace.s2),
                      const Expanded(flex: 13, child: Text('Вес')),
                      const SizedBox(width: AppSpace.s2),
                      const SizedBox(width: 48, child: Text('RPE')),
                      if (!ro) const SizedBox(width: AppSpace.s2 + AppTouch.primary + 4), // ✓ column
                    ]),
                  ),
                ),
              ),
            for (var si = 0; si < ex.sets.length; si++)
              SetRow(
                controller: widget.controller,
                ei: widget.ei,
                si: si,
                set: ex.sets[si],
                number: ex.numberOf(si),
                isNext: si == next,
                wrapped: wrapped,
                readonly: ro,
              ),
            if (!ro) _stepper(context, secondary),
          ],
        );
      }),
    );
  }

  /// Title with the progress chip on its baseline; on large Dynamic Type the chip goes under the title.
  Widget _header(BuildContext context, String name) {
    final title = Semantics(
      header: true,
      child: Text(name, style: AppText.title3.copyWith(color: col(context, AppColors.label))),
    );
    if (MediaQuery.textScalerOf(context).scale(17) / 17 > 1.35) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        title,
        const SizedBox(height: AppSpace.s1),
        _counter(context),
      ]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [Expanded(child: title), const SizedBox(width: AppSpace.s2), _counter(context)],
    );
  }

  /// R-SET-2 as a chip «0 из 3» (review 2026-09-27): all done — success on doneBackground with ✓;
  /// warm-ups all done, working sets not — «0 из 3 + разм. ✓» (audit 2026-12-06, the count looks
  /// contradicted by the ✓ of the warm-up row); read-only — a neutral chip with the count of working sets.
  Widget _counter(BuildContext context) {
    final (:done, :total) = widget.exercise.workingCount;
    final ro = widget.readonly;
    final all = !ro && total > 0 && done == total;
    final warmups = widget.exercise.sets.where((s) => s.isWarmup);
    final warmed = !ro && !all && warmups.isNotEmpty && warmups.every((s) => s.done);
    final color = col(context, all ? AppColors.success : AppColors.secondaryLabel);
    final text = ro ? '$total ${total == 1 ? 'рабочий' : 'рабочих'}' : '$done из $total${warmed ? ' + разм. ✓' : ''}';
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2, vertical: 2),
      decoration: ShapeDecoration(
        color: col(context, all ? AppColors.doneBackground : AppColors.fill),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          if (all) ...[
            Icon(CupertinoIcons.checkmark_circle_fill, size: AppTouch.iconSm, color: color),
            const SizedBox(width: AppSpace.s1),
          ],
          Text(text, maxLines: 1, style: AppText.numeric(AppText.subheadline).copyWith(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
    if (ro) return chip;
    return Semantics(
      label: 'Выполнено $done из $total рабочих${warmed ? ', разминка выполнена' : ''}',
      excludeSemantics: true,
      child: chip,
    );
  }

  /// Decision 14: one line, tap expands.
  Widget _noteRow(BuildContext context, Color secondary) => Press(
        onTap: () => setState(() => _noteOpen = !_noteOpen),
        label: 'Заметка тренера: ${widget.note}',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(CupertinoIcons.lightbulb_fill, size: AppTouch.iconSm, color: secondary),
            ),
            const SizedBox(width: AppSpace.s2),
            Expanded(
              child: Text(
                widget.note,
                maxLines: _noteOpen ? null : 1,
                overflow: _noteOpen ? null : TextOverflow.ellipsis,
                style: AppText.callout.copyWith(color: secondary, height: 1.35),
              ),
            ),
          ]),
        ),
      );

  /// Decision 8: − count +; «−» disabled with one set (R-SET-10).
  Widget _stepper(BuildContext context, Color secondary) {
    final c = widget.controller;
    final ex = widget.exercise;
    final ei = widget.ei;
    final editable = c.editable;
    Widget btn(IconData icon, String label, VoidCallback? onTap) => Press(
          onTap: onTap,
          label: label,
          child: Container(
            width: AppTouch.min,
            height: AppTouch.min,
            decoration: fieldDecoration(context),
            child: Icon(icon, size: 20, color: col(context, AppColors.accent)),
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s2, AppSpace.s4, AppSpace.s3),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: col(context, AppColors.separator), width: 0.5))),
      child: Row(children: [
        Expanded(child: Text('Подходов', style: AppText.subheadline.copyWith(color: secondary))),
        btn(CupertinoIcons.minus, 'Убрать подход', editable && ex.canRemoveSet ? () => c.removeSet(ei) : null),
        const SizedBox(width: AppSpace.s3),
        Semantics(
          liveRegion: true,
          label: 'Подходов: ${ex.sets.length}',
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 24),
            child: Text(
              '${ex.sets.length}',
              textAlign: TextAlign.center,
              style: AppText.numeric(AppText.body).copyWith(fontWeight: FontWeight.w600, color: col(context, AppColors.label)),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s3),
        btn(CupertinoIcons.plus, 'Добавить подход', editable ? () => c.addSet(ei) : null),
      ]),
    );
  }
}

/// Tokens §2 / prototype `fitRows`: the card switches to two-line rows on large Dynamic Type
/// or when a reps/weight value does not fit its one-line column.
bool needsWrap(BuildContext context, double width, List<SetEntry> sets, {required bool editable}) {
  final scaler = MediaQuery.textScalerOf(context);
  if (scaler.scale(17) / 17 > 1.35) return true;
  // Card padding, number, RPE, three gaps and, when editable, ✓ with its gap (SetRow one-line layout).
  final check = editable ? AppTouch.primary + 4 + AppSpace.s2 : 0.0;
  final avail = width - 2 * AppSpace.s4 - 44 - 48 - check - 3 * AppSpace.s2;
  final repsCol = avail * 10 / 23 - 2 * AppSpace.s1 - 2;
  final weightCol = avail * 13 / 23 - 2 * AppSpace.s1 - 2;
  double w(String text, TextStyle style) =>
      (TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)
            ..layout())
          .width;
  for (final s in sets) {
    final reps = s.reps.isNotEmpty ? s.reps : s.planReps;
    if (w(reps, AppText.setValue) > repsCol) return true;
    final numeric = isNumericWeight(s.weight);
    final style = numeric || !editable ? AppText.setValue : AppText.subheadline.copyWith(fontWeight: FontWeight.w600);
    final unit = numeric ? (editable ? 26.0 : w(' кг', AppText.footnote)) : 0.0;
    if (w(s.weight.isEmpty ? 'своё' : s.weight, style) + unit > weightCol) return true;
  }
  return false;
}
