// Rest timer Live Activity data (SPEC R-TMR-10). Compiled into both Runner and RestTimerWidget:
// ActivityKit matches the activity by this type.

import ActivityKit
import Foundation

@available(iOS 16.2, *)
struct RestActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    /// Exercise name, as in the dock and the notification.
    var exercise: String
    /// Rest interval: start = end − total rest (incl. −15/+15).
    var start: Date
    var end: Date
    /// Paused: the moment the countdown froze (end − pausedAt = time left); nil while running.
    var pausedAt: Date?
  }
}
