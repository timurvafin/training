// C-HEADER title menu «Неделя 3 · День 2 ▾» (R-SEL-1, variant C of the 2026-12-06 UI audit): one pull-down
// for the day and the week — days of the week first (current checked, completed with ✓), then the weeks.

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'set_row.dart';

class WeekMenu extends StatelessWidget {
  const WeekMenu({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final accent = col(context, AppColors.accent);
    final success = col(context, AppColors.success);
    return CupertinoMenuAnchor(
      menuChildren: [
        for (final d in c.plan.days)
          CupertinoMenuItem(
            leading: d.dayName == c.day ? const Icon(CupertinoIcons.checkmark_alt) : null,
            trailing: c.isCompleted(d.dayName) ? Icon(CupertinoIcons.checkmark_circle_fill, color: success) : null,
            onPressed: () => c.selectDay(d.dayName),
            child: Text(d.dayName, semanticsLabel: '${d.dayName}${c.isCompleted(d.dayName) ? ', завершён' : ''}'),
          ),
        const CupertinoMenuDivider(),
        for (final w in c.plan.weeks)
          CupertinoMenuItem(
            leading: w == c.week ? const Icon(CupertinoIcons.checkmark_alt) : null,
            onPressed: () => c.selectWeek(w),
            child: Text(w),
          ),
      ],
      builder: (context, menu, _) => Press(
        onTap: c.weekLoading ? null : () => menu.isOpen ? menu.close() : menu.open(),
        label: '${c.week}, ${c.day}. Сменить день или неделю',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s1),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '${c.week} · ${c.day}'),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(left: AppSpace.s1),
                  child: Icon(CupertinoIcons.chevron_down, size: AppTouch.iconSm, color: accent),
                ),
              ),
            ]),
            textAlign: TextAlign.center,
            style: AppText.headline.copyWith(color: col(context, AppColors.label), height: 1.25),
          ),
        ),
      ),
    );
  }
}
