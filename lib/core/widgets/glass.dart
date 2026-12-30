import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// Frosted glass: blurs what lies behind it, with a bright edge on top.
class Glass extends StatelessWidget {
  const Glass({
    required this.child,
    this.radius = 27,
    this.blur = 18,
    this.opacity = 0.7,
    this.live = true,
    super.key,
  });

  final Widget child;
  final double radius;
  final double blur;

  /// How solid the glass is; text on it must stay readable.
  final double opacity;

  /// Blurring costs drawing time, so it can be paused.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final fill = scheme.surfaceContainer;
    final corners = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: const [
          BoxShadow(
            color: Color(0x30000000),
            blurRadius: 18,
            offset: Offset(0, 5),
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter.grouped(
          enabled: live,
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: corners,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  fill.withValues(alpha: opacity + 0.16),
                  fill.withValues(alpha: opacity),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: dark ? 0.16 : 0.8),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Soft colours behind the home screen, so its glass has something to show.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget glow(Alignment center, Color color) => Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: 0.9,
            colors: [
              color.withValues(alpha: dark ? 0.3 : 0.34),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Stack(
        children: [
          glow(const Alignment(-1, -0.9), const Color(0xFF6AA8FF)),
          glow(const Alignment(1, -0.4), const Color(0xFFB49BFF)),
          glow(const Alignment(-0.2, 1.1), const Color(0xFFFFB59E)),
          child,
        ],
      ),
    );
  }
}
