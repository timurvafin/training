// «Нет плана» (R-START-10): no `План: …` tab or a plan without weeks → how to create one, «Повторить».

import 'package:flutter/cupertino.dart';

import '../../app/controller.dart';
import '../theme.dart';
import 'full_screen.dart';

class NoPlanScreen extends StatelessWidget {
  const NoPlanScreen(this.controller, {super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) => FullScreen(children: [
        Semantics(
          liveRegion: true,
          child: const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FullIcon(CupertinoIcons.exclamationmark_triangle_fill, AppColors.danger),
            SizedBox(height: AppSpace.s4),
            FullTitle('Нет плана'),
            SizedBox(height: AppSpace.s4),
            FullText('Создай его в Claude-сессии (new-plan) и повтори.'),
          ]),
        ),
        const FullText('Открой Claude в папке проекта и запусти /new-plan — план появится вкладкой «План: …» в таблице.'),
        PrimaryButton(label: 'Повторить', icon: CupertinoIcons.arrow_clockwise, onPressed: controller.start),
      ]);
}
