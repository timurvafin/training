import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app/controller.dart';
import 'data/api.dart';
import 'data/auth.dart';
import 'data/local_store.dart';
import 'platform/haptics.dart';
import 'platform/rest_notifier.dart';
import 'ui/confirm.dart';
import 'ui/day_screen.dart';
import 'ui/screens/error_screen.dart';
import 'ui/screens/loading_screen.dart';
import 'ui/screens/no_plan_screen.dart';
import 'ui/screens/sign_in_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final navigator = GlobalKey<NavigatorState>();
  final controller = AppController(
    api: ApiClient(execUrlFromEnv, GoogleTokenProvider()),
    store: await LocalStore.open(),
    confirm: confirmer(navigator),
    notifier: LocalRestNotifier(),
    haptics: const SystemHaptics(),
  );
  WidgetsBinding.instance.addObserver(controller);
  runApp(App(controller: controller, navigatorKey: navigator));
  unawaited(controller.start());
}

class App extends StatefulWidget {
  const App({super.key, required this.controller, this.navigatorKey});
  final AppController controller;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  Timer? _ticker;

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_syncTicker);
    _syncTicker();
  }

  /// The dock redraws every second only while a rest timer exists.
  void _syncTicker() {
    if (c.timer != null) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => c.tick());
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    c.removeListener(_syncTicker);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoApp(
        navigatorKey: widget.navigatorKey,
        title: 'Тренировки',
        theme: appTheme,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: const [GlobalCupertinoLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: ListenableBuilder(
          listenable: c,
          builder: (context, _) => switch (c.phase) {
            Phase.loading => LoadingScreen(c),
            Phase.error => ErrorScreen(c),
            Phase.signIn => SignInScreen(c),
            Phase.noPlan => NoPlanScreen(c),
            Phase.ready => DayScreen(c),
          },
        ),
      );
}
