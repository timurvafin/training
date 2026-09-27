import 'package:flutter/cupertino.dart';

import 'ui/theme.dart';

void main() => runApp(const App());

/// Placeholder shell until the screens land.
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return const CupertinoApp(
      theme: appTheme,
      home: CupertinoPageScaffold(child: Center(child: Text('Тренировки', style: AppText.largeTitle))),
    );
  }
}
