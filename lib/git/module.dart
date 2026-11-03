import '../domain/blame_line.dart';
import '../domain/conflict_file.dart';
import '../domain/git_item_status.dart';
import '../domain/git_ref.dart';
import '../domain/git_revision.dart';
import '../domain/git_stash.dart';
import '../domain/git_submodule.dart';
import 'commands.dart';
import 'executable.dart';
import 'parsers/blame_parser.dart';
import 'parsers/conflict_parser.dart';
import 'parsers/ref_parser.dart';
import 'parsers/revision_log_parser.dart';
import 'parsers/stash_parser.dart';
import 'parsers/status_parser.dart';
import 'parsers/submodule_parser.dart';

/// BOUNDARY: per-repo facade (like GitModule). UI talks to this, not Process.
class GitModule {
  GitModule(this.executable);

  final GitExecutable executable;

  String get workingDir => executable.workingDirectory;

  Future<String> currentBranch() async {
    final out =
        await executable.getOutput(Commands.revParseAbbrevRefHead());
    return out.trim();
  }

  Future<List<GitRevision>> loadRevisions({int maxCount = 500}) async {
    final out =
        await executable.getOutput(Commands.logRevisions(maxCount: maxCount));
    return RevisionLogParser.parse(out);
  }

  Future<List<GitRef>> loadRefs() async {
    final out = await executable.getOutput(Commands.forEachRef());
    var refs = RefParser.parse(out);
    try {
      final sb = await executable.getOutput(Commands.statusBranchShort());
      final ab = RefParser.parseStatusBranch(sb);
      refs = refs
          .map(
            (r) => r.isHead || r.shortName == ab.branch
                ? r.copyWith(
                    ahead: ab.ahead,
                    behind: ab.behind,
                    isHead: r.shortName == ab.branch || r.isHead,
                  )
                : r,
          )
          .toList();
    } catch (_) {
      // detached HEAD etc. — refs still usable
    }
    return refs;
  }

  Future<List<GitItemStatus>> loadStatus() async {
    final out = await executable.getOutput(Commands.statusPorcelain());
    return StatusParser.parse(out);
  }

  Future<List<GitStash>> loadStashes() async {
    final out = await executable.getOutput(Commands.stashList());
    return StashParser.parse(out);
  }

  Future<List<GitSubmodule>> loadSubmodules() async {
    final result = await executable.execute(Commands.submoduleStatus());
    // exit 0 even when empty; non-zero if not a repo with submodules setup
    if (!result.exitedSuccessfully && result.standardOutput.trim().isEmpty) {
      return const [];
    }
    return SubmoduleParser.parse(result.standardOutput);
  }

  Future<List<ConflictFile>> loadConflicts() async {
    final out = await executable.getOutput(Commands.lsFilesUnmerged());
    return ConflictParser.fromLsFilesUnmerged(out);
  }

  Future<String> commitBody(String sha) =>
      executable.getOutput(Commands.showCommitBody(sha));

  Future<String> diffForSelection({
    required GitRevision revision,
  }) async {
    switch (revision.kind) {
      case RevisionKind.workTree:
        return executable.getOutput(Commands.diffUnified());
      case RevisionKind.stagingArea:
        return executable.getOutput(Commands.diffUnified(cached: true));
      case RevisionKind.commit:
        return executable.getOutput(
          Commands.showStat(revision.id.sha),
        );
    }
  }

  Future<String> fileTree(String treeIsh) =>
      executable.getOutput(Commands.lsTree(treeIsh));

  Future<void> stage(List<String> paths) async {
    if (paths.isEmpty) return;
    await executable.execute(Commands.addAll(paths), throwOnError: true);
  }

  Future<void> unstage(List<String> paths) async {
    if (paths.isEmpty) return;
    await executable.execute(Commands.resetPaths(paths), throwOnError: true);
  }

  Future<void> commit({required String message, bool amend = false}) async {
    await executable.execute(
      Commands.commit(message: message, amend: amend),
      throwOnError: true,
    );
  }

  Future<void> checkout(String branch) async {
    await executable.execute(
      Commands.checkoutBranch(branch),
      throwOnError: true,
    );
  }

  Future<void> createBranch(String name, {bool checkout = true}) async {
    await executable.execute(
      Commands.createBranch(name, checkout: checkout),
      throwOnError: true,
    );
  }

  Future<void> fetch({String? remote}) async {
    await executable.execute(Commands.fetch(remote: remote), throwOnError: true);
  }

  Future<void> pull({String? remote, String? branch}) async {
    await executable.execute(
      Commands.pull(remote: remote, branch: branch),
      throwOnError: true,
    );
  }

  Future<void> push({
    String? remote,
    String? branch,
    bool forceWithLease = false,
  }) async {
    await executable.execute(
      Commands.push(
        remote: remote,
        branch: branch,
        forceWithLease: forceWithLease,
      ),
      throwOnError: true,
    );
  }

  Future<List<String>> remotes() async {
    final out = await executable.getOutput(Commands.remote());
    return out
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  // --- Stash ---

  Future<void> stashPush({String? message, bool includeUntracked = false}) async {
    await executable.execute(
      Commands.stashPush(message: message, includeUntracked: includeUntracked),
      throwOnError: true,
    );
  }

  Future<void> stashApply(int index) async {
    await executable.execute(Commands.stashApply(index), throwOnError: true);
  }

  Future<void> stashPop(int index) async {
    await executable.execute(Commands.stashPop(index), throwOnError: true);
  }

  Future<void> stashDrop(int index) async {
    await executable.execute(Commands.stashDrop(index), throwOnError: true);
  }

  // --- Merge / rebase ---

  Future<void> merge(String branch, {bool noFf = false}) async {
    await executable.execute(
      Commands.merge(branch, noFf: noFf),
      throwOnError: true,
    );
  }

  Future<void> mergeAbort() async {
    await executable.execute(Commands.mergeAbort(), throwOnError: true);
  }

  Future<void> rebase(String onto) async {
    await executable.execute(Commands.rebase(onto), throwOnError: true);
  }

  Future<void> rebaseAbort() async {
    await executable.execute(Commands.rebaseAbort(), throwOnError: true);
  }

  Future<void> rebaseContinue() async {
    await executable.execute(Commands.rebaseContinue(), throwOnError: true);
  }

  // --- Conflicts ---

  Future<void> resolveOurs(String path) async {
    await executable.execute(Commands.checkoutOurs(path), throwOnError: true);
    await executable.execute(Commands.addPath(path), throwOnError: true);
  }

  Future<void> resolveTheirs(String path) async {
    await executable.execute(Commands.checkoutTheirs(path), throwOnError: true);
    await executable.execute(Commands.addPath(path), throwOnError: true);
  }

  Future<void> markResolved(String path) async {
    await executable.execute(Commands.addPath(path), throwOnError: true);
  }

  // --- File history / blame ---

  Future<List<GitRevision>> fileHistory(String path, {int maxCount = 200}) async {
    final out = await executable.getOutput(
      Commands.logFileHistory(path, maxCount: maxCount),
    );
    return RevisionLogParser.parse(out);
  }

  Future<List<BlameLine>> blame(String path, {String? revision}) async {
    final out = await executable.getOutput(
      Commands.blamePorcelain(path, revision: revision),
    );
    return BlameParser.parse(out);
  }

  // --- Submodules ---

  Future<void> submoduleUpdate({bool init = true}) async {
    await executable.execute(
      Commands.submoduleUpdate(init: init),
      throwOnError: true,
    );
  }

  Future<void> submoduleSync() async {
    await executable.execute(Commands.submoduleSync(), throwOnError: true);
  }

  Future<void> cherryPick(String sha) async {
    await executable.execute(Commands.cherryPick(sha), throwOnError: true);
  }

  static Future<String> resolveRepoRoot({
    required String gitPath,
    required String path,
    ConsoleLogSink? onLog,
  }) async {
    final exe = GitExecutable(
      gitPath: gitPath,
      workingDirectory: path,
      onLog: onLog,
    );
    final out = await exe.getOutput(Commands.revParseShowToplevel());
    return out.trim().replaceAll('\\', '/');
  }
}
