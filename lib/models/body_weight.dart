// lib/models/body_weight.dart

/// One entry in the body weight log (table `body_weights`).
class BodyWeight {
  const BodyWeight({this.id, required this.date, required this.weightKg});

  /// Database id; null until the entry has been saved.
  final int? id;

  /// When the lifter weighed this much.
  final DateTime date;

  /// Always kilograms; the UI converts to the chosen unit.
  final double weightKg;

  /// Builds an entry from a database row.
  factory BodyWeight.fromMap(Map<String, Object?> map) => BodyWeight(
    id: map['id'] as int?,
    date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
    weightKg: (map['weight_kg'] as num).toDouble(),
  );

  /// Column values for insert and update.
  Map<String, Object?> toMap() => {
    'id': id,
    'date': date.millisecondsSinceEpoch,
    'weight_kg': weightKg,
  };

  /// A copy with the given fields replaced.
  BodyWeight copyWith({int? id, DateTime? date, double? weightKg}) => BodyWeight(
    id: id ?? this.id,
    date: date ?? this.date,
    weightKg: weightKg ?? this.weightKg,
  );
}