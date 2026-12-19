import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/git/git_path.dart';

void main() {
  test('detect finds git on this machine', () async {
    final path = await GitPathResolver.detect();
    expect(path, isNotNull);
    expect(path!.toLowerCase(), contains('git'));
  });
}
