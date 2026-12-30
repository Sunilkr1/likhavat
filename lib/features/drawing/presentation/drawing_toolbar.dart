import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/glass.dart';
import '../../handwriting/domain/ink_layout.dart';
import '../application/drawing_controller.dart';
import '../domain/page_block.dart';
import '../domain/premium_ink.dart';
import '../domain/shapes.dart';
import '../domain/stroke.dart';
import 'color_dialog.dart';
import 'pen_picture.dart';
import 'shape_icon.dart';
import 'sticker_picker.dart';

/// Rounded glass bar floating over the page.
class FloatingPill extends StatelessWidget {
  const FloatingPill({required this.children, super.key});

  static const height = 54.0;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: ValueListenableBuilder(
            valueListenable: PenActivity.of(context),
            builder: (_, writing, _) =>
                Glass(live: !writing, child: const SizedBox.expand()),
          ),
        ),
        // Cuts the pens at the lower edge but lets the chosen one stick out.
        ClipPath(
          clipper: const _OpenTop(),
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(
                height: height,
                child: IconButtonTheme(
                  data: IconButtonThemeData(
                    style: IconButton.styleFrom(
                      minimumSize: const Size(42, 48),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  child: Row(children: children),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Tells the bars when the pen is down, so they stop blurring meanwhile.
class PenActivity extends InheritedWidget {
  const PenActivity({required this.writing, required super.child, super.key});
  final ValueNotifier<bool> writing;

  static ValueNotifier<bool> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PenActivity>()!.writing;

  @override
  bool updateShouldNotify(PenActivity oldWidget) =>
      oldWidget.writing != writing;
}

class _OpenTop extends CustomClipper<Path> {
  const _OpenTop();

  @override
  Path getClip(Size size) => Path()
    ..addRRect(
      RRect.fromLTRBAndCorners(
        0,
        -24,
        size.width,
        size.height,
        bottomLeft: Radius.circular(size.height / 2),
        bottomRight: Radius.circular(size.height / 2),
      ),
    );

  @override
  bool shouldReclip(_OpenTop oldClipper) => false;
}

/// Tools and drawn pens.
class ToolPill extends StatelessWidget {
  const ToolPill({required this.controller, super.key});
  final DrawingController controller;

  static const _icons = {
    DrawingTool.lasso: Icons.highlight_alt,
    DrawingTool.shape: Icons.category_outlined,
    DrawingTool.text: Icons.title,
    DrawingTool.tape: Icons.visibility_off_outlined,
    DrawingTool.sticker: Icons.emoji_emotions_outlined,
  };

  static const _pens = [
    DrawingTool.pen,
    DrawingTool.ballpoint,
    DrawingTool.pencil,
    DrawingTool.highlighter,
    DrawingTool.laser,
    DrawingTool.eraser,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FloatingPill(
      children: [
        for (final MapEntry(key: tool, value: icon) in _icons.entries)
          IconButton(
            tooltip: tool.label,
            isSelected: controller.tool == tool,
            style: IconButton.styleFrom(
              foregroundColor: controller.tool == tool
                  ? scheme.primary
                  : scheme.onSurface,
              backgroundColor: controller.tool == tool
                  ? scheme.secondaryContainer
                  : null,
            ),
            onPressed: () => controller.tool = tool,
            icon: Icon(icon),
          ),
        const SizedBox(height: 28, child: VerticalDivider(width: 17)),
        for (final tool in _pens) _pen(tool),
      ],
    );
  }

  Widget _pen(DrawingTool tool) {
    final selected = controller.tool == tool;
    return Tooltip(
      message: tool.label,
      child: Semantics(
        button: true,
        selected: selected,
        label: tool.label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => controller.tool = tool,
          child: SizedBox(
            width: 40,
            height: FloatingPill.height,
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: PenPicture.size.height,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 160),
                offset: Offset(0, selected ? -0.12 : 0.2),
                child: PenPicture(
                  tool: tool,
                  color: controller.colorOf(tool) ?? 0xFFFF9C9C,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Choices of the current tool: shapes, stickers, inks, thickness.
class OptionsPill extends StatelessWidget {
  const OptionsPill({
    required this.controller,
    required this.onEditBlock,
    required this.onOpenLink,
    required this.onReadInk,
    required this.onAddPhoto,
    super.key,
  });

  final DrawingController controller;
  final ValueChanged<PageBlock> onEditBlock;
  final ValueChanged<String> onOpenLink;
  final ValueChanged<List<Stroke>> onReadInk;
  final VoidCallback onAddPhoto;

  static const _colors = {
    'Black': 0xFF1B1B1F,
    'Grey': 0xFF6B7280,
    'White': 0xFFFFFFFF,
    'Red': 0xFFE11D48,
    'Orange': 0xFFF97316,
    'Yellow': 0xFFFFD60A,
    'Green': 0xFF16A34A,
    'Teal': 0xFF0D9488,
    'Sky': 0xFF0EA5E9,
    'Blue': 0xFF1D4ED8,
    'Purple': 0xFF7C3AED,
    'Pink': 0xFFEC4899,
  };

  static const _neon = {
    'Neon red': 0xFFFF1030,
    'Neon orange': 0xFFFF6D00,
    'Neon yellow': 0xFFFFE600,
    'Neon green': 0xFF1FE814,
    'Neon cyan': 0xFF00D9FF,
    'Neon blue': 0xFF2962FF,
    'Neon violet': 0xFFB026FF,
    'Neon pink': 0xFFFF1FC7,
  };

  /// Tools whose ink can shimmer.
  static const _premiumTools = {
    DrawingTool.pen,
    DrawingTool.ballpoint,
    DrawingTool.pencil,
    DrawingTool.shape,
    DrawingTool.lasso,
  };

  @override
  Widget build(BuildContext context) {
    final tool = controller.tool;
    return FloatingPill(
      children: [
        if (tool == DrawingTool.shape) ..._shapes(context),
        if (tool == DrawingTool.sticker) ..._stickers(context),
        if (tool == DrawingTool.tape && controller.tapes.isNotEmpty)
          TextButton(
            onPressed: controller.toggleAllTapes,
            child: Text(
              controller.allTapesRevealed ? 'Cover all' : 'Reveal all',
            ),
          ),
        if (tool == DrawingTool.lasso) ..._selectionActions(),
        if (tool == DrawingTool.laser)
          for (final (stays, label) in const [
            (false, 'Fades'),
            (true, 'Stays on the page'),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                showCheckmark: false,
                label: Text(label),
                selected: controller.laserStays == stays,
                onSelected: (_) => controller.laserStays = stays,
              ),
            ),
        if (tool == DrawingTool.eraser) ...[
          for (final mode in EraserMode.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                showCheckmark: false,
                label: Text(mode.label),
                selected: controller.eraserMode == mode,
                onSelected: (_) => controller.eraserMode = mode,
              ),
            ),
          TextButton.icon(
            onPressed: controller.items.isEmpty ? null : controller.clearPage,
            icon: const Icon(Icons.layers_clear_outlined),
            label: const Text('Erase all'),
          ),
        ],
        if (_hasInk) ..._swatches(context),
        if (tool.hasWidth)
          SizedBox(
            width: 170,
            child: Slider(
              min: tool.minWidth,
              max: tool.maxWidth,
              value: controller.width,
              onChanged: (value) => controller.width = value,
            ),
          ),
      ],
    );
  }

  bool get _hasInk => switch (controller.tool) {
    DrawingTool.eraser || DrawingTool.sticker => false,
    DrawingTool.lasso => controller.hasSelection,
    _ => true,
  };

  List<Widget> _shapes(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return [
      for (final kind in ShapeKind.values)
        if (kind == controller.shapeKind)
          Tooltip(
            message: kind.label,
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                spacing: 8,
                children: [
                  IconTheme(
                    data: IconThemeData(color: scheme.onPrimary),
                    child: ShapeIcon(kind),
                  ),
                  Text(
                    kind.label,
                    style: TextStyle(
                      color: scheme.onPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          IconButton(
            tooltip: kind.label,
            style: IconButton.styleFrom(foregroundColor: scheme.onSurface),
            onPressed: () => controller.shapeKind = kind,
            icon: ShapeIcon(kind),
          ),
      const SizedBox(width: 10),
    ];
  }

  List<Widget> _stickers(BuildContext context) {
    final chosen = controller.sticker;
    final recent = <StickerChoice>[
      for (final emoji in Stickers.quick) (text: emoji, color: null),
      ...Stickers.labels,
    ];
    return [
      for (final choice in [if (!recent.contains(chosen)) chosen, ...recent])
        if (choice.color case final int color)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: ActionChip(
              label: Text(choice.text),
              labelStyle: TextStyle(
                color: Color(color).computeLuminance() > 0.45
                    ? Colors.black
                    : Colors.white,
                fontWeight: FontWeight.w600,
              ),
              backgroundColor: Color(color),
              side: BorderSide(
                width: 2.5,
                color: choice == chosen
                    ? Theme.of(context).colorScheme.onSurface
                    : Colors.transparent,
              ),
              onPressed: () => controller.sticker = choice,
            ),
          )
        else
          ChoiceTile(
            label: choice.text,
            selected: choice == chosen,
            onTap: () => controller.sticker = choice,
            child: Text(choice.text, style: const TextStyle(fontSize: 24)),
          ),
      IconButton(
        tooltip: 'Sticker from a photo',
        onPressed: onAddPhoto,
        icon: const Icon(Icons.add_photo_alternate_outlined),
      ),
      TextButton(
        onPressed: () async {
          final choice = await showStickerPicker(context);
          if (choice != null) controller.sticker = choice;
        },
        child: const Text('All stickers'),
      ),
    ];
  }

  List<Widget> _selectionActions() {
    final selection = controller.selection;
    if (selection.isEmpty) {
      return [
        if (controller.canPaste)
          TextButton.icon(
            onPressed: controller.paste,
            icon: const Icon(Icons.paste),
            label: const Text('Paste'),
          )
        else
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('Draw around something, or tap it, to select it'),
          ),
      ];
    }
    final only = selection.length == 1 ? selection.single : null;
    final writing = selection.whereType<Stroke>().where(isWriting).toList();
    return [
      if (only is PageBlock && (only is! PageSticker || only.isLabel))
        IconButton(
          tooltip: 'Edit',
          onPressed: () => onEditBlock(only),
          icon: const Icon(Icons.edit_note),
        ),
      if (only case PageText(:final String link))
        IconButton(
          tooltip: 'Open link',
          onPressed: () => onOpenLink(link),
          icon: const Icon(Icons.open_in_new),
        ),
      if (writing.isNotEmpty) ...[
        IconButton(
          tooltip: 'Tidy writing',
          onPressed: controller.tidySelection,
          icon: const Icon(Icons.auto_awesome),
        ),
        IconButton(
          tooltip: 'Handwriting to text',
          onPressed: () => onReadInk(writing),
          icon: const Icon(Icons.spellcheck),
        ),
      ],
      IconButton(
        tooltip: 'Copy',
        onPressed: controller.copySelection,
        icon: const Icon(Icons.copy),
      ),
      IconButton(
        tooltip: 'Duplicate',
        onPressed: controller.duplicateSelection,
        icon: const Icon(Icons.control_point_duplicate),
      ),
      IconButton(
        tooltip: 'Delete selection',
        onPressed: controller.deleteSelection,
        icon: const Icon(Icons.delete_outline),
      ),
      const SizedBox(width: 12),
    ];
  }

  List<Widget> _swatches(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = controller.color;
    final premium = _premiumTools.contains(controller.tool);
    final colors = controller.tool == DrawingTool.laser ? _neon : _colors;
    final known =
        colors.containsValue(current) ||
        (premium && current != null && PremiumInk.of(current) != null);
    Widget swatch(String name, int color, [PremiumInk? ink]) => Tooltip(
      message: name,
      child: InkResponse(
        radius: 22,
        onTap: () => controller.color = color,
        child: SizedBox(
          width: 38,
          height: 48,
          child: Center(
            child: Container(
              width: 30,
              height: 30,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 2.5,
                  color: color == current ? scheme.primary : Colors.transparent,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(color),
                  gradient: ink == null
                      ? null
                      : LinearGradient(
                          begin: Alignment.bottomRight,
                          end: Alignment.topLeft,
                          colors: ink.colors,
                        ),
                  border: Border.all(color: scheme.outlineVariant, width: 0.5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return [
      if (premium) ...[
        for (final ink in PremiumInk.values) swatch(ink.label, ink.base, ink),
        const SizedBox(height: 28, child: VerticalDivider(width: 13)),
      ],
      for (final MapEntry(key: name, value: color) in colors.entries)
        swatch(name, color),
      if (current != null && !known) swatch('Your colour', current),
      IconButton(
        tooltip: 'Mix a colour',
        onPressed: () async => controller.color = await showColorDialog(
          context,
          current ?? _colors['Blue']!,
        ),
        icon: const Icon(Icons.palette_outlined),
      ),
    ];
  }
}

/// Page number and page buttons.
class PagesPill extends StatelessWidget {
  const PagesPill({
    required this.page,
    required this.pageCount,
    required this.onOpenPage,
    required this.onAddPage,
    required this.onShowPages,
    super.key,
  });

  final int page;
  final int pageCount;
  final ValueChanged<int> onOpenPage;
  final VoidCallback onAddPage;
  final VoidCallback onShowPages;

  @override
  Widget build(BuildContext context) => FloatingPill(
    children: [
      IconButton(
        tooltip: 'Previous page',
        onPressed: page > 0 ? () => onOpenPage(page - 1) : null,
        icon: const Icon(Icons.chevron_left),
      ),
      TextButton(
        onPressed: onShowPages,
        child: Tooltip(
          message: 'All pages',
          child: Text('${page + 1} / $pageCount'),
        ),
      ),
      IconButton(
        tooltip: 'Next page',
        onPressed: page < pageCount - 1 ? () => onOpenPage(page + 1) : null,
        icon: const Icon(Icons.chevron_right),
      ),
      IconButton(
        tooltip: 'Add page',
        onPressed: onAddPage,
        icon: const Icon(Icons.note_add_outlined),
      ),
    ],
  );
}
