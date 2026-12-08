// lib/main.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'data/workout_repository.dart';
import 'screens/home_menu.dart';
import 'state/settings_provider.dart';
import 'state/workout_provider.dart';
import 'theme.dart';

/// Entry point: prepares the database factory, then starts the app with the
/// workout and settings providers available everywhere.
void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // sqflite only works out of the box on Android/iOS/macOS. On desktop
  // (handy for fast dev runs) it needs the FFI implementation.
  if (Platform.isLinux || Platform.isWindows) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => WorkoutProvider(WorkoutRepository())..init(),
        ),
        ChangeNotifierProvider(create: (_) => SettingsProvider()..init()),
      ],
      child: const GymApp(),
    ),
  );
}

/// The root widget: applies the theme and the user's light/dark choice.
class GymApp extends StatelessWidget {
  const GymApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Rebuild the app only when the theme mode changes.
    final themeMode = context.select<SettingsProvider, ThemeMode>(
      (s) => s.themeMode,
    );

    return MaterialApp(
      title: 'Overload',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: themeMode,
      home: const HomeMenu(),
    );
  }
}
