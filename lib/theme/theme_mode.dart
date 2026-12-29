import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Browser storage is shared by every app on the same server, hence the prefix.
const _key = 'portal_theme_mode';

/// The choice stored on this device. Read before the app starts, so it does
/// not open in the wrong theme first.
Future<ThemeMode> loadThemeMode() async {
  final prefs = await SharedPreferences.getInstance();
  return ThemeMode.values.asNameMap()[prefs.getString(_key)] ??
      ThemeMode.system;
}

/// Overridden in main.dart with [loadThemeMode].
final savedThemeModeProvider = Provider<ThemeMode>((_) => ThemeMode.system);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(savedThemeModeProvider);

  Future<void> set(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
