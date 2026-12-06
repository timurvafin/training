// Rest timer Live Activity over a platform channel (R-TMR-10); native side:
// ios/Runner/RestActivityPlugin.swift, views: ios/RestTimerWidget/.

import 'package:flutter/services.dart';

import '../app/controller.dart';
import '../domain/rest.dart';

class ChannelRestActivity implements RestActivity {
  ChannelRestActivity([this._channel = const MethodChannel('ru.timurv.trainingTracker/rest_activity')]);
  final MethodChannel _channel;

  /// Calls go one after another: an «end» must not overtake the «show» sent before it.
  Future<void> _last = Future.value();

  Future<void> _call(String method, [Map<String, Object?>? args]) =>
      _last = _last.then((_) => _channel.invokeMethod<void>(method, args)).catchError((Object _) {});

  @override
  Future<void> show(RestTimer timer) => _call('show', {
        'exercise': timer.exercise,
        'totalMs': timer.total.inMilliseconds,
        'endsAtMs': timer.endsAt?.millisecondsSinceEpoch,
        'pausedLeftMs': timer.pausedLeft?.inMilliseconds,
      });

  @override
  Future<void> end() => _call('end');
}
