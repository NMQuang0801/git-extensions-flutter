import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/git/parsers/stash_parser.dart';

void main() {
  test('parses stash list', () {
    const out = '''
stash@{0}: WIP on master: abc1234 Fix bug
stash@{1}: On feature: Save WIP
''';
    final items = StashParser.parse(out);
    expect(items, hasLength(2));
    expect(items[0].index, 0);
    expect(items[0].branchHint, 'master');
    expect(items[0].ref, 'stash@{0}');
    expect(items[1].index, 1);
    expect(items[1].branchHint, 'feature');
  });
}
