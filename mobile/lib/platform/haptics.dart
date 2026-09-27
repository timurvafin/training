// R-SET-UI-3 via the SDK; HapticFeedback respects the iOS "System Haptics" setting.
// The ⚙ mute is applied by the controller (restEnd is not called when muted).

import 'package:flutter/services.dart';

import '../app/controller.dart';

class SystemHaptics implements Haptics {
  const SystemHaptics();

  @override
  void tap() => HapticFeedback.lightImpact();

  @override
  void selection() => HapticFeedback.selectionClick();

  /// Sound comes from N-REST (presentSound in the foreground): the SDK has no iOS alert sound.
  @override
  void restEnd() => HapticFeedback.warningNotification();

  @override
  void success() => HapticFeedback.successNotification();
}
