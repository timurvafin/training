// C-SET: one set row (R-SET-3…8), editable or read-only (R-RO-1). Also the shared press target and RPE menu.

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../../app/controller.dart';
import '../../domain/format.dart';
import '../../domain/rest.dart';
import '../../domain/session.dart';
import '../theme.dart';

/// Tap target with the tokens' press state (opacity 0.6, 100 ms) and disabled look (×0.3).
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.value,
    this.minSize = const Size(AppTouch.min, AppTouch.min),
  });

  final VoidCallback? onTap;
  final Widget child;

  /// Replaces the child's semantics when set.
  final String? label;

  /// State for VoiceOver (label names the action, value the state).
  final String? value;
  final Size minSize;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      value: widget.value,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          opacity: !enabled ? AppColors.disabledOpacity : (_down ? 0.6 : 1),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: widget.minSize.width, minHeight: widget.minSize.height),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

Color col(BuildContext context, CupertinoDynamicColor c) => c.resolveFrom(context);

BoxDecoration fieldDecoration(BuildContext context) => BoxDecoration(
      color: col(context, AppColors.fill),
      borderRadius: BorderRadius.circular(AppRadius.small),
      border: Border.all(color: col(context, AppColors.controlBorder)),
    );

/// R-SET-7 / decision 10: pull-down «— / 6…10»; 9–10 also get a «!» (not colour only).
/// No box (review 2026-09-27): the «RPE» column header names it; the hit area stays [minWidth] × 52.
class RpeButton extends StatelessWidget {
  const RpeButton({
    super.key,
    required this.value,
    required this.onPick,
    required this.label,
    this.minWidth = 48,
    this.muted = false,
  });

  final String value;

  /// null = disabled.
  final ValueChanged<String>? onPick;

  /// Prefix for the semantics label, e.g. «Подход 1: ».
  final String label;
  final double minWidth;

  /// A done set: the value is shown in the secondary colour.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final hi = value == '9' || value == '10';
    final box = Container(
      constraints: BoxConstraints(minWidth: minWidth, minHeight: AppTouch.primary),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s1),
      alignment: Alignment.center,
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
            text: value.isEmpty ? '—' : value,
            style: AppText.setValue.copyWith(
              fontWeight: value.isEmpty ? FontWeight.w400 : FontWeight.w600,
              color: col(context, value.isEmpty || muted ? AppColors.secondaryLabel : AppColors.label),
            ),
          ),
          if (hi) TextSpan(text: '!', style: AppText.caption1.copyWith(color: col(context, AppColors.danger))),
        ]),
        maxLines: 1,
      ),
    );
    final pick = onPick;
    final semantics = '${label}RPE: ${value.isEmpty ? 'не указано' : value}${hi ? ', тяжело' : ''}';
    if (pick == null) return Press(onTap: null, label: semantics, minSize: Size(minWidth, AppTouch.primary), child: box);
    return CupertinoMenuAnchor(
      menuChildren: [
        for (final v in const ['', '6', '7', '8', '9', '10'])
          CupertinoMenuItem(
            leading: v == value ? const Icon(CupertinoIcons.checkmark_alt) : null,
            onPressed: () => pick(v),
            child: Text(v.isEmpty ? '—' : v, semanticsLabel: v.isEmpty ? 'без RPE' : v),
          ),
      ],
      builder: (context, menu, _) => Press(
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        label: semantics,
        minSize: Size(minWidth, AppTouch.primary),
        child: box,
      ),
    );
  }
}

/// «Подход 2» / «Разминка».
String setLabel(int? number) => number == null ? 'Разминка' : 'Подход $number';

class SetRow extends StatefulWidget {
  const SetRow({
    super.key,
    required this.controller,
    required this.ei,
    required this.si,
    required this.set,
    required this.number,
    this.isNext = false,
    this.wrapped = false,
    this.readonly = false,
  });

  final AppController controller;
  final int ei;
  final int si;
  final SetEntry set;

  /// Working set number, null for a warm-up (R-SET-1).
  final int? number;
  final bool isNext;

  /// Two-line layout for large Dynamic Type / values that do not fit (tokens §2).
  final bool wrapped;
  final bool readonly;

  @override
  State<SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<SetRow> {
  late final _reps = TextEditingController(text: widget.set.reps);
  late final _weight = TextEditingController(text: widget.set.weight);
  final _repsFocus = FocusNode();
  final _weightFocus = FocusNode();
  // A field's horizontal Scrollable would otherwise restore the feed's offset from PageStorage (same
  // PageStorageKey path) and scroll its text out of view after the card is rebuilt.
  final _repsScroll = ScrollController(keepScrollOffset: false);
  final _weightScroll = ScrollController(keepScrollOffset: false);

  @override
  void didUpdateWidget(SetRow old) {
    super.didUpdateWidget(old);
    // The model is the source of truth; a focused field keeps what the user is typing.
    if (!_repsFocus.hasFocus && _reps.text != widget.set.reps) _reps.text = widget.set.reps;
    if (!_weightFocus.hasFocus && _weight.text != widget.set.weight) _weight.text = widget.set.weight;
  }

  @override
  void dispose() {
    _reps.dispose();
    _weight.dispose();
    _repsFocus.dispose();
    _weightFocus.dispose();
    _repsScroll.dispose();
    _weightScroll.dispose();
    super.dispose();
  }

  AppController get c => widget.controller;

  @override
  Widget build(BuildContext context) {
    final s = widget.set;
    final lbl = setLabel(widget.number);
    final ro = widget.readonly;
    final editable = !ro && c.editable;
    final wrapped = widget.wrapped;
    // Review 2026-09-27: only the next set is tinted; a done set is marked by its ✓ and muted values.
    final bar = !ro && !s.done && widget.isNext;
    final bg = bar ? AppColors.focusNext : null;
    final instant = MediaQuery.disableAnimationsOf(context);

    final badge = _badge(context, lbl, editable, wrapped, ro);
    final reps = _repsField(context, lbl, editable, ro);
    final weight = _weightField(context, lbl, editable, ro);
    final rpe = ro
        ? _roValue(context, s.rpe.isEmpty ? '—' : s.rpe, minWidth: 48)
        : RpeButton(
            value: s.rpe,
            label: '$lbl: ',
            minWidth: wrapped ? 64 : 48,
            muted: s.done,
            onPick: editable ? (v) => c.editSet(widget.ei, widget.si, rpe: v) : null,
          );
    // Review 2026-12-06 (audit 2.14): the fact holds only done sets (R-RO-1), so read-only has no ✓ column.
    final check = ro ? null : _check(context, editable);

    const gap = SizedBox(width: AppSpace.s2);
    final Widget content = wrapped
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(child: Align(alignment: Alignment.centerLeft, child: badge)),
                rpe,
                if (check != null) ...[gap, check],
              ]),
              const SizedBox(height: AppSpace.s2),
              // Equal field heights: a text weight uses a smaller font than the reps (labels stay on one line).
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 2, child: _labeled(context, 'Повт', reps)),
                    gap,
                    Expanded(flex: 5, child: _labeled(context, 'Вес', weight)),
                  ],
                ),
              ),
            ],
          )
        : Row(
            children: [
              SizedBox(width: 44, child: badge),
              gap,
              Expanded(flex: 10, child: reps),
              gap,
              Expanded(flex: 13, child: weight),
              gap,
              SizedBox(width: 48, child: rpe),
              if (check != null) ...[
                gap,
                SizedBox(width: AppTouch.primary + 4, child: Align(alignment: Alignment.centerRight, child: check)),
              ],
            ],
          );

    final state = s.done ? ', выполнен' : (bar ? ', следующий' : '');
    return Semantics(
      container: true,
      label: ro ? _roSemantics(lbl) : '$lbl$state',
      child: AnimatedContainer(
        duration: instant ? Duration.zero : const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        constraints: const BoxConstraints(minHeight: 68),
        padding: EdgeInsets.fromLTRB(bar ? AppSpace.s4 - 4 : AppSpace.s4, AppSpace.s2, AppSpace.s4, AppSpace.s2),
        decoration: BoxDecoration(
          color: bg == null ? null : col(context, bg),
          border: Border(
            top: BorderSide(color: col(context, AppColors.separator), width: 0.5),
            left: bar ? BorderSide(color: col(context, AppColors.accent), width: 4) : BorderSide.none,
          ),
        ),
        child: content,
      ),
    );
  }

  String _roSemantics(String lbl) {
    final s = widget.set;
    final w = s.weight.isEmpty ? 'без веса' : '${s.weight}${isNumericWeight(s.weight) ? ' кг' : ''}';
    return '$lbl: ${s.reps} повторов, $w${s.rpe.isEmpty ? '' : ', RPE ${s.rpe}'}';
  }

  Widget _labeled(BuildContext context, String label, Widget field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Text(label, style: AppText.footnote.copyWith(color: col(context, AppColors.secondaryLabel))),
          ),
          const SizedBox(height: 2),
          Expanded(child: field),
        ],
      );

  /// Number (or flame) with the rest under it; tap = warm-up ↔ working (R-SET-3, decision 4).
  Widget _badge(BuildContext context, String lbl, bool editable, bool wrapped, bool ro) {
    final s = widget.set;
    final next = widget.isNext && !s.done && !ro;
    final mark = s.isWarmup
        ? Icon(CupertinoIcons.flame_fill, size: 20, color: col(context, AppColors.warmup))
        : Text(
            '${widget.number}',
            style: AppText.numeric(next ? AppText.headline.copyWith(fontWeight: FontWeight.w700) : AppText.body)
                .copyWith(color: col(context, AppColors.label)),
          );
    final rest = Text(
      restLabel(s.rest),
      style: AppText.numeric(AppText.footnote).copyWith(color: col(context, AppColors.secondaryLabel)),
      maxLines: 1,
    );
    final body = wrapped
        ? Wrap(spacing: AppSpace.s2, crossAxisAlignment: WrapCrossAlignment.center, children: [mark, rest])
        : Column(mainAxisSize: MainAxisSize.min, children: [mark, rest]);
    if (ro) return ExcludeSemantics(child: Center(child: mark)); // the fact has no rest
    return Press(
      onTap: editable ? () => c.toggleWarmup(widget.ei, widget.si) : null,
      label: '$lbl, отдых ${restSeconds(s.rest)} с. ${s.isWarmup ? 'Сделать рабочим' : 'Сделать разминкой'}',
      minSize: const Size(AppTouch.min, AppTouch.primary),
      child: Center(widthFactor: 1, child: body),
    );
  }

  Widget _roValue(BuildContext context, String text, {String? unit, double minWidth = 0}) => ExcludeSemantics(
        child: Container(
          constraints: BoxConstraints(minHeight: AppTouch.primary, minWidth: minWidth),
          alignment: Alignment.center,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: text, style: AppText.setValue.copyWith(color: col(context, AppColors.label))),
              if (unit != null)
                TextSpan(text: ' $unit', style: AppText.footnote.copyWith(color: col(context, AppColors.secondaryLabel))),
            ]),
            textAlign: TextAlign.center,
          ),
        ),
      );

  Widget _field(
    BuildContext context, {
    required TextEditingController controller,
    required FocusNode focus,
    required ScrollController scroll,
    required bool enabled,
    required String semantics,
    required String placeholder,
    required TextInputType keyboard,
    required List<TextInputFormatter> formatters,
    required TextStyle style,
    required ValueChanged<String> onChanged,
    bool planned = false,
    Widget? suffix,
  }) =>
      Semantics(
        label: semantics,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.primary),
          child: CupertinoTextField(
            controller: controller,
            focusNode: focus,
            scrollController: scroll,
            enabled: enabled,
            keyboardType: keyboard,
            inputFormatters: formatters,
            textAlign: TextAlign.center,
            textAlignVertical: TextAlignVertical.center,
            autocorrect: false,
            enableSuggestions: false,
            // Review 2026-09-27: plan value (untouched) — secondary/regular; entered — label/semibold; done — muted.
            style: style.copyWith(
              fontWeight: planned ? FontWeight.w400 : FontWeight.w600,
              color: col(context, planned || widget.set.done ? AppColors.secondaryLabel : AppColors.label),
            ),
            placeholder: placeholder,
            placeholderStyle: style.copyWith(fontWeight: FontWeight.w400, color: col(context, AppColors.secondaryLabel)),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s1, vertical: AppSpace.s2),
            decoration: fieldDecoration(context),
            suffix: suffix,
            suffixMode: OverlayVisibilityMode.always,
            onChanged: onChanged,
            onTapOutside: (_) => focus.unfocus(),
          ),
        ),
      );

  /// R-SET-4: digits only, number pad, placeholder = planned reps.
  Widget _repsField(BuildContext context, String lbl, bool editable, bool ro) {
    final s = widget.set;
    if (ro) return _roValue(context, s.reps);
    return _field(
      context,
      controller: _reps,
      focus: _repsFocus,
      scroll: _repsScroll,
      enabled: editable,
      semantics: '$lbl: повторы, план ${s.planReps}',
      placeholder: s.planReps,
      keyboard: TextInputType.number,
      formatters: [FilteringTextInputFormatter.digitsOnly],
      style: AppText.setValue,
      onChanged: (v) => c.editSet(widget.ei, widget.si, reps: v),
    );
  }

  /// R-SET-5/6: free text (numbers and punctuation keyboard), comma → dot, «кг» only for a number.
  Widget _weightField(BuildContext context, String lbl, bool editable, bool ro) {
    final s = widget.set;
    final numeric = isNumericWeight(s.weight);
    if (ro) return _roValue(context, s.weight.isEmpty ? '—' : s.weight, unit: numeric ? 'кг' : null);
    return _field(
      context,
      controller: _weight,
      focus: _weightFocus,
      scroll: _weightScroll,
      enabled: editable,
      semantics: '$lbl: вес${numeric ? ', кг' : ''}',
      placeholder: 'своё',
      keyboard: const TextInputType.numberWithOptions(signed: true, decimal: true),
      formatters: [TextInputFormatter.withFunction((_, v) => v.copyWith(text: normalizeWeight(v.text)))],
      style: s.weight.isEmpty || numeric ? AppText.setValue : AppText.subheadline,
      planned: c.weightFromPlan(widget.ei, widget.si),
      onChanged: (v) => c.editSet(widget.ei, widget.si, weight: v),
      suffix: numeric
          ? ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(right: AppSpace.s2),
                child: Text('кг', style: AppText.footnote.copyWith(color: col(context, AppColors.secondaryLabel))),
              ),
            )
          : null,
    );
  }

  /// R-SET-8 / decision 11: toggle button, filled check + muted values (not colour only).
  Widget _check(BuildContext context, bool editable) {
    final done = widget.set.done;
    final icon = Icon(
      done ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
      size: 30,
      color: col(context, done ? AppColors.success : AppColors.controlBorder),
    );
    return Press(
      onTap: editable ? () => c.toggleDone(widget.ei, widget.si) : null,
      // HIG: label is the action, value is the state.
      label: widget.number == null ? 'Отметить разминку' : 'Отметить подход ${widget.number}',
      value: done ? 'выполнен' : 'не выполнен',
      minSize: const Size(AppTouch.primary, AppTouch.primary),
      child: SizedBox(width: AppTouch.primary, height: AppTouch.primary, child: icon),
    );
  }
}
