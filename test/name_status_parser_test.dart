import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/git/parsers/name_status_parser.dart';

void main() {
  test('parses added modified deleted and rename', () {
    const out = '''
A	new.txt
M	src/a.dart
D	old.txt
R100	from.txt	to.txt
''';
    final files = NameStatusParser.parse(out);
    expect(files, hasLength(4));
    expect(files[0].statusLabel, 'A');
    expect(files[1].path, 'src/a.dart');
    expect(files[2].statusLabel, 'D');
    expect(files[3].originalPath, 'from.txt');
    expect(files[3].path, 'to.txt');
  });
}
