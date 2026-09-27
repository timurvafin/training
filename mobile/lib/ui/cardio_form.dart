// S-CARDIO (R-CRD-1…4) and its read-only fact (R-RO-3): note, kind (pull-down), duration and HR (number pad), RPE.
// The «Завершить тренировку» button is not here: the day screen puts it under any day.

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../app/controller.dart';
import '../domain/session.dart';
import 'theme.dart';

class CardioForm extends StatefulWidget {
  const CardioForm({super.key, required this.controller});
  final AppController controller;

  @override
  State<CardioForm> createState() => _CardioFormState();
}

class _CardioFormState extends State<CardioForm> {
  final _dur = TextEditingController();
  final _hr = TextEditingController();
  // See SetRow: without it a field restores the feed's scroll offset from PageStorage.
  final _durScroll = ScrollController(keepScrollOffset: false);
  final _hrScroll = ScrollController(keepScrollOffset: false);

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _sync();
    c.addListener(_sync);
  }

  @override
  void didUpdateWidget(CardioForm old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(_sync);
      c.addListener(_sync);
      _sync();
    }
  }

  @override
  void dispose() {
    c.removeListener(_sync);
    _dur.dispose();
    _hr.dispose();
    _durScroll.dispose();
    _hrScroll.dispose();
    super.dispose();
  }

  /// Controller → fields (another day, restart, digit filtering); typing already matches.
  void _sync() {
    final e = c.session.cardio;
    if (e == null) return;
    for (final (t, v) in [(_dur, e.duration), (_hr, e.hr)]) {
      if (t.text != v) t.value = TextEditingValue(text: v, selection: TextSelection.collapsed(offset: v.length));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: c, builder: (context, _) => _card(context));

  Widget _card(BuildContext context) {
    final fact = c.readonly;
    final e = fact?.cardio ?? c.session.cardio;
    if (e == null) return const SizedBox.shrink(); // R-CRD-4: the day screen shows S-EMPTY
    final ro = fact != null;
    final on = c.editable;
    final note = ro ? '' : c.plan.day(c.day)?.exercises.firstOrNull?.note ?? '';
    final label = AppText.body.copyWith(color: AppColors.label.resolveFrom(context));
    final value = AppText.setValue.copyWith(color: AppColors.label.resolveFrom(context));
    Widget roRow(String l, String v) => _CRow(
          semantics: '$l: $v',
          label: Text(l, style: label),
          control: Text(v, style: value),
        );
    final rows = ro
        ? [
            roRow('Вид', e.type), // R-RO-3: as recorded, even outside the three kinds
            roRow('Длительность', e.duration.isEmpty ? '—' : '${e.duration} мин'),
            roRow('Ср. пульс', e.hr.isEmpty ? '—' : e.hr),
            roRow('RPE', e.rpe.isEmpty ? '—' : e.rpe),
          ]
        : [
            _CRow(
              label: Text('Вид', style: label),
              control: _PullDown(
                label: 'Вид',
                value: e.type,
                options: [for (final t in cardioTypes) (t, t)],
                width: 140,
                enabled: on,
                onSelected: (v) {
                  c.haptics.selection();
                  c.editCardio(type: v);
                },
              ),
            ),
            _CRow(
              label: Text('Длительность, мин', style: label),
              control: _NumField(
                controller: _dur,
                scroll: _durScroll,
                label: 'Длительность, минут',
                placeholder: 'мин',
                enabled: on,
                onChanged: (v) => c.editCardio(duration: v),
              ),
            ),
            _CRow(
              label: Text.rich(TextSpan(text: 'Ср. пульс ', style: label, children: [
                TextSpan(
                    text: 'необязательно',
                    style: AppText.footnote.copyWith(color: AppColors.secondaryLabel.resolveFrom(context))),
              ])),
              control: _NumField(
                controller: _hr,
                scroll: _hrScroll,
                label: 'Средний пульс, необязательно',
                placeholder: '—',
                enabled: on,
                onChanged: (v) => c.editCardio(hr: v),
              ),
            ),
            _CRow(
              label: Text('RPE', style: label),
              control: _PullDown(
                label: 'RPE',
                value: e.rpe,
                options: const [('', '—'), ('6', '6'), ('7', '7'), ('8', '8'), ('9', '9'), ('10', '10')],
                width: 120,
                enabled: on,
                onSelected: (v) {
                  c.haptics.selection();
                  c.editCardio(rpe: v);
                },
              ),
            ),
          ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface.resolveFrom(context),
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s4, AppSpace.s4, AppSpace.s2),
          child: Semantics(
            header: true,
            child: Text(c.day, style: AppText.title3.copyWith(color: AppColors.label.resolveFrom(context))),
          ),
        ),
        if (note.isNotEmpty) _Note(note),
        ...rows,
      ]),
    );
  }
}

/// `.crow`: label and control on one line, the control wraps under the label when they do not fit.
class _CRow extends StatelessWidget {
  const _CRow({required this.label, required this.control, this.semantics});
  final Widget label, control;

  /// Read-only rows are read as one «label: value».
  final String? semantics;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s2),
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.separator.resolveFrom(context), width: 0.5)),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.s3,
          runSpacing: AppSpace.s2,
          children: [semantics == null ? ExcludeSemantics(child: label) : label, control],
        ),
      ),
    );
    return semantics == null ? row : Semantics(label: semantics, excludeSemantics: true, child: row);
  }
}

class _NumField extends StatelessWidget {
  const _NumField({
    required this.controller,
    required this.scroll,
    required this.label,
    required this.placeholder,
    required this.enabled,
    required this.onChanged,
  });
  final TextEditingController controller;
  final ScrollController scroll;
  final String label, placeholder;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        child: SizedBox(
          width: 140,
          child: Opacity(
            opacity: enabled ? 1 : AppColors.disabledOpacity,
            child: CupertinoTextField(
              controller: controller,
              scrollController: scroll,
              enabled: enabled,
              keyboardType: TextInputType.number, // Number pad (screens.md «HIG vs» item 9)
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              autocorrect: false,
              enableSuggestions: false,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2, vertical: 14),
              style: AppText.setValue.copyWith(color: AppColors.label.resolveFrom(context)),
              placeholder: placeholder,
              placeholderStyle: AppText.setValue.copyWith(
                fontWeight: FontWeight.w400,
                color: AppColors.tertiaryLabel.resolveFrom(context),
              ),
              decoration: _box(context),
              onChanged: onChanged,
            ),
          ),
        ),
      );
}

BoxDecoration _box(BuildContext context) => BoxDecoration(
      color: AppColors.fill.resolveFrom(context),
      border: Border.all(color: AppColors.controlBorder.resolveFrom(context)),
      borderRadius: BorderRadius.circular(AppRadius.small),
    );

/// Pull-down button (HIG: short list → menu, not a picker); the current option has a checkmark.
class _PullDown extends StatelessWidget {
  const _PullDown({
    required this.label,
    required this.value,
    required this.options,
    required this.width,
    required this.enabled,
    required this.onSelected,
  });
  final String label, value;

  /// (value, title).
  final List<(String, String)> options;
  final double width;
  final bool enabled;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final hi = label == 'RPE' && (value == '9' || value == '10');
    final shown = options.where((o) => o.$1 == value).firstOrNull?.$2 ?? value;
    final empty = value.isEmpty;
    final accent = AppColors.accent.resolveFrom(context);
    return CupertinoMenuAnchor(
      menuChildren: [
        for (final (v, t) in options)
          CupertinoMenuItem(
            onPressed: () => onSelected(v),
            leading: v == value ? Icon(CupertinoIcons.checkmark_alt, color: accent) : null,
            child: Semantics(label: v.isEmpty ? 'без $label' : null, child: Text(t)),
          ),
      ],
      builder: (context, menu, _) => Semantics(
        button: true,
        enabled: enabled,
        label: '$label: ${empty ? 'не указано' : shown}${hi ? ', тяжело' : ''}',
        excludeSemantics: true,
        onTap: enabled ? menu.open : null,
        child: Opacity(
          opacity: enabled ? 1 : AppColors.disabledOpacity,
          child: CupertinoButton(
            onPressed: enabled ? () => menu.isOpen ? menu.close() : menu.open() : null,
            padding: EdgeInsets.zero,
            pressedOpacity: 0.6,
            minimumSize: const Size(AppTouch.min, AppTouch.primary),
            child: Container(
              constraints: BoxConstraints(minWidth: width, minHeight: AppTouch.primary),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s3, vertical: AppSpace.s2),
              decoration: _box(context),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(
                  child: Text(
                    shown,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.numeric(AppText.body).copyWith(
                      fontWeight: empty ? FontWeight.w400 : FontWeight.w600,
                      color: (empty ? AppColors.tertiaryLabel : AppColors.label).resolveFrom(context),
                    ),
                  ),
                ),
                if (hi)
                  Text('!', style: AppText.caption1.copyWith(color: AppColors.danger.resolveFrom(context))),
                if (label != 'RPE') ...[
                  const SizedBox(width: AppSpace.s1),
                  Icon(CupertinoIcons.chevron_down, size: AppTouch.iconSm, color: accent),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Coach note: one line, tap expands (screens.md «HIG vs» item 14).
class _Note extends StatefulWidget {
  const _Note(this.text);
  final String text;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.secondaryLabel.resolveFrom(context);
    return Semantics(
      button: true,
      label: 'Заметка: ${widget.text}',
      hint: _open ? 'Свернуть' : 'Показать целиком',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _open = !_open),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s2),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(CupertinoIcons.lightbulb_fill, size: AppTouch.iconSm, color: color),
              ),
              const SizedBox(width: AppSpace.s2),
              Expanded(
                child: Text(
                  widget.text,
                  maxLines: _open ? null : 1,
                  overflow: _open ? null : TextOverflow.ellipsis,
                  style: AppText.callout.copyWith(color: color),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
