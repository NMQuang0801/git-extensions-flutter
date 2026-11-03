/// BOUNDARY: domain — one submodule from `git submodule status`.
enum SubmoduleStatus { initialized, uninitialized, conflict, unknown }

class GitSubmodule {
  const GitSubmodule({
    required this.path,
    required this.sha,
    required this.status,
    this.branchHint,
  });

  final String path;
  final String sha;
  final SubmoduleStatus status;
  final String? branchHint;

  String get shortSha =>
      sha.length >= 7 ? sha.substring(0, 7) : sha;
}
