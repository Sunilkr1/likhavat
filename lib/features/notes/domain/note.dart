import 'package:flutter/foundation.dart';

enum NoteType {
  text('Text note'),
  checklist('Checklist'),
  drawing('Handwriting');

  const NoteType(this.label);
  final String label;
}

@immutable
class Note {
  const Note({
    required this.id,
    required this.type,
    required this.createdAt,
    required this.updatedAt,
    this.folderId,
    this.title = '',
    this.content = '',
    this.plainText = '',
    this.color = 0,
    this.isPinned = false,
    this.isFavorite = false,
    this.deletedAt,
  });

  factory Note.fromMap(Map<String, Object?> map) => Note(
    id: map['id']! as String,
    folderId: map['folder_id'] as String?,
    type: NoteType.values.byName(map['type']! as String),
    title: map['title']! as String,
    content: map['content'] as String? ?? '',
    plainText: map['plain_text']! as String,
    color: map['color']! as int,
    isPinned: map['is_pinned'] == 1,
    isFavorite: map['is_favorite'] == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at']! as int),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at']! as int),
    deletedAt: switch (map['deleted_at']) {
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
      _ => null,
    },
  );

  final String id;
  final String? folderId;
  final NoteType type;
  final String title;

  /// Markdown text, checklist JSON or drawing-settings JSON, depending on
  /// [type]. Empty in list results, which only carry a [plainText] preview.
  final String content;

  /// Readable text used for previews and search.
  final String plainText;

  /// Index into the note palette; 0 means no colour.
  final int color;
  final bool isPinned;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  Map<String, Object?> toMap() => {
    'id': id,
    'folder_id': folderId,
    'type': type.name,
    'title': title,
    'content': content,
    'plain_text': plainText,
    'color': color,
    'is_pinned': isPinned ? 1 : 0,
    'is_favorite': isFavorite ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
    'deleted_at': deletedAt?.millisecondsSinceEpoch,
  };
}
