import 'dart:ui' show Codec, ImmutableBuffer;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../application/drawing_providers.dart';
import '../data/asset_repository.dart';
import '../domain/drawing_document.dart';
import '../domain/page_image.dart';
import '../domain/stroke.dart';
import 'drawing_painters.dart';

/// Loads a stored picture through Flutter's image cache, which also frees it.
@immutable
class NoteAssetImage extends ImageProvider<NoteAssetImage> {
  const NoteAssetImage(this.repository, this.assetId);

  final AssetRepository repository;
  final String assetId;

  @override
  Future<NoteAssetImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    NoteAssetImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1);

  Future<Codec> _load(ImageDecoderCallback decode) async => decode(
    await ImmutableBuffer.fromUint8List(await repository.read(assetId)),
  );

  @override
  bool operator ==(Object other) =>
      other is NoteAssetImage && other.assetId == assetId;

  @override
  int get hashCode => assetId.hashCode;
}

/// Paper with an imported PDF page on top.
class PageBackdrop extends StatelessWidget {
  const PageBackdrop({
    required this.setup,
    required this.assets,
    this.small = false,
    super.key,
  });

  final PageSetup setup;
  final AssetRepository assets;
  final bool small;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: DrawingPage.size,
    painter: PaperPainter(setup.paper),
    child: switch (setup.backgroundId) {
      final String id => _picture(
        assets,
        id,
        small: small,
        fit: BoxFit.contain,
      ),
      _ => null,
    },
  );
}

/// Photos at their place on the page.
class PageImagesLayer extends StatelessWidget {
  const PageImagesLayer({
    required this.images,
    required this.assets,
    this.small = false,
    super.key,
  });

  final Iterable<PageImage> images;
  final AssetRepository assets;
  final bool small;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      for (final image in images)
        Positioned.fromRect(
          key: ValueKey(image.id),
          rect: image.bounds,
          child: _picture(assets, image.assetId, small: small),
        ),
    ],
  );
}

Widget _picture(
  AssetRepository assets,
  String id, {
  required bool small,
  BoxFit fit = BoxFit.fill,
}) {
  final image = NoteAssetImage(assets, id);
  return Image(
    image: small ? ResizeImage(image, width: 360) : image,
    fit: fit,
    alignment: Alignment.topCenter,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) =>
        const Center(child: Icon(Icons.broken_image_outlined, size: 80)),
  );
}

/// Read-only miniature of a page; scales to the width it is given.
class PageMiniature extends StatelessWidget {
  const PageMiniature({required this.page, required this.assets, super.key});

  final PagePreview? page;
  final AssetRepository assets;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    child: SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.fitWidth,
        alignment: Alignment.topCenter,
        clipBehavior: Clip.hardEdge,
        child: SizedBox.fromSize(
          size: DrawingPage.size,
          child: switch (page) {
            null => null,
            (:final setup, :final items) => RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PageBackdrop(setup: setup, assets: assets, small: true),
                  PageImagesLayer(
                    images: items.whereType<PageImage>(),
                    assets: assets,
                    small: true,
                  ),
                  CustomPaint(painter: ContentPainter(items)),
                ],
              ),
            ),
          },
        ),
      ),
    ),
  );
}
