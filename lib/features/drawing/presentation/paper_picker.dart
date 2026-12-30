import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_dialog.dart';
import '../domain/paper_style.dart';
import '../domain/stroke.dart';
import 'drawing_painters.dart';

/// Shows every page type as a miniature. Returns null when dismissed.
Future<PaperStyle?> showPaperPicker(
  BuildContext context, {
  required String title,
  required PaperStyle selected,
}) => showDialog<PaperStyle>(
  context: context,
  builder: (context) {
    final colors = Theme.of(context).colorScheme;
    return AppDialog(
      title: title,
      width: 700,
      actions: [DialogAction.cancel(context)],
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final paper in PaperStyle.values)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.pop(context, paper),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  children: [
                    Container(
                      width: 112,
                      height: 112 / DrawingPage.size.aspectRatio,
                      decoration: BoxDecoration(
                        border: Border.all(
                          width: paper == selected ? 3 : 1,
                          color: paper == selected
                              ? colors.primary
                              : colors.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CustomPaint(
                          painter: PaperPainter(paper, lineBoost: 5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(paper.label),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  },
);
