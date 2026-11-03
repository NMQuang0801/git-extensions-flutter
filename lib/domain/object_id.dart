/// BOUNDARY: domain only — no git process, no Flutter.
/// Fix SHA compare/display bugs here; parsers must emit [ObjectId], not raw strings.
class ObjectId implements Comparable<ObjectId> {
  const ObjectId._(this.sha);

  factory ObjectId.parse(String value) {
    final v = value.trim().toLowerCase();
    if (v.length != 40 || !_hex.hasMatch(v)) {
      throw FormatException('Invalid ObjectId: $value');
    }
    return ObjectId._(v);
  }

  /// Artificial ids for Working directory / Index rows (not real commits).
  static const workTree = ObjectId._('0000000000000000000000000000000000000001');
  static const index = ObjectId._('0000000000000000000000000000000000000002');

  static final _hex = RegExp(r'^[0-9a-f]+$');

  final String sha;

  String get short => sha.substring(0, 7);

  bool get isArtificial => this == workTree || this == index;

  @override
  int compareTo(ObjectId other) => sha.compareTo(other.sha);

  @override
  bool operator ==(Object other) => other is ObjectId && other.sha == sha;

  @override
  int get hashCode => sha.hashCode;

  @override
  String toString() => sha;
}
