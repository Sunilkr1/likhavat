import 'package:material_ui/material_ui.dart';

import 'glass.dart';

enum ActionStyle { plain, primary, destructive }

class DialogAction {
  const DialogAction(
    this.label,
    this.onPressed, {
    this.style = ActionStyle.plain,
  });

  /// Closes the dialog without a result.
  DialogAction.cancel(BuildContext context, {String label = 'Cancel'})
    : this(label, () => Navigator.pop(context));

  final String label;
  final VoidCallback? onPressed;
  final ActionStyle style;
}

/// The one look of every popup: centred title, scrolling content and wide
/// buttons.
class AppDialog extends StatelessWidget {
  const AppDialog({
    required this.title,
    required this.child,
    this.actions = const [],
    this.width = 420,
    this.scrollable = true,
    super.key,
  });

  final String title;
  final Widget child;
  final List<DialogAction> actions;
  final double width;

  /// Turn off when [child] scrolls by itself.
  final bool scrollable;

  static const _buttonsPerRow = 3;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.all(20),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: Glass(
        radius: 26,
        blur: 30,
        opacity: 0.8,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: scrollable
                      ? SingleChildScrollView(child: child)
                      : child,
                ),
                for (var i = 0; i < actions.length; i += _buttonsPerRow)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 20 : 10),
                    child: Row(
                      spacing: 10,
                      children: [
                        for (final action
                            in actions.skip(i).take(_buttonsPerRow))
                          Expanded(child: _button(context, action)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _button(BuildContext context, DialogAction action) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (action.style) {
      ActionStyle.plain => (scheme.surfaceContainerHighest, scheme.primary),
      ActionStyle.primary => (scheme.primary, scheme.onPrimary),
      ActionStyle.destructive => (const Color(0xFFD92D20), Colors.white),
    };
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: action.onPressed,
      child: Text(action.label, textAlign: TextAlign.center),
    );
  }
}

/// Filled, rounded text field used inside dialogs.
InputDecoration dialogField(
  BuildContext context, {
  String? label,
  String? hint,
  String? error,
}) => InputDecoration(
  labelText: label,
  hintText: hint,
  errorText: error,
  filled: true,
  counterText: '',
  border: const OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
    borderSide: BorderSide.none,
  ),
);

/// Rounded square that can be picked, e.g. a colour or an emoji.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? scheme.secondaryContainer : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              width: 2,
              color: selected ? scheme.primary : Colors.transparent,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
