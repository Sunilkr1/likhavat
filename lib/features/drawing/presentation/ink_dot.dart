import 'package:material_ui/material_ui.dart';

import '../domain/premium_ink.dart';

/// Round button in the colour of an ink; the chosen one wears a ring.
class InkDot extends StatelessWidget {
  const InkDot({
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String name;
  final int color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = PremiumInk.of(color);
    final scheme = Theme.of(context).colorScheme;
    // A ring in the ink itself, unless it would vanish on the bar.
    final contrast =
        (Color(color).computeLuminance() -
                scheme.surfaceContainer.computeLuminance())
            .abs();
    final ring = contrast < 0.1 ? scheme.onSurface : Color(color);
    return Semantics(
      selected: selected,
      child: Tooltip(
        message: name,
        child: InkResponse(
          radius: 20,
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 46,
            child: Center(
              child: Container(
                width: 29,
                height: 29,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2,
                    color: selected ? ring : Colors.transparent,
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
                    border: Border.all(
                      color: contrast < 0.1
                          ? scheme.outline
                          : scheme.outlineVariant,
                      width: contrast < 0.1 ? 1 : 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
