// S-ERROR «Не загрузилось» (R-START-5, R-START-6, R-SYNC-3).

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
      footer: PrimaryButton(label: 'Повторить', icon: CupertinoIcons.arrow_clockwise, onPressed: c.start),
      children: [
        Semantics(
          liveRegion: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            network
                ? const FullIcon(CupertinoIcons.wifi_slash, AppColors.warning)
                : const FullIcon(CupertinoIcons.exclamationmark_triangle_fill, AppColors.danger),
            const SizedBox(height: AppSpace.s4),
            const FullTitle('Не загрузилось'),
            const SizedBox(height: AppSpace.s4),
            FullText(network ? 'Нет сети. Проверь подключение и повтори.' : '${c.startError}.'),
          ]),
        ),
        if (c.hasSavedDraft)
          Row(children: [
            Icon(CupertinoIcons.checkmark_circle_fill, size: AppTouch.iconMd, color: AppColors.success.resolveFrom(context)),
            const SizedBox(width: AppSpace.s2),
            Expanded(
              child: Text('Черновик сохранён на устройстве',
                  style: AppText.callout.copyWith(color: AppColors.label.resolveFrom(context))),
            ),
          ]),
      ],
    );
  }
}
