import 'dart:ui';

/// Anything on a page that can be selected, moved, resized and undone.
///
/// Items are immutable. Changing one means replacing it with a copy under a
/// new id, which is what makes undo and incremental saving simple.
abstract class PageItem {
  const PageItem();

  String get id;

  /// Paint order within the page.
  int get seq;

  Rect get bounds;

  bool isInside(Path lasso);

  bool isHit(Offset position, double radius);

  /// Copy in another colour, or null for items without one, such as photos.
  PageItem? recolored({required String id, required int color}) => null;

  /// Copy scaled by [scale] around [origin], then moved by [delta].
  PageItem copy({
    required String id,
    int? seq,
    double scale = 1,
    Offset origin = Offset.zero,
    Offset delta = Offset.zero,
  });
}
