// C-DAYTABS as a segmented row: «1», «2», «Кардио 1» (narrow/large type — «К1»), «✓» suffix for a
// completed day (R-SEL-1, decision 2). More than five days — horizontally scrolled.

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'set_row.dart';

/// «День 2» → «2»; «Кардио 1» → «Кардио 1» or «К1» when [short]; anything else as is.
String dayLabel(String name, {bool short = false}) {
  final d = RegExp(r'^День\s*(\d+)$').firstMatch(name.trim());
  if (d != null) return d.group(1)!;
  final k = RegExp(r'^Кардио\s*(\d+)$', caseSensitive: false).firstMatch(name.trim());
  if (k != null && short) return 'К${k.group(1)}';
  return name;
}

class DaySegments extends StatelessWidget {
  const DaySegments({super.key, required this.controller});
  final AppController controller;

  static const _maxFit = 5;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final days = c.plan.days;
    final large = MediaQuery.textScalerOf(context).scale(17) / 17 > 1.35;
    final instant = MediaQuery.disableAnimationsOf(context);
    final light = CupertinoTheme.brightnessOf(context) == Brightness.light;
    return LayoutBuilder(builder: (context, box) {
      final short = large || box.maxWidth < 350;
      final scroll = days.length > _maxFit;
      Widget seg(int i) {
        final d = days[i];
        final selected = d.dayName == c.day;
        final done = c.isCompleted(d.dayName);
        // Review 2026-09-27: native look — raised thumb + semibold; accent stays with the main action and timer.
        final fg = col(context, AppColors.label);
        final label = Text.rich(
          TextSpan(children: [
            TextSpan(text: dayLabel(d.dayName, short: short)),
            // On the dark thumb success is 2.9:1, so the ✓ takes the label colour there.
            if (done) TextSpan(text: ' ✓', style: TextStyle(color: selected ? fg : col(context, AppColors.success))),
          ]),
          style: AppText.headline.copyWith(color: fg, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
          maxLines: 1,
          softWrap: false,
        );
        return Press(
          onTap: () => c.selectDay(d.dayName),
          label: '${d.dayName}${done ? ', завершён' : ''}',
          selected: selected,
          minSize: Size(scroll ? 64 : 0, AppTouch.min),
          child: AnimatedContainer(
            duration: instant ? Duration.zero : const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: selected ? col(context, AppColors.segmentThumb) : null,
              shape: StadiumBorder(
                side: selected && light ? const BorderSide(color: Color(0x0A000000), width: 0.5) : BorderSide.none,
              ),
              shadows: selected && light ? const [BoxShadow(color: Color(0x1F000000), offset: Offset(0, 3), blurRadius: 8)] : null,
            ),
            child: scroll ? label : FittedBox(fit: BoxFit.scaleDown, child: label),
          ),
        );
      }

      final children = [
        for (var i = 0; i < days.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          scroll ? seg(i) : Expanded(child: seg(i)),
        ],
      ];
      return Semantics(
        label: 'День',
        container: true,
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: ShapeDecoration(color: col(context, AppColors.fill), shape: const StadiumBorder()),
          child: scroll
              ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: children))
              : Row(children: children),
        ),
      );
    });
  }
}
