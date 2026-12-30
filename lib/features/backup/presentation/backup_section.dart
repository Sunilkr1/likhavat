import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/icon_tile.dart';
import '../application/backup_providers.dart';

class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key});

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;

  /// [action] returns the message to show, or null if the user cancelled.
  Future<void> _run(Future<String?> Function() action) async {
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } on FormatException catch (error) {
      message = error.message;
    } on Exception catch (error) {
      debugPrint('Backup failed: $error');
      message = 'That did not work. Please try again.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) showMessage(context, message);
  }

  Future<String?> _export() async {
    final file = await ref.read(backupServiceProvider).export();
    try {
      final stamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
      final saved = await FilePicker.saveFileFromStream(
        fileName: 'likhavat_$stamp.likhavat',
        data: file.openRead().map(Uint8List.fromList),
      );
      return saved == null ? null : 'Backup saved';
    } finally {
      await file.delete();
    }
  }

  Future<String?> _restore() async {
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    final count = await ref
        .read(backupServiceProvider)
        .restore(file.xFile.openRead());
    return count == 0
        ? 'Everything in this backup is already here'
        : 'Restored $count ${count == 1 ? 'note' : 'notes'}';
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: const IconTile(Icons.save_alt, IconTile.green),
        title: const Text('Create backup'),
        subtitle: const Text(
          'One file with all notes, photos and PDFs. It is not encrypted.',
        ),
        enabled: !_busy,
        onTap: () => _run(_export),
      ),
      ListTile(
        leading: const IconTile(Icons.settings_backup_restore, IconTile.blue),
        title: const Text('Restore backup'),
        subtitle: const Text('Merges with your notes. Newer edits are kept.'),
        enabled: !_busy,
        onTap: () => _run(_restore),
      ),
      if (_busy) const LinearProgressIndicator(),
    ],
  );
}
