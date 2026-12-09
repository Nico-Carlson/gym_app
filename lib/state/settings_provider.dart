// lib/state/settings_provider.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sex used to pick the strength-standard tables. Null = not chosen yet.
enum Sex { male, female }

/// App preferences that are not about weight units (those stay in
/// [WorkoutProvider] because the whole UI converts through them).
///
/// Values persist in `shared_preferences`. If storage fails the app still
/// works; the choice just won't survive a restart.
class SettingsProvider extends ChangeNotifier {
  static const _kTheme = 'theme_mode';
  static const _kTarget = 'weekly_target';
  static const _kRepMin = 'default_rep_min';
  static const _kRepMax = 'default_rep_max';
  static const _kMuscleMin = 'muscle_sets_min';
  static const _kMuscleMax = 'muscle_sets_max';
  static const _kSex = 'sex';

  /// Allowed range for [weeklyTarget].
  static const int minWeeklyTarget = 1;
  static const int maxWeeklyTarget = 7;

  /// Allowed range for the default rep range bounds.
  static const int minReps = 1;
  static const int maxReps = 50;

  /// Allowed range for the weekly sets-per-muscle band.
  static const int minMuscleSets = 1;
  static const int maxMuscleSets = 40;

  /// Light, dark or follow the system. Read by the app root.
  ThemeMode themeMode = ThemeMode.system;

  /// Sessions per week the lifter aims for (default 4). Used by the Metrics
  /// dashboard's engagement KPIs.
  int weeklyTarget = 4;

  /// Rep range pre-filled when creating a new exercise (default 8-12).
  /// Existing exercises keep their own range.
  int defaultRepMin = 8;
  int defaultRepMax = 12;

  /// Weekly working-set band per muscle (default 5-20).
  int muscleSetsMin = 5;
  int muscleSetsMax = 20;

  /// Sex for strength-standard tables. Null until the user chooses one.
  Sex? sex;

  /// Loads saved preferences. Call once at startup.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kTheme);
      themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => ThemeMode.system,
      );
      weeklyTarget = (prefs.getInt(_kTarget) ?? 4)
          .clamp(minWeeklyTarget, maxWeeklyTarget)
          .toInt();
      defaultRepMin = (prefs.getInt(_kRepMin) ?? 8)
          .clamp(minReps, maxReps)
          .toInt();
      defaultRepMax = (prefs.getInt(_kRepMax) ?? 12)
          .clamp(minReps, maxReps)
          .toInt();
      if (defaultRepMax < defaultRepMin) defaultRepMax = defaultRepMin;
      muscleSetsMin = (prefs.getInt(_kMuscleMin) ?? 5)
          .clamp(minMuscleSets, maxMuscleSets)
          .toInt();
      muscleSetsMax = (prefs.getInt(_kMuscleMax) ?? 20)
          .clamp(minMuscleSets, maxMuscleSets)
          .toInt();
      if (muscleSetsMax < muscleSetsMin) muscleSetsMax = muscleSetsMin;
    } catch (_) {
      // Keep the defaults.
    }
    notifyListeners();
  }

  /// Switches the theme and remembers the choice.
  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == themeMode) return;
    themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kTheme, mode.name);
    } catch (_) {}
  }

  /// Sets the weekly session target (clamped to 1-7) and remembers it.
  Future<void> setWeeklyTarget(int value) async {
    final next = value.clamp(minWeeklyTarget, maxWeeklyTarget).toInt();
    if (next == weeklyTarget) return;
    weeklyTarget = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kTarget, next);
    } catch (_) {}
  }

  /// Sets the default minimum reps. Raises the maximum too if it would end
  /// up below the minimum.
  Future<void> setDefaultRepMin(int value) async {
    final next = value.clamp(minReps, maxReps).toInt();
    if (next == defaultRepMin) return;
    defaultRepMin = next;
    if (defaultRepMax < next) defaultRepMax = next;
    notifyListeners();
    await _saveRepRange();
  }

  /// Sets the default maximum reps. Lowers the minimum too if it would end
  /// up above the maximum.
  Future<void> setDefaultRepMax(int value) async {
    final next = value.clamp(minReps, maxReps).toInt();
    if (next == defaultRepMax) return;
    defaultRepMax = next;
    if (defaultRepMin > next) defaultRepMin = next;
    notifyListeners();
    await _saveRepRange();
  }

  /// Persists both bounds together.
  Future<void> _saveRepRange() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kRepMin, defaultRepMin);
      await prefs.setInt(_kRepMax, defaultRepMax);
    } catch (_) {}
  }

  /// Sets the minimum weekly sets. Raises the maximum if needed.
  Future<void> setMuscleSetsMin(int value) async {
    final next = value.clamp(minMuscleSets, maxMuscleSets).toInt();
    if (next == muscleSetsMin) return;
    muscleSetsMin = next;
    if (muscleSetsMax < next) muscleSetsMax = next;
    notifyListeners();
    await _saveMuscleBand();
  }

  /// Sets the maximum weekly sets. Lowers the minimum if needed.
  Future<void> setMuscleSetsMax(int value) async {
    final next = value.clamp(minMuscleSets, maxMuscleSets).toInt();
    if (next == muscleSetsMax) return;
    muscleSetsMax = next;
    if (muscleSetsMin > next) muscleSetsMin = next;
    notifyListeners();
    await _saveMuscleBand();
  }

  Future<void> _saveMuscleBand() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kMuscleMin, muscleSetsMin);
      await prefs.setInt(_kMuscleMax, muscleSetsMax);
    } catch (_) {}
  }

  /// Sets the sex used for strength standards and remembers it.
  Future<void> setSex(Sex value) async {
    if (value == sex) return;
    sex = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSex, value.name);
    } catch (_) {}
  }
}