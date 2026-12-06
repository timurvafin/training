// S-ERROR «Не загрузилось» (R-START-5, R-START-6, R-SYNC-3): the block sits at the optical centre
// like S-LOADING (no jump between them), «Повторить» is pinned at the bottom.

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'full_screen.dart';

class ErrorScreen extends StatelessWidget {
  const ErrorScreen(this.controller, {super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final network = c.startError == 'Нет сети';
    return FullScreen(
      hero: true,
      footer: PrimaryButton(label: 'Повторить', icon: CupertinoIcons.arrow_clockwise, onPressed: c.start),
      children: [
        Semantics(
          liveRegion: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            network
                ? const FullIcon(CupertinoIcons.wifi_slash, AppColors.warning, centered: true)
                : const FullIcon(CupertinoIcons.exclamationmark_triangle_fill, AppColors.danger, centered: true),
            const SizedBox(height: AppSpace.s4),
            const FullTitle('Не загрузилось', align: TextAlign.center),
            const SizedBox(height: AppSpace.s2),
            FullText(network ? 'Нет сети. Проверь подключение и повтори.' : '${c.startError}.', align: TextAlign.center),
          ]),
        ),
        if (c.hasSavedDraft)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(CupertinoIcons.checkmark_circle_fill, size: AppTouch.iconSm, color: AppColors.success.resolveFrom(context)),
            const SizedBox(width: AppSpace.s2),
            Flexible(
              child: Text('Черновик сохранён на устройстве',
                  style: AppText.footnote.copyWith(color: AppColors.label.resolveFrom(context))),
            ),
          ]),
      ],
    );
  }
}
