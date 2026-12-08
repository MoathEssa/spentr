String shiftDateTime(DateTime value) {
  final date = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)} '
      '${two(date.hour)}:${two(date.minute)}';
}

String shiftDuration(Duration duration) {
  final minutes = duration.inMinutes;
  return '${minutes ~/ 60}h ${minutes % 60}m';
}

/// A running clock such as `01:23:45`.
String shiftClock(Duration duration) {
  final safe = duration.isNegative ? Duration.zero : duration;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(safe.inHours)}:${two(safe.inMinutes.remainder(60))}:'
      '${two(safe.inSeconds.remainder(60))}';
}
