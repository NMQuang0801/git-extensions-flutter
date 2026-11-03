import 'object_id.dart';

/// BOUNDARY: domain model for one commit (or artificial WorkTree/Index row).
enum RevisionKind { commit, workTree, stagingArea }

class GitRevision {
  const GitRevision({
    required this.id,
    required this.parentIds,
    required this.author,
    required this.authorEmail,
    required this.authorDate,
    required this.subject,
    this.body = '',
    this.refNames = const [],
    this.kind = RevisionKind.commit,
  });

  factory GitRevision.workTree() => GitRevision(
        id: ObjectId.workTree,
        parentIds: const [],
        author: '',
        authorEmail: '',
        authorDate: DateTime.now(),
        subject: 'Working directory',
        kind: RevisionKind.workTree,
      );

  factory GitRevision.stagingArea() => GitRevision(
        id: ObjectId.index,
        parentIds: const [],
        author: '',
        authorEmail: '',
        authorDate: DateTime.now(),
        subject: 'Index (staging area)',
        kind: RevisionKind.stagingArea,
      );

  final ObjectId id;
  final List<ObjectId> parentIds;
  final String author;
  final String authorEmail;
  final DateTime authorDate;
  final String subject;
  final String body;
  final List<String> refNames;
  final RevisionKind kind;

  bool get isArtificial => kind != RevisionKind.commit;

  GitRevision copyWith({List<String>? refNames, String? body}) => GitRevision(
        id: id,
        parentIds: parentIds,
        author: author,
        authorEmail: authorEmail,
        authorDate: authorDate,
        subject: subject,
        body: body ?? this.body,
        refNames: refNames ?? this.refNames,
        kind: kind,
      );
}
