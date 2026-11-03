import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/git/parsers/blame_parser.dart';

void main() {
  test('parses porcelain blame', () {
    const out = '''
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa 1 1 1
author Ada
author-time 1700000000
\tline one
aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa 2 2
\tline two
bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb 3 3 1
author Bob
author-time 1700001000
\tline three
''';
    final lines = BlameParser.parse(out);
    expect(lines, hasLength(3));
    expect(lines[0].author, 'Ada');
    expect(lines[0].content, 'line one');
    expect(lines[0].id.short, 'aaaaaaa');
    expect(lines[1].author, 'Ada');
    expect(lines[2].author, 'Bob');
    expect(lines[2].content, 'line three');
  });
}
