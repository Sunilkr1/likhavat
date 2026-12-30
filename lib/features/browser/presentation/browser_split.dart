import 'package:material_ui/material_ui.dart';

import 'browser_panel.dart';

/// A note with the browser beside it, or below it on a narrow screen.
class BrowserSplit extends StatelessWidget {
  const BrowserSplit({
    required this.open,
    required this.onClose,
    required this.onAddText,
    required this.onAddLink,
    required this.child,
    super.key,
  });

  final bool open;
  final VoidCallback onClose;
  final ValueChanged<String> onAddText;
  final void Function(String title, Uri address) onAddLink;
  final Widget child;

  static const _sideBySide = 720.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Flex(
      direction: constraints.maxWidth >= _sideBySide
          ? Axis.horizontal
          : Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 56, child: child),
        if (open)
          Expanded(
            flex: 44,
            child: BrowserPanel(
              onClose: onClose,
              onAddText: onAddText,
              onAddLink: onAddLink,
            ),
          ),
      ],
    ),
  );
}
