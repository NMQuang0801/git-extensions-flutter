import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/git_ref.dart';
import 'package:git_extensions_flutter/git/parsers/ref_parser.dart';

void main() {
  test('parses for-each-ref lines', () {
    const out =
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\x00refs/heads/master\x00master\x00*\n'
        'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\x00refs/remotes/origin/master\x00origin/master\x00\n'
        'cccccccccccccccccccccccccccccccccccccccc\x00refs/tags/v1\x00v1\x00\n';

    final refs = RefParser.parse(out);
    expect(refs, hasLength(3));
    expect(refs[0].kind, GitRefKind.localBranch);
    expect(refs[0].isHead, isTrue);
    expect(refs[1].kind, GitRefKind.remoteBranch);
    expect(refs[1].remoteName, 'origin');
    expect(refs[2].kind, GitRefKind.tag);
  });

  test('parses status -sb ahead/behind', () {
    final ab = RefParser.parseStatusBranch(
      '## master...origin/master [ahead 2, behind 1]\n M file\n',
    );
    expect(ab.branch, 'master');
    expect(ab.ahead, 2);
    expect(ab.behind, 1);
  });

  test('parses unborn branch from status -sb', () {
    final ab = RefParser.parseStatusBranch('## No commits yet on master\n');
    expect(ab.branch, 'master');
    expect(ab.ahead, 0);
    expect(ab.behind, 0);
  });
}
