import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/git/parsers/conflict_parser.dart';

void main() {
  test('parses ls-files -u paths', () {
    const out = '''
100644 aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa 1\tfoo.dart
100644 bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb 2\tfoo.dart
100644 cccccccccccccccccccccccccccccccccccccccc 3\tfoo.dart
100644 dddddddddddddddddddddddddddddddddddddddd 1\tbar.dart
''';
    final files = ConflictParser.fromLsFilesUnmerged(out);
    expect(files.map((f) => f.path).toSet(), {'foo.dart', 'bar.dart'});
  });
}
