import 'object_id.dart';

/// BOUNDARY: domain — one line from `git blame --porcelain`.
class BlameLine {
  const BlameLine({
    required this.id,
    required this.author,
    required this.authorTime,
    required this.lineNumber,
    required this.content,
  });

  final ObjectId id;
  final String author;
  final DateTime authorTime;
  final int lineNumber;
  final String content;
}
