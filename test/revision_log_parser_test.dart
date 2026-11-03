import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/git/parsers/revision_log_parser.dart';

void main() {
  test('parses single-line log records', () {
    const out =
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\x1e'
        'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\x1e'
        'Ada Lovelace\x1eada@example.com\x1e'
        '2024-01-02T03:04:05+00:00\x1e'
        'Fix parser\x1e'
        ' (HEAD -> master, origin/master)\n'
        'cccccccccccccccccccccccccccccccccccccccc\x1e'
        '\x1e'
        'Alan\x1ealan@example.com\x1e'
        '2024-01-01T00:00:00Z\x1e'
        'Init\x1e'
        '';

    final revs = RevisionLogParser.parse(out);
    expect(revs, hasLength(2));
    expect(revs[0].subject, 'Fix parser');
    expect(revs[0].author, 'Ada Lovelace');
    expect(revs[0].id.short, 'aaaaaaa');
    expect(revs[0].parentIds, hasLength(1));
    expect(revs[0].refNames, containsAll(['master', 'origin/master']));
    expect(revs[1].subject, 'Init');
    expect(revs[1].parentIds, isEmpty);
  });
}
