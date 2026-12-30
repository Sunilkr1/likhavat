import 'package:material_ui/material_ui.dart';

import '../../notes/domain/notes_filter.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.sort = NotesSort.updated,
    this.appLock = false,
    this.fingerDrawing = true,
    this.pageLocked = false,
    this.smartScript = false,
    this.searchInk = false,
  });

  final ThemeMode themeMode;
  final NotesSort sort;
  final bool appLock;

  /// When false only a stylus draws, and fingers pan and zoom.
  final bool fingerDrawing;

  /// Keeps the handwriting page still while writing.
  final bool pageLocked;

  /// Tidies handwriting after a pause; a line through a word deletes it.
  final bool smartScript;

  /// Reads handwriting when a note closes, so search finds it.
  final bool searchInk;

  AppSettings copyWith({
    ThemeMode? themeMode,
    NotesSort? sort,
    bool? appLock,
    bool? fingerDrawing,
    bool? pageLocked,
    bool? smartScript,
    bool? searchInk,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    sort: sort ?? this.sort,
    appLock: appLock ?? this.appLock,
    fingerDrawing: fingerDrawing ?? this.fingerDrawing,
    pageLocked: pageLocked ?? this.pageLocked,
    smartScript: smartScript ?? this.smartScript,
    searchInk: searchInk ?? this.searchInk,
  );
}
