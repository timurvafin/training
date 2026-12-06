// Platform channel for the rest timer Live Activity (SPEC R-TMR-10), Dart side:
// lib/platform/rest_activity.dart. No App Group: all state goes in the call arguments.
//
//   show {exercise, totalMs, endsAtMs | pausedLeftMs}  start or update the one activity
//   end                                                end it (dismissed at once)
//
// Without iOS 16.2 or with Live Activities turned off in Settings the calls do nothing.

import ActivityKit
import Flutter
import Foundation

final class RestActivityPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "ru.timurv.trainingTracker/rest_activity", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RestActivityPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.2, *) else { return result(nil) }
    switch call.method {
    case "show":
      guard let args = call.arguments as? [String: Any], let state = Self.state(args) else {
        return result(FlutterError(code: "bad_args", message: "show needs exercise, totalMs, endsAtMs or pausedLeftMs", details: nil))
      }
      Task {
        await Self.show(state)
        result(nil)
      }
    case "end":
      Task {
        await Self.endAll()
        result(nil)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.2, *)
  private static func state(_ args: [String: Any]) -> RestActivityAttributes.ContentState? {
    guard let exercise = args["exercise"] as? String, let totalMs = (args["totalMs"] as? NSNumber)?.doubleValue else { return nil }
    let total = totalMs / 1000
    let now = Date()
    if let ends = (args["endsAtMs"] as? NSNumber)?.doubleValue {
      let end = Date(timeIntervalSince1970: ends / 1000)
      return .init(exercise: exercise, start: end.addingTimeInterval(-total), end: end, pausedAt: nil)
    }
    if let left = (args["pausedLeftMs"] as? NSNumber)?.doubleValue {
      // Frozen at «now» with `left` remaining: end − pausedAt = left.
      let end = now.addingTimeInterval(left / 1000)
      return .init(exercise: exercise, start: end.addingTimeInterval(-total), end: end, pausedAt: now)
    }
    return nil
  }

  /// One activity at a time: update the current one, start one if there is none.
  @available(iOS 16.2, *)
  private static func show(_ state: RestActivityAttributes.ContentState) async {
    // Over-rest from the end on: the system redraws the stale content (no app needed).
    let content = ActivityContent(state: state, staleDate: state.pausedAt == nil ? state.end : nil)
    let current = Activity<RestActivityAttributes>.activities
    if let first = current.first {
      await first.update(content)
      for extra in current.dropFirst() { await extra.end(nil, dismissalPolicy: .immediate) }
      return
    }
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      _ = try Activity.request(attributes: RestActivityAttributes(), content: content, pushType: nil)
    } catch {
      NSLog("RestActivity: request failed: \(error)")
    }
  }

  @available(iOS 16.2, *)
  private static func endAll() async {
    for activity in Activity<RestActivityAttributes>.activities {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }
}
