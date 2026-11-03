import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/git_submodule.dart';
import 'package:git_extensions_flutter/git/parsers/submodule_parser.dart';

void main() {
  test('parses submodule status marks', () {
    const out = '''
 1111111111111111111111111111111111111111 externals/a (master)
-2222222222222222222222222222222222222222 externals/b
U3333333333333333333333333333333333333333 externals/c
''';
    final items = SubmoduleParser.parse(out);
    expect(items, hasLength(3));
    expect(items[0].status, SubmoduleStatus.initialized);
    expect(items[0].path, 'externals/a');
    expect(items[0].branchHint, 'master');
    expect(items[1].status, SubmoduleStatus.uninitialized);
    expect(items[2].status, SubmoduleStatus.conflict);
  });
}
