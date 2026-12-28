/// Represents an independent kitchen countdown timer anchored to a real wall-clock [endTime].
///
/// Using [endTime] guarantees accurate remaining-time calculation even when the app is
/// backgrounded or the device screen is locked.
class CookTimer {
  const CookTimer({
    required this.id,
    required this.label,
    required this.totalDuration,
    required this.pausedRemaining,
    required this.isRunning,
    required this.isFinished,
    this.endTime,
    this.stepNumber,
    this.durationTag = '',
  });

  /// Unique positive 32-bit ID also used to schedule/cancel its local notification.
  final int id;

  /// Human-readable name (e.g. "Arroz", "Salsa", or "Paso 2 · 15 min").
  final String label;

  /// Optional 1-indexed recipe step number when created from an auto-detected step timer.
  final int? stepNumber;

  /// Compact duration badge (e.g. "15 min").
  final String durationTag;

  final Duration totalDuration;

  /// Real wall-clock timestamp when this timer finishes (non-null while running).
  final DateTime? endTime;

  /// Remaining duration saved while paused (or [Duration.zero] when finished).
  final Duration pausedRemaining;

  final bool isRunning;
  final bool isFinished;

  /// Creates and starts a new timer anchored to `now.add(duration)`.
  factory CookTimer.start({
    required int id,
    required String label,
    required Duration duration,
    required DateTime now,
    int? stepNumber,
    String durationTag = '',
  }) {
    final safeDuration = duration <= Duration.zero
        ? const Duration(seconds: 1)
        : duration;
    return CookTimer(
      id: id,
      label: label.trim().isEmpty ? 'Timer' : label.trim(),
      stepNumber: stepNumber,
      durationTag: durationTag,
      totalDuration: safeDuration,
      endTime: now.add(safeDuration),
      pausedRemaining: safeDuration,
      isRunning: true,
      isFinished: false,
    );
  }

  /// Calculates the real remaining duration at [now] using [endTime] when running.
  /// Rounds up partial seconds so `2.4s` renders as `00:03` and `<= 0` renders as `00:00`.
  Duration remainingAt(DateTime now) {
    if (isFinished) return Duration.zero;
    if (!isRunning || endTime == null) {
      return pausedRemaining.isNegative ? Duration.zero : pausedRemaining;
    }
    final diff = endTime!.difference(now);
    if (diff <= Duration.zero) return Duration.zero;
    final wholeSeconds = (diff.inMilliseconds + 999) ~/ 1000;
    return Duration(seconds: wholeSeconds);
  }

  /// Returns `true` if a running timer has reached or passed [endTime] at [now].
  bool hasExpiredAt(DateTime now) {
    if (!isRunning || isFinished || endTime == null) return false;
    return !endTime!.isAfter(now);
  }

  /// Pauses the timer at [now], freezing its remaining duration and clearing [endTime].
  CookTimer pause(DateTime now) {
    if (!isRunning || isFinished) return this;
    final remaining = remainingAt(now);
    if (remaining <= Duration.zero) {
      return markFinished();
    }
    return CookTimer(
      id: id,
      label: label,
      stepNumber: stepNumber,
      durationTag: durationTag,
      totalDuration: totalDuration,
      endTime: null,
      pausedRemaining: remaining,
      isRunning: false,
      isFinished: false,
    );
  }

  /// Resumes a paused timer from [now], computing a fresh [endTime].
  CookTimer resume(DateTime now) {
    if (isRunning || isFinished) return this;
    final remaining = pausedRemaining > Duration.zero
        ? pausedRemaining
        : totalDuration;
    return CookTimer(
      id: id,
      label: label,
      stepNumber: stepNumber,
      durationTag: durationTag,
      totalDuration: totalDuration,
      endTime: now.add(remaining),
      pausedRemaining: remaining,
      isRunning: true,
      isFinished: false,
    );
  }

  /// Resets the timer back to [totalDuration], optionally restarting immediately.
  CookTimer reset({required DateTime now, bool autoStart = false}) {
    return CookTimer(
      id: id,
      label: label,
      stepNumber: stepNumber,
      durationTag: durationTag,
      totalDuration: totalDuration,
      endTime: autoStart ? now.add(totalDuration) : null,
      pausedRemaining: totalDuration,
      isRunning: autoStart,
      isFinished: false,
    );
  }

  /// Marks this timer as completed with zero remaining duration.
  CookTimer markFinished() {
    return CookTimer(
      id: id,
      label: label,
      stepNumber: stepNumber,
      durationTag: durationTag,
      totalDuration: totalDuration,
      endTime: null,
      pausedRemaining: Duration.zero,
      isRunning: false,
      isFinished: true,
    );
  }

  /// Synchronizes timer state against [now]; transitions to finished if expired.
  CookTimer syncWithClock(DateTime now) {
    if (hasExpiredAt(now)) {
      return markFinished();
    }
    return this;
  }

  /// Progress in `[0.0, 1.0]` representing how much time remains at [now].
  double remainingProgressAt(DateTime now) {
    if (totalDuration.inMilliseconds <= 0) return 0.0;
    final remainingMs = remainingAt(now).inMilliseconds;
    return (remainingMs / totalDuration.inMilliseconds).clamp(0.0, 1.0);
  }
}
