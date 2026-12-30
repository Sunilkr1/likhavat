import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/dialogs.dart';
import '../../notes/application/notes_providers.dart';
import '../application/note_exporter.dart';

/// Offers every format of a note, to save on the tablet or share.
Future<void> showExportSheet(
  BuildContext context,
  String noteId, {
  int page = 0,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final note = await container.read(notesRepositoryProvider).getById(noteId);
  if (note == null || !context.mounted) return;
  final choice = await showDialog<(ExportFormat, bool)>(
    context: context,
    builder: (context) => AppDialog(
      title: 'Download or share',
      actions: [DialogAction.cancel(context)],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final format in NoteExporter.formatsFor(note.type))
            ListTile(
              contentPadding: const EdgeInsets.only(left: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(format.label),
              subtitle: Text(
                format == ExportFormat.png
                    ? 'Only page ${page + 1}'
                    : 'Full note',
              ),
              onTap: () => Navigator.pop(context, (format, false)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Download ${format.extension.toUpperCase()}',
                    icon: const Icon(Icons.download),
                    onPressed: () => Navigator.pop(context, (format, false)),
                  ),
                  IconButton(
                    tooltip: 'Share ${format.extension.toUpperCase()}',
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => Navigator.pop(context, (format, true)),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
  if (choice == null) return;
  final (format, share) = choice;
  String? message;
  try {
    final file = await container
        .read(noteExporterProvider)
        .export(noteId, format, page: page);
    if (share) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(file.bytes, mimeType: format.mimeType)],
          fileNameOverrides: [file.name],
        ),
      );
    } else {
      final saved = await FilePicker.saveFile(
        fileName: file.name,
        bytes: file.bytes,
        mimeType: format.mimeType,
      );
      if (saved != null) message = '${file.name} saved';
    }
  } on Exception catch (error) {
    debugPrint('Export failed: $error');
    message = 'Could not create the file. Please try again.';
  }
  if (message != null && context.mounted) showMessage(context, message);
}
