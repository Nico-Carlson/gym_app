// lib/data/seed_exercises.dart
import '../muscles.dart';

/// One starter exercise: what it is, which muscles it trains and how.
///
/// Used in two places (see `AppDatabase.applySeedTags`):
///  * fresh install: every entry is inserted;
///  * upgrade to schema v5 (and restoring an old backup): entries are matched
///    to existing exercises BY NAME (case-insensitive) and only fill in the
///    muscle tags, equipment and body-weight fraction. Rep ranges and splits
///    of exercises you already have are never changed.
///
/// [bodyweight] lifts store only the ADDED load in each set. [bwFactor] is the
/// fraction of body weight that counts as load for volume and e1RM:
/// 1.0 pull-ups/chin-ups/dips, 0.64 push-ups (about 64% of body weight is
/// pushed in a standard push-up), 0.5 inverted rows (rough), 0.0 for moves
/// where body weight is not a useful load (leg raises, crunches, rollouts).
class SeedExercise {
  final String name;
  final String split;
  final Equipment equipment;
  final List<Muscle> primary;
  final List<Muscle> secondary;
  final int repMin;
  final int repMax;
  final bool bodyweight;
  final double bwFactor;

  const SeedExercise(
    this.name,
    this.split,
    this.equipment,
    this.primary, {
    this.secondary = const [],
    this.repMin = 8,
    this.repMax = 12,
    this.bodyweight = false,
    this.bwFactor = 1.0,
  });

  /// Column values for inserting this exercise into the `exercises` table.
  Map<String, Object?> toRow() => {
    'name': name,
    'default_split': split,
    'rep_min': repMin,
    'rep_max': repMax,
    'bodyweight': bodyweight ? 1 : 0,
    'bw_factor': bwFactor,
    'equipment': equipment.name,
  };
}

/// The starter list (86 exercises). Edit freely; existing installs only pick
/// up changes for exercises that have no muscle tags yet.
const kSeedExercises = <SeedExercise>[
  // ---- Your original exercises (names match your export exactly) ----
  SeedExercise('Bench Press', 'Push', Equipment.barbell, [Muscle.chest], secondary: [Muscle.triceps, Muscle.shoulders]),
  SeedExercise('Deadlift', 'Pull', Equipment.barbell, [Muscle.glutes, Muscle.hamstrings], secondary: [Muscle.back]),
  SeedExercise('Barbell Row', 'Pull', Equipment.barbell, [Muscle.back], secondary: [Muscle.biceps, Muscle.shoulders]),
  SeedExercise('Pull-Up', 'Pull', Equipment.bodyweight, [Muscle.back], secondary: [Muscle.biceps], bodyweight: true),
  SeedExercise('Lat Pulldown', 'Pull', Equipment.cable, [Muscle.back], secondary: [Muscle.biceps]),
  SeedExercise('Omni Direction Face Pull', 'Pull', Equipment.cable, [Muscle.shoulders], secondary: [Muscle.back]),
  SeedExercise('Squat', 'Legs', Equipment.barbell, [Muscle.quads], secondary: [Muscle.glutes]),
  SeedExercise('Romanian Deadlift', 'Legs', Equipment.barbell, [Muscle.hamstrings], secondary: [Muscle.glutes, Muscle.back]),
  SeedExercise('Leg Press', 'Legs', Equipment.machine, [Muscle.quads], secondary: [Muscle.glutes]),
  SeedExercise('Seated Leg Curl', 'Legs', Equipment.machine, [Muscle.hamstrings]),
  SeedExercise('Leg Extension', 'Legs', Equipment.machine, [Muscle.quads]),
  SeedExercise('Calf Raise', 'Legs', Equipment.machine, [Muscle.calves]),
  SeedExercise('Larsen Press', 'Push', Equipment.barbell, [Muscle.chest], secondary: [Muscle.triceps, Muscle.shoulders]),
  SeedExercise('Standing Arnold Press', 'Push', Equipment.dumbbell, [Muscle.shoulders], secondary: [Muscle.triceps]),
  SeedExercise('Press Around', 'Push', Equipment.cable, [Muscle.chest], secondary: [Muscle.shoulders]),
  SeedExercise('Cross Body Cable Y-Raise', 'Push', Equipment.cable, [Muscle.shoulders]),
  SeedExercise('Tricep Superset', 'Push', Equipment.cable, [Muscle.triceps]),
  SeedExercise('Cross Body Tricep Extension', 'Push', Equipment.cable, [Muscle.triceps]),
  SeedExercise('Chest Supported Row', 'Pull', Equipment.dumbbell, [Muscle.back], secondary: [Muscle.biceps, Muscle.shoulders]),
  SeedExercise('Bottom Half DB Pullover', 'Pull', Equipment.dumbbell, [Muscle.back], secondary: [Muscle.chest]),
  SeedExercise('EZ-Bar Bicep Curl', 'Pull', Equipment.barbell, [Muscle.biceps], secondary: [Muscle.forearms]),
  SeedExercise('Bottom Half Preacher Curl', 'Pull', Equipment.dumbbell, [Muscle.biceps]),
  SeedExercise('Walking Lunge', 'Legs', Equipment.dumbbell, [Muscle.quads], secondary: [Muscle.glutes]),
  SeedExercise('Leg Press Toe Press', 'Legs', Equipment.machine, [Muscle.calves]),
  SeedExercise('Decline Plate Crunch', 'Push', Equipment.other, [Muscle.abs]),
  SeedExercise('Stiff-Leg Deadlift', 'Legs', Equipment.barbell, [Muscle.hamstrings], secondary: [Muscle.glutes, Muscle.back]),
  SeedExercise('Leg Press Machine', 'Legs', Equipment.machine, [Muscle.quads], secondary: [Muscle.glutes]),
  SeedExercise('Glute Ham-Raise', 'Legs', Equipment.machine, [Muscle.hamstrings], secondary: [Muscle.glutes]),
  SeedExercise('Slow Eccentric Leg Extension', 'Legs', Equipment.machine, [Muscle.quads]),
  SeedExercise('Seated Calf Raise', 'Legs', Equipment.machine, [Muscle.calves]),
  SeedExercise('Hanging Leg Raise', 'Legs', Equipment.bodyweight, [Muscle.abs], bodyweight: true, bwFactor: 0.0),
  SeedExercise('Incline Barbell Press', 'Push', Equipment.barbell, [Muscle.chest], secondary: [Muscle.shoulders, Muscle.triceps]),
  SeedExercise('Machine Shoulder Press', 'Push', Equipment.machine, [Muscle.shoulders], secondary: [Muscle.triceps]),
  SeedExercise('Floor Reset Skull Crusher', 'Push', Equipment.barbell, [Muscle.triceps]),
  SeedExercise('Bent Over Cable Fly', 'Push', Equipment.cable, [Muscle.chest], secondary: [Muscle.shoulders]),
  SeedExercise('Lateral Raise', 'Push', Equipment.dumbbell, [Muscle.shoulders]),
  SeedExercise('Plate Front Raise', 'Push', Equipment.other, [Muscle.shoulders]),
  SeedExercise('Diamond Push Up', 'Push', Equipment.bodyweight, [Muscle.triceps], secondary: [Muscle.chest, Muscle.shoulders], bodyweight: true, bwFactor: 0.64),
  SeedExercise('1 Arm Half Kneeling Lat Pulldown', 'Pull', Equipment.cable, [Muscle.back], secondary: [Muscle.biceps]),
  SeedExercise('Kroc Row', 'Pull', Equipment.dumbbell, [Muscle.back], secondary: [Muscle.biceps, Muscle.forearms]),
  SeedExercise('Cable Shrug In', 'Pull', Equipment.cable, [Muscle.back], secondary: [Muscle.shoulders]),
  SeedExercise('Omni Grip Reverse Pec Dec', 'Pull', Equipment.machine, [Muscle.shoulders], secondary: [Muscle.back], repMin: 10, repMax: 12),
  SeedExercise('Overhead Cable Bicep Curl', 'Pull', Equipment.cable, [Muscle.biceps], repMin: 10, repMax: 12),
  // ---- Added starters ----
  SeedExercise('Dumbbell Bench Press', 'Push', Equipment.dumbbell, [Muscle.chest], secondary: [Muscle.triceps, Muscle.shoulders]),
  SeedExercise('Incline Dumbbell Press', 'Push', Equipment.dumbbell, [Muscle.chest], secondary: [Muscle.shoulders, Muscle.triceps]),
  SeedExercise('Machine Chest Press', 'Push', Equipment.machine, [Muscle.chest], secondary: [Muscle.triceps, Muscle.shoulders]),
  SeedExercise('Cable Crossover', 'Push', Equipment.cable, [Muscle.chest], secondary: [Muscle.shoulders], repMin: 10, repMax: 15),
  SeedExercise('Pec Deck', 'Push', Equipment.machine, [Muscle.chest], repMin: 10, repMax: 15),
  SeedExercise('Push-Up', 'Push', Equipment.bodyweight, [Muscle.chest], secondary: [Muscle.triceps, Muscle.shoulders], repMin: 10, repMax: 20, bodyweight: true, bwFactor: 0.64),
  SeedExercise('Dips', 'Push', Equipment.bodyweight, [Muscle.chest], secondary: [Muscle.triceps, Muscle.shoulders], repMin: 6, repMax: 12, bodyweight: true),
  SeedExercise('Seated Cable Row', 'Pull', Equipment.cable, [Muscle.back], secondary: [Muscle.biceps]),
  SeedExercise('T-Bar Row', 'Pull', Equipment.barbell, [Muscle.back], secondary: [Muscle.biceps, Muscle.shoulders], repMin: 6, repMax: 10),
  SeedExercise('One-Arm Dumbbell Row', 'Pull', Equipment.dumbbell, [Muscle.back], secondary: [Muscle.biceps, Muscle.forearms]),
  SeedExercise('Straight-Arm Pulldown', 'Pull', Equipment.cable, [Muscle.back], repMin: 10, repMax: 15),
  SeedExercise('Chin-Up', 'Pull', Equipment.bodyweight, [Muscle.back], secondary: [Muscle.biceps], repMin: 6, repMax: 12, bodyweight: true),
  SeedExercise('Rack Pull', 'Pull', Equipment.barbell, [Muscle.back], secondary: [Muscle.glutes, Muscle.hamstrings, Muscle.forearms], repMin: 6, repMax: 10),
  SeedExercise('Inverted Row', 'Pull', Equipment.bodyweight, [Muscle.back], secondary: [Muscle.biceps, Muscle.shoulders], repMin: 8, repMax: 15, bodyweight: true, bwFactor: 0.5),
  SeedExercise('Back Extension', 'Pull', Equipment.bodyweight, [Muscle.back], secondary: [Muscle.glutes, Muscle.hamstrings], repMin: 10, repMax: 15, bodyweight: true, bwFactor: 0.0),
  SeedExercise('Overhead Press', 'Push', Equipment.barbell, [Muscle.shoulders], secondary: [Muscle.triceps, Muscle.chest], repMin: 6, repMax: 10),
  SeedExercise('Dumbbell Shoulder Press', 'Push', Equipment.dumbbell, [Muscle.shoulders], secondary: [Muscle.triceps]),
  SeedExercise('Cable Lateral Raise', 'Push', Equipment.cable, [Muscle.shoulders], repMin: 10, repMax: 15),
  SeedExercise('Reverse Dumbbell Fly', 'Pull', Equipment.dumbbell, [Muscle.shoulders], secondary: [Muscle.back], repMin: 10, repMax: 15),
  SeedExercise('Dumbbell Curl', 'Pull', Equipment.dumbbell, [Muscle.biceps], secondary: [Muscle.forearms]),
  SeedExercise('Hammer Curl', 'Pull', Equipment.dumbbell, [Muscle.biceps], secondary: [Muscle.forearms]),
  SeedExercise('Incline Dumbbell Curl', 'Pull', Equipment.dumbbell, [Muscle.biceps], repMin: 10, repMax: 15),
  SeedExercise('Preacher Curl', 'Pull', Equipment.barbell, [Muscle.biceps]),
  SeedExercise('Cable Curl', 'Pull', Equipment.cable, [Muscle.biceps], repMin: 10, repMax: 15),
  SeedExercise('Tricep Pushdown', 'Push', Equipment.cable, [Muscle.triceps], repMin: 10, repMax: 15),
  SeedExercise('Overhead Cable Tricep Extension', 'Push', Equipment.cable, [Muscle.triceps], repMin: 10, repMax: 15),
  SeedExercise('Close-Grip Bench Press', 'Push', Equipment.barbell, [Muscle.triceps], secondary: [Muscle.chest, Muscle.shoulders], repMin: 6, repMax: 10),
  SeedExercise('Skull Crusher', 'Push', Equipment.barbell, [Muscle.triceps]),
  SeedExercise('Wrist Curl', 'Pull', Equipment.dumbbell, [Muscle.forearms], repMin: 12, repMax: 20),
  SeedExercise('Reverse Curl', 'Pull', Equipment.barbell, [Muscle.forearms], secondary: [Muscle.biceps], repMin: 10, repMax: 15),
  SeedExercise('Front Squat', 'Legs', Equipment.barbell, [Muscle.quads], secondary: [Muscle.glutes], repMin: 6, repMax: 10),
  SeedExercise('Hack Squat', 'Legs', Equipment.machine, [Muscle.quads], secondary: [Muscle.glutes]),
  SeedExercise('Bulgarian Split Squat', 'Legs', Equipment.dumbbell, [Muscle.quads], secondary: [Muscle.glutes]),
  SeedExercise('Goblet Squat', 'Legs', Equipment.dumbbell, [Muscle.quads], secondary: [Muscle.glutes]),
  SeedExercise('Lying Leg Curl', 'Legs', Equipment.machine, [Muscle.hamstrings], repMin: 10, repMax: 15),
  SeedExercise('Good Morning', 'Legs', Equipment.barbell, [Muscle.hamstrings], secondary: [Muscle.glutes, Muscle.back]),
  SeedExercise('Hip Thrust', 'Legs', Equipment.barbell, [Muscle.glutes], secondary: [Muscle.hamstrings]),
  SeedExercise('Cable Pull-Through', 'Legs', Equipment.cable, [Muscle.glutes], secondary: [Muscle.hamstrings], repMin: 10, repMax: 15),
  SeedExercise('Hip Abduction Machine', 'Legs', Equipment.machine, [Muscle.glutes], repMin: 12, repMax: 20),
  SeedExercise('Sumo Deadlift', 'Pull', Equipment.barbell, [Muscle.glutes], secondary: [Muscle.quads, Muscle.hamstrings, Muscle.back], repMin: 6, repMax: 10),
  SeedExercise('Cable Crunch', 'Legs', Equipment.cable, [Muscle.abs], repMin: 10, repMax: 15),
  SeedExercise('Ab Wheel Rollout', 'Legs', Equipment.bodyweight, [Muscle.abs], repMin: 8, repMax: 15, bodyweight: true, bwFactor: 0.0),
  SeedExercise('Crunch', 'Legs', Equipment.bodyweight, [Muscle.abs], repMin: 12, repMax: 20, bodyweight: true, bwFactor: 0.0),
];
