// Widget-test rig: a real AppController over ApiClient(MockClient) and LocalStore on mock SharedPreferences.

import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:training_tracker/app/controller.dart';
import 'package:training_tracker/data/api.dart';
import 'package:training_tracker/data/auth.dart';
import 'package:training_tracker/data/local_store.dart';
import 'package:training_tracker/platform/rest_notifier.dart';
import 'package:training_tracker/ui/theme.dart';

import '../domain/fixtures.dart';

class FakeTokens implements TokenProvider {
  int interactive = 0;

  /// While set, the silent token waits for it (a hanging Google sign-in).
  Future<void>? gate;
  @override
  Future<String> token({bool interactive = false}) async {
    if (interactive) this.interactive++;
    if (!interactive) await gate;
    return 'tok';
  }
}

class FakeNotifier implements RestNotifier, NotificationPermission {
  bool isDenied = false;
  int opened = 0;
  @override
  Future<void> schedule(DateTime at, String text) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<bool> denied() async => isDenied;
  @override
  Future<void> openSettings() async => opened++;
}

class FakeHaptics implements Haptics {
  final log = <String>[];
  @override
  void tap() => log.add('tap');
  @override
  void selection() => log.add('selection');
  @override
  void restEnd() => log.add('restEnd');
  @override
  void success() => log.add('success');
}

/// Server state behind the MockClient.
class Server {
  List<String> plans = ['fullbody', 'Восстановление'];
  Map<String, dynamic> plan = planJson;

  /// Fact per week: `{day: fact}`.
  final fact = <String, Map<String, dynamic>>{};

  /// action → error code answered as `{ok:false}`; 'offline' throws a ClientException.
  final fail = <String, String>{};
  final calls = <String>[];
  final saved = <Map<String, dynamic>>[];

  /// While set, every request waits for it (to look at S-LOADING mid-flight).
  Future<void>? gate;

  Future<http.Response> handle(http.Request req) async {
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    final action = body['action'] as String;
    final args = body['args'] as List;
    calls.add(action);
    await gate;
    final f = fail[action];
    if (f == 'offline') throw http.ClientException('offline');
    if (f != null) return _json({'ok': false, 'code': f, 'error': f});
    final Object? result = switch (action) {
      'bootstrap' => {
          'plans': plans,
          'plan': {...plan, 'plan': args.isNotEmpty && plans.contains(args.first) ? args.first : plans.firstOrNull ?? ''},
          'progress': fact[(plan['weeks'] as List).last] ?? const {},
        },
      'getPlan' => {...plan, 'plan': args.first},
      'getProgress' => fact[args[1]] ?? const {},
      'saveSession' || 'saveCardio' => () {
          saved.add(args.first as Map<String, dynamic>);
          return {'ok': true, 'written': 1};
        }(),
      _ => null,
    };
    return _json({'ok': true, 'result': result});
  }

  static http.Response _json(Object o) =>
      http.Response(jsonEncode(o), 200, headers: {'content-type': 'application/json; charset=utf-8'});
}

class Rig {
  Rig(this.server, this.store);
  final Server server;
  final LocalStore store;
  final tokens = FakeTokens();
  final notifier = FakeNotifier();
  final haptics = FakeHaptics();
  late final c = AppController(
    api: ApiClient('https://x/exec', tokens, client: MockClient(server.handle)),
    store: store,
    confirm: (_) async => true,
    notifier: notifier,
    haptics: haptics,
    now: () => DateTime(2026, 9, 27, 10),
  );
}

/// [start] = false leaves the controller in Phase.loading before any request.
Future<Rig> rig({Server? server, Map<String, Object> prefs = const {}, bool start = true}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final r = Rig(server ?? Server(), await LocalStore.open());
  if (start) await r.c.start();
  return r;
}

/// iPhone-sized view ([width] × 812 pt) with [textScale] and [brightness].
Future<void> pumpHost(
  WidgetTester tester,
  Widget child, {
  double width = 375,
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = Size(width * 3, 812 * 3);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(CupertinoApp(
    theme: appTheme,
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale), platformBrightness: brightness),
      child: c!,
    ),
    home: child,
  ));
  await tester.pump();
}

/// A page with a button that opens [open] — sheets need a navigator context.
Widget opener(Future<void> Function(BuildContext) open) => CupertinoPageScaffold(
      child: Builder(
        builder: (context) => Center(
          child: CupertinoButton(onPressed: () => open(context), child: const Text('open')),
        ),
      ),
    );
