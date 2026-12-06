// C-SYNC: one status/error line in the sticky top (R-SYNC-1…4, decision 7).

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'set_row.dart';

class SyncLineView extends StatelessWidget {
  const SyncLineView({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.sync;
    if (s.kind == SyncKind.hidden) return const SizedBox.shrink();
    final still = MediaQuery.disableAnimationsOf(context);
    final (IconData? icon, CupertinoDynamicColor color) = switch (s.kind) {
      SyncKind.sending => (still ? CupertinoIcons.arrow_up_circle : null, AppColors.secondaryLabel),
      SyncKind.sent => (CupertinoIcons.checkmark_circle_fill, AppColors.success),
      SyncKind.offline => (CupertinoIcons.wifi_slash, AppColors.warning),
      SyncKind.hint => (CupertinoIcons.lightbulb_fill, AppColors.secondaryLabel),
      SyncKind.staleDraft => (CupertinoIcons.exclamationmark_triangle_fill, AppColors.warning),
      // Unobtrusive: the draft is safe, nothing to do yet (R-SYNC-1).
      SyncKind.offlineDraft => (CupertinoIcons.wifi_slash, AppColors.secondaryLabel),
      _ => (CupertinoIcons.exclamationmark_triangle_fill, AppColors.danger),
    };
    final c = col(context, color);
    // The icon already says «✓».
    final text = s.kind == SyncKind.sent ? s.text.replaceAll(' ✓', '') : s.text;
    Widget action(String label, IconData? icon, VoidCallback onTap) => Press(
          onTap: onTap,
          label: label,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s1),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) Icon(icon, size: AppTouch.iconSm, color: col(context, AppColors.accent)),
              if (icon != null) const SizedBox(width: AppSpace.s1),
              Flexible(
                child: Text(label,
                    style: AppText.subheadline.copyWith(fontWeight: FontWeight.w600, color: col(context, AppColors.accent))),
              ),
            ]),
          ),
        );
    return Semantics(
      liveRegion: true,
      container: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpace.s1),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpace.s2,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon == null)
                  CupertinoActivityIndicator(radius: 8, color: c)
                else
                  Icon(icon, size: AppTouch.iconSm, color: c),
                const SizedBox(width: AppSpace.s2),
                Flexible(child: Text(text, style: AppText.subheadline.copyWith(color: c))),
              ]),
              if (s.canRetry) action('Повторить', CupertinoIcons.arrow_clockwise, controller.retry),
              if (s.kind == SyncKind.staleDraft) action('Удалить', null, controller.deleteStaleDraft),
            ],
          ),
        ),
      ),
    );
  }
}
