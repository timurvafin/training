// C-BANNER: sending / just sent / read-only with «Начать заново» (R-FIN-3, R-FIN-9, R-RO-2, R-RO-4).

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'set_row.dart';

class DayBanner extends StatelessWidget {
  const DayBanner({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final text = c.banner;
    if (text == null) return const SizedBox.shrink();
    final (IconData icon, CupertinoDynamicColor color) = c.sending
        ? (CupertinoIcons.arrow_up_circle, AppColors.secondaryLabel)
        : c.justSent
            ? (CupertinoIcons.checkmark_circle_fill, AppColors.success)
            : (CupertinoIcons.lock_fill, AppColors.secondaryLabel);
    final restart = !c.sending && !c.justSent && c.readonly != null;
    final accent = col(context, AppColors.accent);
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.s2),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s3, vertical: AppSpace.s2),
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      decoration: ShapeDecoration(
        color: col(context, AppColors.surface),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(AppRadius.medium)),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpace.s2,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: AppTouch.iconMd, color: col(context, color)),
              const SizedBox(width: AppSpace.s2),
              Flexible(
                child: Text(text, style: AppText.numeric(AppText.callout).copyWith(color: col(context, AppColors.label))),
              ),
            ]),
          ),
          if (restart)
            Press(
              onTap: c.restart,
              label: 'Начать заново',
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(CupertinoIcons.arrow_counterclockwise, size: AppTouch.iconSm, color: accent),
                const SizedBox(width: AppSpace.s1),
                Flexible(child: Text('Начать заново', style: AppText.callout.copyWith(fontWeight: FontWeight.w600, color: accent))),
              ]),
            ),
        ],
      ),
    );
  }
}
