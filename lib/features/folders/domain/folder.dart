import 'package:flutter/foundation.dart';

/// How a folder is drawn.
@immutable
class FolderLook {
  const FolderLook({this.color = 1, this.icon});

  /// Index into `NotePalette.colors`.
  final int color;

  /// Emoji shown on the folder.
  final String? icon;
}

@immutable
class Folder {
  const Folder({
    required this.id,
    required this.name,
    this.look = const FolderLook(),
    this.noteCount = 0,
  });

  final String id;
  final String name;
  final FolderLook look;
  final int noteCount;
}
