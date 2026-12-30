import 'package:flutter/foundation.dart';

import 'dart:ui';

class LaserPoint {
  const LaserPoint(this.offset, this.time, {required this.startsLine});
  final Offset offset;
  final DateTime time;
  final bool startsLine;
}

/// Laser pointer ink: fades by itself and is never stored.
class LaserTrail extends ChangeNotifier {
  static const life = Duration(milliseconds: 1200);

  final _points = <LaserPoint>[];
  List<LaserPoint> get points => _points;

  void add(Offset offset, {required bool startsLine}) {
    _points.add(LaserPoint(offset, DateTime.now(), startsLine: startsLine));
    notifyListeners();
  }

  /// Call every frame while there are points.
  void prune() {
    final oldest = DateTime.now().subtract(life);
    _points.removeWhere((p) => p.time.isBefore(oldest));
    notifyListeners();
  }
}
