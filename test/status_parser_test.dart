import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/git_item_status.dart';
import 'package:git_extensions_flutter/git/parsers/status_parser.dart';

void main() {
  test('parses ordinary and untracked porcelain=2 -z', () {
    // 1 XY subm mH mI mW hH hI path
    const out =
        '1 AM N... 100644 100644 100644 '
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa '
        'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb '
        'src/a.dart\x00'
        '? untracked.txt\x00';

    final items = StatusParser.parse(out);
    expect(items, hasLength(2));
    expect(items[0].path, 'src/a.dart');
    expect(items[0].staged, isTrue);
    expect(items[0].unstaged, isTrue);
    expect(items[0].state, GitItemState.added);
    expect(items[1].path, 'untracked.txt');
    expect(items[1].state, GitItemState.untracked);
  });
}
