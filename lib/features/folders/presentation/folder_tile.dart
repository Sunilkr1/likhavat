import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../notes/application/notes_providers.dart';
import '../../notes/domain/notes_filter.dart';
import '../domain/folder.dart';
import 'folder_actions.dart';

/// Large folder on the home screen.
class FolderTile extends ConsumerWidget {
  const FolderTile({required this.folder, super.key});
  final Folder folder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Darkened, so white text is readable on every folder colour.
    final color = Color.alphaBlend(
      const Color(0x47000000),
      NotePalette.colors[folder.look.color].$2!,
    );
    const white = TextStyle(color: Colors.white);
    return Material(
      color: color,
      elevation: 2,
      shape: const _FolderShape(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => ref
            .read(notesFilterProvider.notifier)
            .showSection(NotesSection.folder, folderId: folder.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      folder.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: white.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      folder.noteCount == 1
                          ? '1 note'
                          : '${folder.noteCount} notes',
                      style: white.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (folder.look.icon case final String icon)
                Text(
                  icon,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(fontSize: 34),
                ),
              FolderMenu(folder: folder, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded rectangle with a tab at the top left.
class _FolderShape extends ShapeBorder {
  const _FolderShape();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path.combine(
    PathOperation.union,
    Path()..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(rect.left, rect.top, 70, 30),
        const Radius.circular(10),
      ),
    ),
    Path()..addRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(rect.left, rect.top + 10, rect.right, rect.bottom),
        topRight: const Radius.circular(16),
        bottomLeft: const Radius.circular(16),
        bottomRight: const Radius.circular(16),
      ),
    ),
  );

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}
