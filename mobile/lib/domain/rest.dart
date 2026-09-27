// Rest timer duration (SPEC §7).

/// R-TMR-1: default rest when the plan has no "Отдых" value.
const defaultRestSeconds = 90;

/// R-TMR-1: rest of the set from the plan, otherwise 90 s.
int restSeconds(int? rest) => rest ?? defaultRestSeconds;

/// R-SET-3: label under the set number, e.g. `120с`.
String restLabel(int? rest) => '${restSeconds(rest)}с';

/// R-START-7: a finished rest is restored for at most this long after its end.
const restoreWindow = Duration(minutes: 10);

/// Rest timer state kept in the local draft (R-DRAFT-4, R-TMR-4).
/// Running: [endsAt] is an absolute moment, so the timer survives screen lock and restarts.
/// Paused: [endsAt] is null and [pausedLeft] holds the remainder (pause is hidden in over-rest, R-TMR-9).
class RestTimer {
  const RestTimer({
    required this.exercise,
    required this.exerciseIndex,
    required this.setIndex,
    required this.total,
    this.endsAt,
    this.pausedLeft,
  }) : assert((endsAt == null) != (pausedLeft == null));

  /// Exercise name for the dock and the notification text (R-TMR-3).
  final String exercise;
  final int exerciseIndex;
  final int setIndex;

  /// Full rest length incl. −15/+15, for the progress bar.
  final Duration total;
  final DateTime? endsAt;
  final Duration? pausedLeft;

  bool get paused => endsAt == null;

  factory RestTimer.start({required String exercise, required int exerciseIndex, required int setIndex, required int? rest, required DateTime now}) {
    final total = Duration(seconds: restSeconds(rest));
    return RestTimer(exercise: exercise, exerciseIndex: exerciseIndex, setIndex: setIndex, total: total, endsAt: now.add(total));
  }

  /// Time left; negative in over-rest (R-TMR-3 counts up).
  Duration left(DateTime now) => pausedLeft ?? endsAt!.difference(now);

  RestTimer _with({required Duration total, DateTime? endsAt, Duration? pausedLeft}) => RestTimer(
        exercise: exercise,
        exerciseIndex: exerciseIndex,
        setIndex: setIndex,
        total: total,
        endsAt: endsAt,
        pausedLeft: pausedLeft,
      );

  /// R-TMR-2: −15/+15, the remainder never drops below zero.
  RestTimer adjust(Duration delta, DateTime now) {
    final l = left(now);
    final next = l + delta < Duration.zero ? Duration.zero : l + delta;
    final t = total + (next - l);
    return paused ? _with(total: t, pausedLeft: next) : _with(total: t, endsAt: now.add(next));
  }

  /// R-TMR-2: tap on the time — pause / resume.
  RestTimer togglePause(DateTime now) =>
      paused ? _with(total: total, endsAt: now.add(pausedLeft!)) : _with(total: total, pausedLeft: left(now));

  /// R-START-7: restore after a restart when paused or ended no more than 10 minutes ago.
  bool restorable(DateTime now) => paused || -left(now) <= restoreWindow;

  Map<String, Object?> toJson() => {
        'exercise': exercise,
        'exercise_index': exerciseIndex,
        'set_index': setIndex,
        'total_ms': total.inMilliseconds,
        'ends_at_ms': endsAt?.millisecondsSinceEpoch,
        'paused_left_ms': pausedLeft?.inMilliseconds,
      };

  factory RestTimer.fromJson(Map<String, dynamic> j) {
    final ends = j['ends_at_ms'] as int?;
    final paused = j['paused_left_ms'] as int?;
    return RestTimer(
      exercise: j['exercise'] as String? ?? '',
      exerciseIndex: j['exercise_index'] as int? ?? 0,
      setIndex: j['set_index'] as int? ?? 0,
      total: Duration(milliseconds: j['total_ms'] as int? ?? 0),
      endsAt: ends == null ? null : DateTime.fromMillisecondsSinceEpoch(ends),
      pausedLeft: paused == null ? (ends == null ? Duration.zero : null) : Duration(milliseconds: paused),
    );
  }
}
