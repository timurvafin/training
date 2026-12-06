// R-SYNC-1 offline line: network reachability from connectivity_plus as «online» events.
// It reports an interface, not that Apps Script answers; the send still decides (R-SYNC-2).

import 'package:connectivity_plus/connectivity_plus.dart';

/// The current state first, then every change; true = some network interface is up.
Stream<bool> networkStatus() async* {
  final c = Connectivity();
  bool online(List<ConnectivityResult> r) => r.any((x) => x != ConnectivityResult.none);
  try {
    yield online(await c.checkConnectivity());
  } catch (_) {
    // No answer from the plugin: say nothing until the first change.
  }
  yield* c.onConnectivityChanged.map(online);
}
