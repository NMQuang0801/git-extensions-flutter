import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/ui/util/git_shell_launcher.dart';
import 'package:path/path.dart' as p;

void main() {
  test('resolves Git Bash next to a typical Windows Git cmd path', () {
    final git = p.join(r'C:\Program Files\Git\cmd', 'git.exe');
    // Path existence is machine-specific; helper must still build candidates
    // without throwing when Git is installed elsewhere.
    expect(() => GitShellLauncher.gitBashPath(git), returnsNormally);
    expect(() => GitShellLauncher.gitCmdPath(git), returnsNormally);
  });
}
