import 'dart:ui';

import 'page_item.dart';

/// A photo placed on a page. The picture itself is a stored asset.
class PageImage extends PageItem {
  const PageImage({
    required this.id,
    required this.seq,
    required this.assetId,
    required this.bounds,
  });

  factory PageImage.fromMap(Map<String, Object?> map) {
    double number(String key) => (map[key]! as num).toDouble();
    return PageImage(
      id: map['id']! as String,
      seq: map['seq']! as int,
      assetId: map['asset_id']! as String,
      bounds: Rect.fromLTWH(
        number('x'),
        number('y'),
        number('width'),
        number('height'),
      ),
    );
  }

  @override
  final String id;
  @override
  final int seq;
  final String assetId;
  @override
  final Rect bounds;

  Map<String, Object?> toMap({required String noteId, required int page}) => {
    'id': id,
    'note_id': noteId,
    'page': page,
    'seq': seq,
    'asset_id': assetId,
    'x': bounds.left,
    'y': bounds.top,
    'width': bounds.width,
    'height': bounds.height,
  };

  @override
  bool isInside(Path lasso) => lasso.contains(bounds.center);

  @override
  bool isHit(Offset position, double radius) => bounds.contains(position);

  @override
  PageImage copy({
    required String id,
    int? seq,
    double scale = 1,
    Offset origin = Offset.zero,
    Offset delta = Offset.zero,
  }) => PageImage(
    id: id,
    seq: seq ?? this.seq,
    assetId: assetId,
    bounds:
        origin + (bounds.topLeft - origin) * scale + delta &
        bounds.size * scale,
  );
}
