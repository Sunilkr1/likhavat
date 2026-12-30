import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../notes/domain/notes_filter.dart';
import '../domain/app_settings.dart';

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends Notifier<AppSettings> {
  static const _theme = 'theme_mode';
  static const _sort = 'sort';
  static const _appLock = 'app_lock';
  static const _fingerDrawing = 'finger_drawing';
  static const _pageLocked = 'page_locked';
  static const _smartScript = 'smart_script';
  static const _searchInk = 'search_ink';

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    const defaults = AppSettings();
    return AppSettings(
      themeMode:
          ThemeMode.values.asNameMap()[prefs.getString(_theme)] ??
          defaults.themeMode,
      sort:
          NotesSort.values.asNameMap()[prefs.getString(_sort)] ?? defaults.sort,
      appLock: prefs.getBool(_appLock) ?? defaults.appLock,
      fingerDrawing: prefs.getBool(_fingerDrawing) ?? defaults.fingerDrawing,
      pageLocked: prefs.getBool(_pageLocked) ?? defaults.pageLocked,
      smartScript: prefs.getBool(_smartScript) ?? defaults.smartScript,
      searchInk: prefs.getBool(_searchInk) ?? defaults.searchInk,
    );
  }

  Future<void> update(AppSettings settings) async {
    state = settings;
    final prefs = ref.read(sharedPreferencesProvider);
    await Future.wait([
      prefs.setString(_theme, settings.themeMode.name),
      prefs.setString(_sort, settings.sort.name),
      prefs.setBool(_appLock, settings.appLock),
      prefs.setBool(_fingerDrawing, settings.fingerDrawing),
      prefs.setBool(_pageLocked, settings.pageLocked),
      prefs.setBool(_smartScript, settings.smartScript),
      prefs.setBool(_searchInk, settings.searchInk),
    ]);
  }
}
