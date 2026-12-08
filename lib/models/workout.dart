// lib/models/workout.dart

/// One gym session.
///
/// [date] is when it started. [endedAt] is set when the user taps Finish; it
/// is null while the workout is in progress and for sessions logged before
/// the timer existed.
class Workout {
  final int? id;
  final DateTime date; // stored as ms
  final String splitName; // push/pull/legs
  final String? notes;
  final DateTime? endedAt; // stored as ms

  const Workout({
    this.id,
    required this.date,
    required this.splitName,
    this.notes,
    this.endedAt,
  });

  /// Time spent training, or null if the workout has no end time (or the
  /// start date was edited to after the end).
  Duration? get duration {
    final end = endedAt;
    if (end == null || end.isBefore(date)) return null;
    return end.difference(date);
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'date': date.millisecondsSinceEpoch,
    'split_name': splitName,
    'notes': notes,
    'ended_at': endedAt?.millisecondsSinceEpoch,
  };

  factory Workout.fromMap(Map<String, Object?> m) => Workout(
    id: m['id'] as int?,
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    splitName: m['split_name'] as String,
    notes: m['notes'] as String?,
    // Rows from before schema v4 have no column: no end time.
    endedAt: m['ended_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(m['ended_at'] as int),
  );

  Workout copyWith({
    int? id,
    DateTime? date,
    String? splitName,
    String? notes,
    DateTime? endedAt,
  }) => Workout(
    id: id ?? this.id,
    date: date ?? this.date,
    splitName: splitName ?? this.splitName,
    notes: notes ?? this.notes,
    endedAt: endedAt ?? this.endedAt,
  );
} // end of Workout
