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
            child: CustomPaint(
              painter: _LiquidEdge(radius, dark ? 0.25 : 1),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Light caught by a thick rim: bright above, a thin glint below.
class _LiquidEdge extends CustomPainter {
  const _LiquidEdge(this.radius, this.strength);
  final double radius;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    Color light(double alpha) =>
        Colors.white.withValues(alpha: alpha * strength);
    final rim = RRect.fromRectAndRadius(
      rect.deflate(2),
      Radius.circular(radius - 2),
    );
    canvas
      ..drawRRect(
        rim,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [light(0.8), light(0), light(0.45)],
            stops: [0, 0.5, 1],
          ).createShader(rect),
      )
      ..drawRRect(
        rim,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [light(0.35), light(0)],
            stops: [0, 0.45],
          ).createShader(rect),
      );
  }

  @override
  bool shouldRepaint(_LiquidEdge oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.strength != strength;
}
