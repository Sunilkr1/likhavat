import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../application/drawing_controller.dart';
import '../data/asset_repository.dart';
import '../domain/drawing_document.dart';
import '../domain/page_image.dart';
import '../domain/stroke.dart';
import 'drawing_painters.dart';
import 'page_layers.dart';

/// Zoomable page that turns raw pointers into ink.
///
/// * Stylus always draws; its side button or eraser end erases.
/// * While the stylus is down every touch is ignored (palm rejection).
/// * Fingers draw only if [fingerDrawing] is on; two fingers always pan/zoom.
class DrawingCanvas extends StatefulWidget {
  const DrawingCanvas({
    required this.controller,
    required this.setup,
    required this.assets,
    required this.fingerDrawing,
    required this.locked,
    required this.onStylusDetected,
    this.topInset = 0,
    super.key,
  });

  final DrawingController controller;
  final PageSetup setup;
  final AssetRepository assets;
  final bool fingerDrawing;

  /// When true nothing pans or zooms, and extra touches are ignored.
  final bool locked;
  final VoidCallback onStylusDetected;

  /// Height covered by the floating bars; the page starts below them.
  final double topInset;

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas>
    with SingleTickerProviderStateMixin {
  /// Runs only while laser ink is fading.
  late final Ticker _laserTicker = createTicker((_) {
    _controller.laser.prune();
    if (_controller.laser.points.isEmpty) _laserTicker.stop();
  });

  static const _margin = 24.0;

  Size _viewport = Size.zero;
  double _scale = 1;
  Offset _offset = Offset.zero;

  int? _drawPointer;
  bool _drawPointerIsTouch = false;
  Offset _drawPosition = Offset.zero;

  /// Fingers currently panning or zooming.
  final _touches = <int, Offset>{};

  DrawingController get _controller => widget.controller;

  void _fitPage(Size viewport) {
    _viewport = viewport;
    _scale =
        math.max(0.1, (viewport.width - _margin * 2)) / DrawingPage.size.width;
    _scale = math.min(_scale, 1.4);
    _offset = Offset(
      (viewport.width - DrawingPage.size.width * _scale) / 2,
      _margin + widget.topInset,
    );
  }

  @override
  void dispose() {
    _laserTicker.dispose();
    super.dispose();
  }

  Offset _toPage(Offset local) => (local - _offset) / _scale;

  static bool _isStylus(PointerDeviceKind kind) =>
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;

  /// Pens measure far more force than anyone uses: on the Pad Go 2, normal
  /// writing stays near 8% and hard strokes near 35%.
  static const _firmForce = 0.35;

  /// Spreads the force people really use over the whole range of widths.
  static double _pressure(PointerEvent event) {
    final range = event.pressureMax - event.pressureMin;
    if (!_isStylus(event.kind) || range <= 0) return 0.5;
    final force = (event.pressure - event.pressureMin) / range;
    return math.sqrt((force / _firmForce).clamp(0.0, 1.0));
  }

  void _onDown(PointerDownEvent event) {
    final stylus = _isStylus(event.kind);
    if (stylus) {
      if (_drawPointer != null) _controller.pointerCancel();
      _touches.clear();
      widget.onStylusDetected();
      _startDrawing(event, isTouch: false);
      return;
    }
    if (event.kind == PointerDeviceKind.mouse) {
      if (_drawPointer == null) _startDrawing(event, isTouch: false);
      return;
    }
    if (_drawPointer != null) {
      // Palm while the pen is down, or while the page is locked.
      if (!_drawPointerIsTouch || widget.locked) return;
      // Second finger: this was a pinch, not a stroke.
      _controller.pointerCancel();
      _touches[_drawPointer!] = _drawPosition;
      _drawPointer = null;
      _touches[event.pointer] = event.localPosition;
    } else if (widget.fingerDrawing && _touches.isEmpty) {
      _startDrawing(event, isTouch: true);
    } else {
      _touches[event.pointer] = event.localPosition;
    }
  }

  void _startDrawing(PointerDownEvent event, {required bool isTouch}) {
    _drawPointer = event.pointer;
    _drawPointerIsTouch = isTouch;
    _drawPosition = event.localPosition;
    _controller.pointerDown(
      _toPage(event.localPosition),
      _pressure(event),
      erase:
          event.kind == PointerDeviceKind.invertedStylus ||
          (event.kind == PointerDeviceKind.stylus &&
              event.buttons & kPrimaryStylusButton != 0),
    );
    if (_controller.laser.points.isNotEmpty && !_laserTicker.isActive) {
      _laserTicker.start();
    }
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer == _drawPointer) {
      _drawPosition = event.localPosition;
      _controller.pointerMove(_toPage(event.localPosition), _pressure(event));
    } else if (!widget.locked && _touches.containsKey(event.pointer)) {
      final (oldFocal, oldSpan) = _focalAndSpan();
      _touches[event.pointer] = event.localPosition;
      final (newFocal, newSpan) = _focalAndSpan();
      final wanted = oldSpan > 0 ? _scale * newSpan / oldSpan : _scale;
      final scale = wanted.clamp(0.3, 6.0);
      final offset = newFocal - (oldFocal - _offset) * (scale / _scale);
      setState(() {
        _scale = scale;
        _offset = _keepVisible(offset, scale);
      });
    }
  }

  void _onUp(PointerUpEvent event) {
    if (event.pointer == _drawPointer) {
      _drawPointer = null;
      _controller.pointerUp();
    }
    _touches.remove(event.pointer);
  }

  void _onCancel(PointerCancelEvent event) {
    if (event.pointer == _drawPointer) {
      _drawPointer = null;
      _controller.pointerCancel();
    }
    _touches.remove(event.pointer);
  }

  (Offset, double) _focalAndSpan() {
    final positions = _touches.values;
    final focal =
        positions.reduce((a, b) => a + b) / positions.length.toDouble();
    if (positions.length < 2) return (focal, 0);
    final total = positions.fold(0.0, (sum, p) => sum + (p - focal).distance);
    return (focal, total / positions.length);
  }

  Offset _keepVisible(Offset offset, double scale) {
    const visible = 120.0;
    final page = DrawingPage.size * scale;
    return Offset(
      offset.dx.clamp(visible - page.width, _viewport.width - visible),
      offset.dy.clamp(visible - page.height, _viewport.height - visible),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Refit on rotation, not on every rebuild.
      if (constraints.biggest.width != _viewport.width) {
        _fitPage(constraints.biggest);
      }
      _viewport = constraints.biggest;
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onCancel,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              width: DrawingPage.size.width,
              height: DrawingPage.size.height,
              child: Transform(
                transform: Matrix4.identity()
                  ..translateByDouble(_offset.dx, _offset.dy, 0, 1)
                  ..scaleByDouble(_scale, _scale, 1, 1),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: PageBackdrop(
                        setup: widget.setup,
                        assets: widget.assets,
                      ),
                    ),
                    RepaintBoundary(
                      child: ListenableBuilder(
                        listenable: _controller,
                        builder: (_, _) => PageImagesLayer(
                          images: _controller.restingImages,
                          assets: widget.assets,
                        ),
                      ),
                    ),
                    ListenableBuilder(
                      listenable: Listenable.merge([
                        _controller,
                        _controller.live,
                      ]),
                      builder: (_, _) => PageImagesLayer(
                        images: [
                          for (final image
                              in _controller.selection.whereType<PageImage>())
                            image.copy(
                              id: image.id,
                              scale: _controller.dragScale,
                              origin: _controller.dragOrigin,
                              delta: _controller.dragDelta,
                            ),
                        ],
                        assets: widget.assets,
                      ),
                    ),
                    RepaintBoundary(
                      child: ListenableBuilder(
                        listenable: _controller,
                        builder: (_, _) => CustomPaint(
                          painter: ContentPainter(
                            _controller.restingContent,
                            revealed: _controller.revealedTapes,
                          ),
                        ),
                      ),
                    ),
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: SelectionPainter(
                          _controller,
                          Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: ActiveStrokePainter(_controller),
                      ),
                    ),
                    RepaintBoundary(
                      child: CustomPaint(painter: LaserPainter(_controller)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
