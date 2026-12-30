import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'paper_style.dart';

@immutable
class PageSetup {
  const PageSetup({this.paper = PaperStyle.ruled, this.backgroundId});

  final PaperStyle paper;

  /// Asset drawn over the paper and under everything else: an imported PDF
  /// page.
  final String? backgroundId;
}

/// Page setup of a handwriting note, stored as JSON in the note's `content`.
@immutable
class DrawingDocument {
  const DrawingDocument([this.pages = const [PageSetup()]]);

  factory DrawingDocument.decode(String content) {
    if (content.isEmpty) return const DrawingDocument();
    final json = jsonDecode(content) as Map<String, dynamic>;
    PaperStyle paper(Object? name) =>
        PaperStyle.values.asNameMap()[name] ?? PaperStyle.plain;
    // Version 0.1 stored only paper names.
    if (json['papers'] case final List<dynamic> papers) {
      return DrawingDocument([
        for (final name in papers) PageSetup(paper: paper(name)),
      ]);
    }
    return DrawingDocument([
      for (final page in json['pages'] as List)
        PageSetup(
          paper: paper(page['paper']),
          backgroundId: page['background'] as String?,
        ),
    ]);
  }

  final List<PageSetup> pages;

  int get pageCount => pages.length;

  Set<String> get backgroundIds => {
    for (final page in pages) ?page.backgroundId,
  };

  String encode() => jsonEncode({
    'pages': [
      for (final page in pages)
        {'paper': page.paper.name, 'background': ?page.backgroundId},
    ],
  });

  DrawingDocument addPage(PaperStyle paper) =>
      DrawingDocument([...pages, PageSetup(paper: paper)]);

  DrawingDocument removePage(int page) =>
      DrawingDocument([...pages]..removeAt(page));

  DrawingDocument movePage(int from, int to) {
    final moved = [...pages];
    moved.insert(to, moved.removeAt(from));
    return DrawingDocument(moved);
  }

  DrawingDocument setPaper(int page, PaperStyle paper) => DrawingDocument(
    [
      ...pages,
    ]..[page] = PageSetup(paper: paper, backgroundId: pages[page].backgroundId),
  );
}
