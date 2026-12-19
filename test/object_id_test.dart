import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/object_id.dart';

void main() {
  test('parses valid sha and exposes short form', () {
    final id = ObjectId.parse('AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA');
    expect(id.sha, 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa');
    expect(id.short, 'aaaaaaa');
    expect(id.isArtificial, isFalse);
  });

  test('rejects invalid sha', () {
    expect(() => ObjectId.parse('abc'), throwsFormatException);
  });

  test('artificial worktree/index ids', () {
    expect(ObjectId.workTree.isArtificial, isTrue);
    expect(ObjectId.index.isArtificial, isTrue);
  });
}
