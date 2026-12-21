import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/git_ref.dart';
import 'package:git_extensions_flutter/domain/object_id.dart';
import 'package:git_extensions_flutter/git/module.dart';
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

  test('current branch shows Git Extensions ahead/behind text', () {
    final current = GitRef(
      fullName: 'refs/heads/master',
      shortName: 'master',
      target: ObjectId.parse('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'),
      kind: GitRefKind.localBranch,
      isHead: true,
    );
    expect(current.aheadBehindLabel, ' (0↑↓)');

    final other = GitRef(
      fullName: 'refs/heads/topic',
      shortName: 'topic',
      target: ObjectId.parse('bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'),
      kind: GitRefKind.localBranch,
    );
    expect(other.aheadBehindLabel, '');

    final diverged = current.copyWith(ahead: 2, behind: 1);
    expect(diverged.aheadBehindLabel, ' (2↑ 1↓)');
  });

  test('parses remote fetch urls for host icons', () {
    final urls = GitModule.parseRemoteUrls(
      'origin\thttps://github.com/example/repo.git (fetch)\n'
      'origin\thttps://github.com/example/repo.git (push)\n'
      'upstream\tgit@bitbucket.org:team/repo.git (fetch)\n',
    );
    expect(urls['origin'], 'https://github.com/example/repo.git');
    expect(urls['upstream'], 'git@bitbucket.org:team/repo.git');
    expect(urls.length, 2);
  });
}
