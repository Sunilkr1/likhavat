import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../domain/folder.dart';

/// Coloured folder with its picture on the front.
class FolderBadge extends StatelessWidget {
  const FolderBadge({required this.look, this.size = 34, super.key});

  final FolderLook look;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.folder,
          size: size,
          color: NotePalette.colors[look.color].$2,
        ),
        if (look.icon case final String icon)
          Padding(
            padding: EdgeInsets.only(top: size * 0.14),
            child: Text(
              icon,
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: size * 0.42, height: 1),
            ),
          ),
      ],
    ),
  );
}
