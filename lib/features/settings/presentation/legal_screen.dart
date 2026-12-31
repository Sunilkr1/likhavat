import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/version.dart';
import '../../../core/widgets/icon_tile.dart';

enum LegalDocument {
  privacy('Privacy', 'Privacy policy', 'PRIVACY.md'),
  terms('Terms', 'Terms and conditions', 'TERMS.md');

  const LegalDocument(this.tab, this.title, this.asset);
  final String tab;
  final String title;
  final String asset;
}

/// Shows the same files that are published with the source code, one card per
/// section.
class LegalScreen extends StatefulWidget {
  const LegalScreen({this.initial = LegalDocument.privacy, super.key});
  final LegalDocument initial;

  static Future<void> open(BuildContext context, LegalDocument document) =>
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => LegalScreen(initial: document)));

  /// The font licences ask to be shipped with the app.
  static void registerFontLicenses() => LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'Lora', 'NotoSansDevanagari']) {
      final text = await rootBundle.loadString('assets/fonts/$font-OFL.txt');
      yield LicenseEntryWithLineBreaks([font], text);
    }
  });

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  late var _document = widget.initial;
  final _texts = {
    for (final document in LegalDocument.values)
      document: rootBundle.loadString(document.asset),
  };

  /// Symbols for the sections, in the order they appear in the files.
  static const _symbols = {
    LegalDocument.privacy: [
      (Icons.tablet_android, IconTile.blue),
      (Icons.wifi, IconTile.orange),
      (Icons.public, IconTile.indigo),
      (Icons.photo_camera, IconTile.green),
      (Icons.ios_share, IconTile.teal),
      (Icons.delete, IconTile.red),
      (Icons.mail, IconTile.grey),
    ],
    LegalDocument.terms: [
      (Icons.favorite, IconTile.red),
      (Icons.edit_note, IconTile.blue),
      (Icons.backup, IconTile.orange),
      (Icons.info, IconTile.grey),
      (Icons.verified_user, IconTile.indigo),
      (Icons.public, IconTile.teal),
      (Icons.update, IconTile.green),
    ],
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_document.title)),
    body: FutureBuilder(
      key: ValueKey(_document),
      future: _texts[_document],
      builder: (context, snapshot) {
        final parts = (snapshot.data ?? '').split('\n## ');
        final updated = parts.first.trim().split('\n').last;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<LegalDocument>(
                  showSelectedIcon: false,
                  segments: [
                    for (final document in LegalDocument.values)
                      ButtonSegment(value: document, label: Text(document.tab)),
                  ],
                  selected: {_document},
                  onSelectionChanged: (value) =>
                      setState(() => _document = value.single),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(updated, textAlign: TextAlign.center),
                ),
                for (final (index, part) in parts.skip(1).indexed)
                  _section(context, index, part),
                if (_document == LegalDocument.terms)
                  TextButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: 'Likhavat',
                      applicationVersion: appVersion,
                    ),
                    child: const Text('Notices for software used in this app'),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _section(BuildContext context, int index, String part) {
    final symbols = _symbols[_document]!;
    final (icon, color) = symbols[index % symbols.length];
    final split = part.indexOf('\n');
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            IconTile(icon, color),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text(
                    part.substring(0, split).trim(),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  SelectableText(
                    part.substring(split).trim(),
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
