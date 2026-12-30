import 'package:flutter/services.dart';

import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';

/// Writes the logo over [child] once, when the app starts. The app loads
/// underneath meanwhile, and a tap skips the rest.
class SplashGate extends StatefulWidget {
  const SplashGate({required this.child, super.key});
  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  static const _full = Duration(milliseconds: 1900);
  static const _reduced = Duration(milliseconds: 600);

  late final _time = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isCompleted) setState(() => _done = true);
    });
  bool _done = false;
  bool _started = false;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _still = MediaQuery.disableAnimationsOf(context);
    _time
      ..duration = _still ? _reduced : _full
      ..forward();
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  double _part(double from, double to, Curve curve) =>
      Interval(from, to, curve: curve).transform(_time.value);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (!_done)
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _done = true),
            child: AnimatedBuilder(
              animation: _time,
              builder: (_, _) => Opacity(
                opacity: 1 - _part(0.86, 1, Curves.easeIn),
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.light,
                  child: _screen(),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _screen() {
    final written = _still ? 1.0 : _part(0, 0.62, Curves.easeInOut);
    final words = _still ? 1.0 : _part(0.5, 0.72, Curves.easeOut);
    return Material(
      color: brandColor,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size(230, 208),
              painter: _LogoPainter(written),
            ),
            const SizedBox(height: 20),
            Opacity(
              opacity: words,
              child: const Column(
                children: [
                  Text(
                    'Likhavat',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 50,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'लिखो, अपने हाथ से',
                    style: TextStyle(color: Colors.white, fontSize: 20),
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

/// The three strokes of the launcher icon, drawn one after another.
class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.progress);
  final double progress;

  static final _strokes = <(PathMetric, Color)>[
    (
      (Path()
            ..moveTo(71, 58)
            ..cubicTo(67, 49, 54, 48, 53, 63)
            ..cubicTo(52, 48, 35, 48, 35, 61)
            ..cubicTo(35, 69, 41, 73, 46, 78))
          .computeMetrics()
          .single,
      Colors.white,
    ),
    (
      (Path()
            ..moveTo(71, 38)
            ..lineTo(71, 78))
          .computeMetrics()
          .single,
      Colors.white,
    ),
    (
      (Path()
            ..moveTo(29, 37)
            ..cubicTo(45, 34, 62, 39, 81, 35))
          .computeMetrics()
          .single,
      brandAccent,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 62)
      ..translate(-24, -28);
    final total = _strokes.fold(0.0, (sum, s) => sum + s.$1.length);
    var left = total * progress;
    for (final (metric, color) in _strokes) {
      if (left <= 0) return;
      canvas.drawPath(
        metric.extractPath(0, left),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round,
      );
      left -= metric.length;
    }
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
