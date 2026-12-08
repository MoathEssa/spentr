enum SessionStatus { running, paused }

/// The shift currently being timed. Saved to shared_preferences on every
/// change so it survives the app being closed or the phone rebooting.
///
/// Elapsed time is always derived from the stored timestamps, never counted
/// by a ticker.
class ActiveSession {
  const ActiveSession({
    this.id,
    required this.start,
    required this.status,
    this.accumulatedMs = 0,
    this.segmentStart,
    this.note = '',
    this.client = '',
    this.project = '',
  });

  /// Becomes the saved shift's `serverId`, so a session that was already
  /// saved can be recognised and never creates a second shift.
  final String? id;

  final DateTime start;
  final SessionStatus status;

  /// Worked milliseconds from segments that ended with a pause.
  final int accumulatedMs;

  /// Start of the current running segment; null while paused.
  final DateTime? segmentStart;

  final String note;
  final String client;
  final String project;

  bool get isRunning => status == SessionStatus.running;

  /// Client and project as shift tags. Commas separate tags, as in the
  /// manual shift form. The server accepts at most 20 (ShiftRules.cs).
  List<String> get tags => '$client,$project'
      .split(',')
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toSet()
      .take(20)
      .toList();

  /// Worked time at [now]: banked segments plus the live one. A phone clock
  /// moved backwards never makes the live segment negative.
  Duration workedAt(DateTime now) {
    final live = isRunning && segmentStart != null
        ? now.difference(segmentStart!).inMilliseconds
        : 0;
    return Duration(milliseconds: accumulatedMs + (live < 0 ? 0 : live));
  }

  /// Banks the live segment. Pausing a paused session changes nothing.
  ActiveSession pausedAt(DateTime now) => isRunning
      ? _copy(
          status: SessionStatus.paused,
          accumulatedMs: workedAt(now).inMilliseconds,
          segmentStart: null,
        )
      : this;

  /// Starts a new segment. Continuing a running session changes nothing.
  ActiveSession continuedAt(DateTime now) => isRunning
      ? this
      : _copy(
          status: SessionStatus.running,
          accumulatedMs: accumulatedMs,
          segmentStart: now,
        );

  ActiveSession withDetails({String? note, String? client, String? project}) =>
      _copy(
        status: status,
        accumulatedMs: accumulatedMs,
        segmentStart: segmentStart,
        note: note,
        client: client,
        project: project,
      );

  ActiveSession _copy({
    required SessionStatus status,
    required int accumulatedMs,
    required DateTime? segmentStart,
    String? note,
    String? client,
    String? project,
  }) =>
      ActiveSession(
        id: id,
        start: start,
        status: status,
        accumulatedMs: accumulatedMs,
        segmentStart: segmentStart,
        note: note ?? this.note,
        client: client ?? this.client,
        project: project ?? this.project,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'start': start.millisecondsSinceEpoch,
        'status': status.name,
        'accumulatedMs': accumulatedMs,
        'segmentStart': segmentStart?.millisecondsSinceEpoch,
        'note': note,
        'client': client,
        'project': project,
      };

  factory ActiveSession.fromJson(Map<String, Object?> json) {
    final segmentStart = json['segmentStart'] as int?;
    return ActiveSession(
      id: json['id'] as String?,
      start: DateTime.fromMillisecondsSinceEpoch(json['start'] as int),
      status: SessionStatus.values.byName(json['status'] as String),
      accumulatedMs: json['accumulatedMs'] as int,
      segmentStart: segmentStart == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(segmentStart),
      note: json['note'] as String,
      client: json['client'] as String,
      project: json['project'] as String,
    );
  }
}
