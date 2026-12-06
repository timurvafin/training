// Rest timer Live Activity: lock screen and Dynamic Island (SPEC R-TMR-10, HIG Live Activities).
// The countdown is drawn by the system (Text(timerInterval:)), the app only starts/updates/ends it.
// After the end (staleDate = end) the system redraws it as over-rest: «Отдых окончен», counting up.

import ActivityKit
import SwiftUI
import WidgetKit

@main
struct RestTimerWidgetBundle: WidgetBundle {
  var body: some Widget {
    RestTimerLiveActivity()
  }
}

/// Amber of the over-rest bar in the app (R-TMR-3).
private let overrestColor = Color.orange

struct RestTimerLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: RestActivityAttributes.self) { context in
      LockScreenView(state: context.state, over: isOver(context))
        .padding(16)
        .activityBackgroundTint(nil)
    } dynamicIsland: { context in
      let state = context.state
      let over = isOver(context)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label(over ? "Отдых окончен" : "Отдых", systemImage: "timer")
            .font(.subheadline)
            .foregroundStyle(over ? overrestColor : .secondary)
            .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          TimerText(state: state, over: over)
            .font(.title2.weight(.semibold))
            .frame(maxWidth: 96, alignment: .trailing)
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 8) {
            Text(state.exercise).font(.headline).lineLimit(1)
            RestProgress(state: state, over: over)
          }
          .padding(.horizontal, 4)
        }
      } compactLeading: {
        Image(systemName: "timer").foregroundStyle(over ? overrestColor : .accentColor)
      } compactTrailing: {
        TimerText(state: state, over: over)
          .frame(maxWidth: 52)
      } minimal: {
        TimerText(state: state, over: over)
          .font(.caption2)
          .frame(maxWidth: 40)
      }
    }
  }

  /// Over-rest: the system marks the content stale at its staleDate (= end); the date check
  /// covers a redraw that comes without the stale flag.
  private func isOver(_ context: ActivityViewContext<RestActivityAttributes>) -> Bool {
    context.state.pausedAt == nil && (context.isStale || context.state.end <= Date())
  }
}

private struct LockScreenView: View {
  let state: RestActivityAttributes.ContentState
  let over: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(over ? "Отдых окончен" : (state.pausedAt != nil ? "Пауза" : "Отдых"))
            .font(.subheadline)
            .foregroundStyle(over ? overrestColor : .secondary)
          Text(state.exercise).font(.headline).lineLimit(1)
        }
        Spacer(minLength: 12)
        TimerText(state: state, over: over)
          .font(.system(size: 40, weight: .semibold))
          .frame(maxWidth: 140, alignment: .trailing)
      }
      RestProgress(state: state, over: over)
    }
  }
}

/// M:SS left, frozen on pause; in over-rest +M:SS since the end.
private struct TimerText: View {
  let state: RestActivityAttributes.ContentState
  let over: Bool

  var body: some View {
    Group {
      if over {
        HStack(spacing: 0) {
          Text("+")
          Text(state.end, style: .timer)
        }
        .foregroundStyle(overrestColor)
      } else {
        Text(timerInterval: state.start...state.end, pauseTime: state.pausedAt, countsDown: true, showsHours: false)
      }
    }
    .monospacedDigit()
    .multilineTextAlignment(.trailing)
  }
}

private struct RestProgress: View {
  let state: RestActivityAttributes.ContentState
  let over: Bool

  var body: some View {
    if over {
      ProgressView(value: 1).tint(overrestColor)
    } else if let paused = state.pausedAt {
      let total = state.end.timeIntervalSince(state.start)
      let left = state.end.timeIntervalSince(paused)
      ProgressView(value: total > 0 ? max(0, min(1, left / total)) : 0)
    } else {
      ProgressView(timerInterval: state.start...state.end, countsDown: true) {
        EmptyView()
      } currentValueLabel: {
        EmptyView()
      }
    }
  }
}
