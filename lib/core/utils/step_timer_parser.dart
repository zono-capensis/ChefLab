/// A cooking duration automatically detected from an instruction step.
class DetectedStepTimer {
  const DetectedStepTimer({
    required this.duration,
    required this.matchedText,
  });

  final Duration duration;
  final String matchedText;

  /// Human-friendly compact duration label for timer chips (e.g. `15 min`, `45 s`, `1 h 30 min`).
  String get compactLabel {
    final totalSeconds = duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    final parts = <String>[];
    if (hours > 0) parts.add('$hours h');
    if (minutes > 0) parts.add('$minutes min');
    if (seconds > 0 && hours == 0) parts.add('$seconds s');
    return parts.isEmpty ? '0 s' : parts.join(' ');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DetectedStepTimer && duration == other.duration;

  @override
  int get hashCode => duration.hashCode;
}

/// Formats a countdown [duration] as `MM:SS` (or `HH:MM:SS` when >= 1 hour).
String formatCountdownClock(Duration duration) {
  final clampedSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  final hours = clampedSeconds ~/ 3600;
  final minutes = (clampedSeconds % 3600) ~/ 60;
  final seconds = clampedSeconds % 60;

  String twoDigits(int n) => n.toString().padLeft(2, '0');
  if (hours > 0) {
    return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
  }
  return '${twoDigits(minutes)}:${twoDigits(seconds)}';
}

/// Extracts cooking durations from Spanish and English instruction text.
///
/// Supports:
/// - Compound durations: `1 hora y 30 minutos`, `1 hour 20 mins`, `2 min 30 seg`
/// - Ranges: `10-15 minutos`, `3 a 5 min`, `20 to 25 minutes` (uses lower bound)
/// - Single durations with integer or decimal values: `15 minutos`, `5 min`,
///   `30 segundos`, `45 seg`, `1.5 horas`, `2 h`, `10 mins`, `20 secs`, `2 hr`
List<DetectedStepTimer> detectStepTimers(String stepText) {
  if (stepText.trim().isEmpty) return const [];

  final consumedSpans = <({int start, int end})>[];
  final found = <({int start, DetectedStepTimer timer})>[];

  bool overlapsConsumed(int start, int end) {
    for (final span in consumedSpans) {
      if (start < span.end && end > span.start) {
        return true;
      }
    }
    return false;
  }

  // 1. Compound durations: hours + minutes, or minutes + seconds.
  final compoundRegex = RegExp(
    r'(?<![\d.,])(\d+(?:[.,]\d+)?)\s*(horas?|hours?|hrs?|h|minutos?|minutes?|mins?|min)(?![a-zA-ZáéíóúñÁÉÍÓÚÑ])\.?\s*(?:y|and|,)?\s*(\d+(?:[.,]\d+)?)\s*(minutos?|minutes?|mins?|min|segundos?|seconds?|secs?|segs?|sec|seg)(?![a-zA-ZáéíóúñÁÉÍÓÚÑ])\.?',
    caseSensitive: false,
  );

  for (final match in compoundRegex.allMatches(stepText)) {
    final value1 = _parseNumber(match.group(1));
    final unit1 = _parseUnit(match.group(2));
    final value2 = _parseNumber(match.group(3));
    final unit2 = _parseUnit(match.group(4));
    if (value1 == null || unit1 == null || value2 == null || unit2 == null) {
      continue;
    }
    // Only treat as compound when the second unit is strictly smaller than the first.
    if (unit1.order <= unit2.order) continue;

    final totalSeconds = (value1 * unit1.seconds + value2 * unit2.seconds)
        .round();
    if (totalSeconds <= 0) continue;

    consumedSpans.add((start: match.start, end: match.end));
    found.add((
      start: match.start,
      timer: DetectedStepTimer(
        duration: Duration(seconds: totalSeconds),
        matchedText: match.group(0)!.trim(),
      ),
    ));
  }

  // 2. Ranges (e.g. "10-15 minutos", "3 a 5 min", "20 to 25 mins").
  // Uses the lower bound so food isn't overcooked.
  final rangeRegex = RegExp(
    r'(?<![\d.,])(\d+(?:[.,]\d+)?)\s*(?:-|–|—|\ba\b|\bto\b)\s*(\d+(?:[.,]\d+)?)\s*(horas?|hours?|hrs?|h|minutos?|minutes?|mins?|min|segundos?|seconds?|secs?|segs?|sec|seg)(?![a-zA-ZáéíóúñÁÉÍÓÚÑ])\.?',
    caseSensitive: false,
  );

  for (final match in rangeRegex.allMatches(stepText)) {
    if (overlapsConsumed(match.start, match.end)) continue;
    final lower = _parseNumber(match.group(1));
    final unit = _parseUnit(match.group(3));
    if (lower == null || unit == null) continue;

    final totalSeconds = (lower * unit.seconds).round();
    if (totalSeconds <= 0) continue;

    consumedSpans.add((start: match.start, end: match.end));
    found.add((
      start: match.start,
      timer: DetectedStepTimer(
        duration: Duration(seconds: totalSeconds),
        matchedText: match.group(0)!.trim(),
      ),
    ));
  }

  // 3. Single durations (e.g. "25 minutos", "5 min", "30 seg", "2 horas", "1.5 hr").
  final singleRegex = RegExp(
    r'(?<![\d.,])(\d+(?:[.,]\d+)?)\s*(horas?|hours?|hrs?|h|minutos?|minutes?|mins?|min|segundos?|seconds?|secs?|segs?|sec|seg)(?![a-zA-ZáéíóúñÁÉÍÓÚÑ])\.?',
    caseSensitive: false,
  );

  for (final match in singleRegex.allMatches(stepText)) {
    if (overlapsConsumed(match.start, match.end)) continue;
    final value = _parseNumber(match.group(1));
    final unit = _parseUnit(match.group(2));
    if (value == null || unit == null) continue;

    final totalSeconds = (value * unit.seconds).round();
    if (totalSeconds <= 0) continue;

    consumedSpans.add((start: match.start, end: match.end));
    found.add((
      start: match.start,
      timer: DetectedStepTimer(
        duration: Duration(seconds: totalSeconds),
        matchedText: match.group(0)!.trim(),
      ),
    ));
  }

  found.sort((a, b) => a.start.compareTo(b.start));

  final unique = <DetectedStepTimer>[];
  final seenSeconds = <int>{};
  for (final item in found) {
    if (seenSeconds.add(item.timer.duration.inSeconds)) {
      unique.add(item.timer);
    }
  }
  return List<DetectedStepTimer>.unmodifiable(unique);
}

enum _TimeUnit {
  hour(3600, 3),
  minute(60, 2),
  second(1, 1);

  const _TimeUnit(this.seconds, this.order);

  final int seconds;
  final int order;
}

double? _parseNumber(String? raw) {
  if (raw == null) return null;
  return double.tryParse(raw.replaceAll(',', '.'));
}

_TimeUnit? _parseUnit(String? raw) {
  if (raw == null) return null;
  final normalized = raw.trim().toLowerCase();
  return switch (normalized) {
    'h' || 'hr' || 'hrs' || 'hora' || 'horas' || 'hour' || 'hours' =>
      _TimeUnit.hour,
    'min' || 'mins' || 'minuto' || 'minutos' || 'minute' || 'minutes' =>
      _TimeUnit.minute,
    'seg' ||
    'segs' ||
    'sec' ||
    'secs' ||
    'segundo' ||
    'segundos' ||
    'second' ||
    'seconds' => _TimeUnit.second,
    _ => null,
  };
}
