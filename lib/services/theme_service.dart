import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ThemeService {
  static final ThemeService _instance = ThemeService._internal();
  factory ThemeService() => _instance;
  ThemeService._internal();

  static const String _storageKey = 'nirbhay_app_theme_mode';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier<ThemeMode>(
    ThemeMode.light,
  );

  bool get isDarkMode => themeModeNotifier.value == ThemeMode.dark;

  Future<void> init() async {
    try {
      final savedTheme = await _storage.read(key: _storageKey);
      if (savedTheme == 'dark') {
        themeModeNotifier.value = ThemeMode.dark;
      } else {
        themeModeNotifier.value = ThemeMode.light;
      }
    } catch (_) {
      themeModeNotifier.value = ThemeMode.light;
    }
  }

  Future<void> toggleTheme() async {
    final newMode = themeModeNotifier.value == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    themeModeNotifier.value = newMode;
    try {
      await _storage.write(
        key: _storageKey,
        value: newMode == ThemeMode.dark ? 'dark' : 'light',
      );
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeModeNotifier.value = mode;
    try {
      await _storage.write(
        key: _storageKey,
        value: mode == ThemeMode.dark ? 'dark' : 'light',
      );
    } catch (_) {}
  }
}
