import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/version.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../backup/presentation/backup_section.dart';
import '../../handwriting/data/ink_reader.dart';
import '../../security/presentation/lock_gate.dart';
import '../application/settings_controller.dart';
import 'legal_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _Group([
                  ListTile(
                    leading: const IconTile(Icons.palette, IconTile.indigo),
                    title: const Text('Theme'),
                    trailing: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('Auto'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (value) => controller.update(
                        settings.copyWith(themeMode: value.single),
                      ),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const IconTile(
                      Icons.fingerprint,
                      IconTile.green,
                    ),
                    title: const Text('App lock'),
                    subtitle: const Text(
                      'Unlock with fingerprint, face or the tablet PIN',
                    ),
                    value: settings.appLock,
                    onChanged: (value) async {
                      final ok = await authenticateUser('Change app lock');
                      if (ok) {
                        await controller.update(
                          settings.copyWith(appLock: value),
                        );
                      } else if (context.mounted) {
                        showMessage(
                          context,
                          'Not changed. A screen lock must be set on the tablet.',
                        );
                      }
                    },
                  ),
                ]),
                _Group([
                  SwitchListTile(
                    secondary: const IconTile(Icons.touch_app, IconTile.blue),
                    title: const Text('Draw with finger'),
                    subtitle: const Text(
                      'When off, only the pencil draws and fingers move the page',
                    ),
                    value: settings.fingerDrawing,
                    onChanged: (value) => controller.update(
                      settings.copyWith(fingerDrawing: value),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const IconTile(
                      Icons.auto_awesome,
                      IconTile.purple,
                    ),
                    title: const Text('Smart Script'),
                    subtitle: const Text(
                      'Tidies handwriting; a line through a word deletes it',
                    ),
                    value: settings.smartScript,
                    onChanged: (value) => controller.update(
                      settings.copyWith(smartScript: value),
                    ),
                  ),
                  const _SearchInkTile(),
                ]),
                const _Group([BackupSection()]),
                _Group([
                  for (final (document, icon, color) in const [
                    (LegalDocument.privacy, Icons.privacy_tip, IconTile.teal),
                    (LegalDocument.terms, Icons.description, IconTile.orange),
                  ])
                    ListTile(
                      leading: IconTile(icon, color),
                      title: Text(document.title),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => LegalScreen.open(context, document),
                    ),
                  const ListTile(
                    leading: IconTile(Icons.info, IconTile.grey),
                    title: Text('Likhavat'),
                    subtitle: Text('Free, without ads'),
                    trailing: Text('Version $appVersion'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded card of related settings.
class _Group extends StatelessWidget {
  const _Group(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 20),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const Divider(indent: 64),
          child,
        ],
      ],
    ),
  );
}

/// Turning this on downloads the languages first.
class _SearchInkTile extends ConsumerStatefulWidget {
  const _SearchInkTile();

  @override
  ConsumerState<_SearchInkTile> createState() => _SearchInkTileState();
}

class _SearchInkTileState extends ConsumerState<_SearchInkTile> {
  bool _downloading = false;

  Future<void> _change(bool value) async {
    final controller = ref.read(settingsProvider.notifier);
    if (value) {
      final reader = ref.read(inkReaderProvider);
      setState(() => _downloading = true);
      try {
        for (final language in InkLanguage.values) {
          if (!await reader.isReady(language)) await reader.download(language);
        }
      } on Exception catch (error) {
        if (mounted) {
          showMessage(
            context,
            error is FormatException ? error.message : 'Please try again.',
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _downloading = false);
      }
      if (!mounted) return;
    }
    await controller.update(
      ref.read(settingsProvider).copyWith(searchInk: value),
    );
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    secondary: const IconTile(Icons.manage_search, IconTile.orange),
    title: const Text('Search in handwriting'),
    subtitle: Text(
      _downloading
          ? 'Downloading Hindi and English…'
          : 'A note becomes searchable after you next edit and close it',
    ),
    value: ref.watch(settingsProvider).searchInk,
    onChanged: _downloading ? null : _change,
  );
}
