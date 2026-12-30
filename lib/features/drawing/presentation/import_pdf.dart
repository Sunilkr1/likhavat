import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/dialogs.dart';
import '../application/pdf_importer.dart';

/// Lets the user pick a PDF and turns it into a note. Returns the note's id.
Future<String?> pickAndImportPdf(
  BuildContext context, {
  String? folderId,
}) async {
  final importer = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(pdfImporterProvider);
  final progress = ValueNotifier<String>('Getting ready…');
  final navigator = Navigator.of(context, rootNavigator: true);
  File? copy;
  var dialogOpen = false;
  String? error;
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (file == null || !context.mounted) return null;
    dialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AppDialog(
          title: 'Opening PDF',
          child: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 24),
              ValueListenableBuilder(
                valueListenable: progress,
                builder: (_, text, _) => Text(text),
              ),
            ],
          ),
        ),
      ),
    );
    // Android's renderer needs a real file, not a shared link to one.
    final folder = await getTemporaryDirectory();
    copy = File(p.join(folder.path, '${const Uuid().v4()}.pdf'));
    final output = copy.openWrite();
    await output.addStream(file.xFile.openRead());
    await output.close();
    return await importer.import(
      copy.path,
      title: p.basenameWithoutExtension(file.name),
      folderId: folderId,
      onProgress: (done, total) =>
          progress.value = 'Page ${done + 1} of $total',
    );
  } on FormatException catch (e) {
    error = e.message;
  } on Exception catch (e) {
    debugPrint('PDF import failed: $e');
    error = 'This PDF could not be opened.';
  } finally {
    if (dialogOpen) navigator.pop();
    if (copy != null && copy.existsSync()) await copy.delete();
  }
  if (context.mounted) showMessage(context, error);
  return null;
}
