import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/glass.dart';
import '../../handwriting/domain/ink_layout.dart';
import '../application/drawing_controller.dart';
import '../domain/page_block.dart';
import '../domain/shapes.dart';
import '../domain/stroke.dart';
import 'color_dialog.dart';
import 'ink_dot.dart';
import 'pen_picture.dart';
import 'shape_icon.dart';
import 'sticker_picker.dart';

/// Round-ended glass bar floating over the page. Scrolls sideways when its
/// contents do not fit.
class GlassBar extends StatelessWidget {
  const GlassBar({required this.children, super.key});

  static const height = 48.0;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      height: height,
      child: ValueListenableBuilder(
        valueListenable: PenActivity.of(context),
        builder: (_, writing, child) =>
            Glass(radius: height / 2, live: !writing, child: child!),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: Material(
            type: MaterialType.transparency,
            child: IconButtonTheme(
              data: IconButtonThemeData(
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(39, 40)),
                  iconSize: const WidgetStatePropertyAll(22),
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => ink.withValues(
                      alpha: states.contains(WidgetState.disabled) ? 0.3 : 1,
                    ),
                  ),
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? ink.withValues(alpha: 0.11)
                        : null,
                  ),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Row(children: children),
              ),
            ),
          ),
        ),
      ),
    );
  }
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

const _divider = SizedBox(height: 26, child: VerticalDivider(width: 11));

/// Pens and tools, between the [leading] and [trailing] buttons.
class ToolBar extends StatelessWidget {
  const ToolBar({
    required this.controller,
    required this.leading,
    required this.trailing,
    super.key,
  });

  final DrawingController controller;
  final List<Widget> leading;
  final List<Widget> trailing;

  static const _pens = [
    DrawingTool.pen,
    DrawingTool.ballpoint,
    DrawingTool.pencil,
    DrawingTool.highlighter,
    DrawingTool.laser,
    DrawingTool.eraser,
  ];

  static const _icons = {
    DrawingTool.lasso: Icons.highlight_alt,
    DrawingTool.shape: Icons.category_outlined,
    DrawingTool.text: Icons.title,
    DrawingTool.tape: Icons.visibility_off_outlined,
    DrawingTool.sticker: Icons.emoji_emotions_outlined,
  };

  @override
  Widget build(BuildContext context) => GlassBar(
    children: [
      ...leading,
      _divider,
      for (final tool in _pens)
        _button(
          tool,
          PenPicture(tool: tool, color: controller.colorOf(tool) ?? 0xFFFF9C9C),
        ),
      for (final MapEntry(key: tool, value: icon) in _icons.entries)
        _button(tool, Icon(icon)),
      _divider,
      ...trailing,
    ],
  );

  Widget _button(DrawingTool tool, Widget icon) => IconButton(
    tooltip: tool.label,
    isSelected: controller.tool == tool,
    onPressed: () => controller.tool = tool,
    icon: icon,
  );
}

const _plainInks = {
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

const _neonInks = {
  'Neon red': 0xFFFF1030,
  'Neon orange': 0xFFFF6D00,
  'Neon yellow': 0xFFFFE600,
  'Neon green': 0xFF1FE814,
  'Neon cyan': 0xFF00D9FF,
  'Neon blue': 0xFF2962FF,
  'Neon violet': 0xFFB026FF,
  'Neon pink': 0xFFFF1FC7,
};

/// Choices of the current tool: shapes, stickers, thickness, inks. Gone when
/// there is nothing to choose.
class OptionsBar extends StatelessWidget {
  const OptionsBar({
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
    if (tool == DrawingTool.text) return const SizedBox.shrink();
    return GlassBar(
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
        if (tool == DrawingTool.eraser)
          SizedBox(
            width: 170,
            child: Slider(
              min: tool.minWidth,
              max: tool.maxWidth,
              value: controller.width,
              onChanged: (value) => controller.width = value,
            ),
          )
        else if (tool.hasWidth) ...[
          ..._thickness(context),
          _divider,
        ],
        if (controller.takesInk) ..._inks(context),
      ],
    );
  }

  /// Thickness of the three bars, as parts of the tool's range.
  static const _widths = {'Thin': 0.08, 'Medium': 0.3, 'Thick': 0.65};

  List<Widget> _thickness(BuildContext context) {
    final tool = controller.tool;
    final range = tool.maxWidth - tool.minWidth;
    final part = (controller.width - tool.minWidth) / range;
    final nearest = _widths.values.reduce(
      (a, b) => (a - part).abs() <= (b - part).abs() ? a : b,
    );
    return [
      for (final (index, MapEntry(key: name, value: at))
          in _widths.entries.indexed)
        IconButton(
          tooltip: name,
          isSelected: at == nearest,
          onPressed: () => controller.width = tool.minWidth + range * at,
          icon: Container(
            width: 24,
            height: 3.0 + index * 3,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.onSurface,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ),
    ];
  }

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

  static const _quickInks = ['Black', 'Blue', 'Red', 'Green', 'Orange'];

  List<Widget> _inks(BuildContext context) {
    final current = controller.color;
    final all = controller.tool == DrawingTool.laser ? _neonInks : _plainInks;
    final quick = controller.tool == DrawingTool.laser
        ? all.entries.toList()
        : [for (final name in _quickInks) MapEntry(name, all[name]!)];
    if (current != null && quick.every((ink) => ink.value != current)) {
      quick.add(MapEntry('Your colour', current));
    }
    return [
      for (final MapEntry(key: name, value: color) in quick)
        InkDot(
          name: name,
          color: color,
          selected: color == current,
          onTap: () => controller.color = color,
        ),
      IconButton(
        tooltip: 'All colours',
        onPressed: () async => controller.color = await showColorDialog(
          context,
          current ?? _plainInks['Blue']!,
          inks: all,
          shimmering: _premiumTools.contains(controller.tool),
        ),
        icon: const DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              colors: [
                Color(0xFFFF3B30),
                Color(0xFFFFCC00),
                Color(0xFF34C759),
                Color(0xFF32ADE6),
                Color(0xFF8E5CF7),
                Color(0xFFFF3B30),
              ],
            ),
          ),
          child: SizedBox.square(dimension: 24),
        ),
      ),
    ];
  }
}

/// Page number and page buttons, in the lower corner.
class PagesBar extends StatelessWidget {
  const PagesBar({
    required this.page,
    required this.pageCount,
    required this.onOpenPage,
    required this.onShowPages,
    super.key,
  });

  final int page;
  final int pageCount;
  final ValueChanged<int> onOpenPage;
  final VoidCallback onShowPages;

  @override
  Widget build(BuildContext context) => GlassBar(
    children: [
      IconButton(
        tooltip: 'Previous page',
        onPressed: page > 0 ? () => onOpenPage(page - 1) : null,
        icon: const Icon(Icons.chevron_left),
      ),
      TextButton(
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          minimumSize: const Size(48, 40),
          padding: EdgeInsets.zero,
        ),
        onPressed: onShowPages,
        child: Text('${page + 1} / $pageCount'),
      ),
      IconButton(
        tooltip: 'Next page',
        onPressed: page < pageCount - 1 ? () => onOpenPage(page + 1) : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}
