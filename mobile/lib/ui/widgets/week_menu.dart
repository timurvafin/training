// C-HEADER week: pull-down button «Неделя 3 ▾» + plan name; menu of weeks, current one checked (decision 1).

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
    return CupertinoMenuAnchor(
      menuChildren: [
        for (final w in c.plan.weeks)
          CupertinoMenuItem(
            leading: w == c.week ? const Icon(CupertinoIcons.checkmark_alt) : null,
            onPressed: () => c.selectWeek(w),
            child: Text(w),
          ),
      ],
      builder: (context, menu, _) => Press(
        onTap: c.weekLoading ? null : () => menu.isOpen ? menu.close() : menu.open(),
        label: 'Неделя: ${c.week}, план ${c.plan.name}. Сменить неделю',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: c.week),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Icon(CupertinoIcons.chevron_down, size: AppTouch.iconSm, color: accent),
                    ),
                  ),
                ]),
                style: AppText.headline.copyWith(color: accent, height: 1.25),
              ),
              Text(
                c.plan.name,
                style: AppText.footnote.copyWith(color: col(context, AppColors.secondaryLabel), height: 1.25),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
