import 'dart:io';

import '../domain/blame_line.dart';
import '../domain/changed_file.dart';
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
import 'parsers/name_status_parser.dart';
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
    // Unborn HEAD (fresh init) makes rev-parse fail with exit 128.
    final abbrev = await executable.execute(Commands.revParseAbbrevRefHead());
    if (abbrev.exitedSuccessfully) {
      final name = abbrev.standardOutput.trim();
      if (name.isNotEmpty) return name;
    }
    final current = await executable.execute(Commands.branchShowCurrent());
    if (current.exitedSuccessfully) {
      final name = current.standardOutput.trim();
      if (name.isNotEmpty) return name;
    }
    return 'HEAD';
  }

  Future<List<GitRevision>> loadRevisions({int maxCount = 500}) async {
    final result = await executable.execute(
      Commands.logRevisions(maxCount: maxCount),
    );
    if (!result.exitedSuccessfully) {
      if (_isUnbornHead(result.standardError)) return const [];
      result.throwIfErrorExit();
    }
    return RevisionLogParser.parse(result.standardOutput);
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
    String? path,
  }) async {
    switch (revision.kind) {
      case RevisionKind.workTree:
        if (path != null) {
          final status = await loadStatus();
          final untracked = status.any(
            (s) => s.path == path && s.state == GitItemState.untracked,
          );
          if (untracked) return _untrackedPatch(path);
        }
        return executable.getOutput(Commands.diffUnified(path: path));
      case RevisionKind.stagingArea:
        return executable.getOutput(
          Commands.diffUnified(cached: true, path: path),
        );
      case RevisionKind.commit:
        return executable.getOutput(
          Commands.commitPatch(revision.id.sha, path: path),
        );
    }
  }

  Future<List<ChangedFile>> changedFiles(GitRevision revision) async {
    switch (revision.kind) {
      case RevisionKind.workTree:
        final tracked = NameStatusParser.parse(
          await executable.getOutput(Commands.diffNameStatus()),
        );
        final status = await loadStatus();
        final seen = tracked.map((f) => f.path).toSet();
        final extra = status
            .where(
              (s) =>
                  s.state == GitItemState.untracked && !seen.contains(s.path),
            )
            .map((s) => ChangedFile(path: s.path, status: '?'))
            .toList();
        return [...tracked, ...extra];
      case RevisionKind.stagingArea:
        return NameStatusParser.parse(
          await executable.getOutput(Commands.diffNameStatus(cached: true)),
        );
      case RevisionKind.commit:
        return NameStatusParser.parse(
          await executable.getOutput(
            Commands.commitNameStatus(revision.id.sha),
          ),
        );
    }
  }

  Future<String> _untrackedPatch(String path) async {
    final file = File(
      '$workingDir${Platform.pathSeparator}${path.replaceAll('/', Platform.pathSeparator)}',
    );
    if (!await file.exists()) return '';
    final lines = await file.readAsLines();
    final buf = StringBuffer()
      ..writeln('diff --git a/$path b/$path')
      ..writeln('new file')
      ..writeln('--- /dev/null')
      ..writeln('+++ b/$path')
      ..writeln('@@ -0,0 +1,${lines.length} @@');
    for (final line in lines) {
      buf.writeln('+$line');
    }
    return buf.toString();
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

  Future<void> checkout(String branch) => checkoutBranch(branch);

  Future<void> checkoutBranch(
    String branch, {
    bool merge = false,
    bool force = false,
    String? createBranch,
    String? resetBranch,
    bool track = false,
  }) async {
    await executable.execute(
      Commands.checkoutBranch(
        branch,
        merge: merge,
        force: force,
        createBranch: createBranch,
        resetBranch: resetBranch,
        track: track,
      ),
      throwOnError: true,
    );
  }

  /// Ahead/behind label used by the checkout dialog: `=`, `(+a-r)`, or `-`.
  Future<String> commitCountLabel(String branch) async {
    try {
      final out = await executable.getOutput(
        Commands.revListLeftRightCount('HEAD', branch),
      );
      final parts = out.trim().split(RegExp(r'\s+'));
      if (parts.length < 2) return '-';
      final removed = int.tryParse(parts[0]);
      final added = int.tryParse(parts[1]);
      if (removed == null || added == null) return '-';
      if (removed == 0 && added == 0) return '=';
      return '(+$added-$removed)';
    } catch (_) {
      return '-';
    }
  }

  Future<String?> mergeBase(String a, String b) async {
    final result = await executable.execute(Commands.mergeBase(a, b));
    if (!result.exitedSuccessfully) return null;
    final sha = result.standardOutput.trim();
    return sha.isEmpty ? null : sha;
  }

  Future<String?> revParse(String rev) async {
    final result = await executable.execute(Commands.revParse(rev));
    if (!result.exitedSuccessfully) return null;
    final sha = result.standardOutput.trim();
    return sha.isEmpty ? null : sha;
  }

  Future<bool> isValidBranchName(String name) async {
    final result = await executable.execute(Commands.checkBranchFormat(name));
    return result.exitedSuccessfully;
  }

  Future<void> createBranch(
    String name, {
    bool checkout = true,
    String? startPoint,
  }) async {
    await executable.execute(
      Commands.createBranch(name, checkout: checkout, startPoint: startPoint),
      throwOnError: true,
    );
  }

  Future<void> fetch({
    String? remote,
    bool all = false,
    bool prune = false,
  }) async {
    await executable.execute(
      Commands.fetch(remote: remote, all: all, prune: prune),
      throwOnError: true,
    );
  }

  Future<void> pull({String? remote, String? branch, bool? rebase}) async {
    await executable.execute(
      Commands.pull(remote: remote, branch: branch, rebase: rebase),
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

  Future<void> stashPush({
    String? message,
    bool includeUntracked = false,
  }) async {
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

  Future<List<GitRevision>> fileHistory(
    String path, {
    int maxCount = 200,
  }) async {
    final result = await executable.execute(
      Commands.logFileHistory(path, maxCount: maxCount),
    );
    if (!result.exitedSuccessfully) {
      if (_isUnbornHead(result.standardError)) return const [];
      result.throwIfErrorExit();
    }
    return RevisionLogParser.parse(result.standardOutput);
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

  Future<void> cherryPickAbort() async {
    await executable.execute(Commands.cherryPickAbort(), throwOnError: true);
  }

  Future<void> deleteBranch(String name, {bool force = false}) async {
    await executable.execute(
      Commands.deleteBranch(name, force: force),
      throwOnError: true,
    );
  }

  Future<void> renameBranch(String oldName, String newName) async {
    await executable.execute(
      Commands.renameBranch(oldName, newName),
      throwOnError: true,
    );
  }

  Future<void> createTag(
    String name, {
    String? message,
    String? revision,
  }) async {
    await executable.execute(
      Commands.createTag(name, message: message, revision: revision),
      throwOnError: true,
    );
  }

  Future<void> forceBranch(String name, String revision) async {
    await executable.execute(
      Commands.forceBranch(name, revision),
      throwOnError: true,
    );
  }

  Future<void> revert(String sha) async {
    await executable.execute(Commands.revert(sha), throwOnError: true);
  }

  Future<void> archiveZip(String revision, String outputPath) async {
    await executable.execute(
      Commands.archiveZip(revision, outputPath),
      throwOnError: true,
    );
  }

  Future<void> resetHardHead() async {
    await executable.execute(Commands.resetHardHead(), throwOnError: true);
  }

  Future<void> deleteTag(String name) async {
    await executable.execute(Commands.deleteTag(name), throwOnError: true);
  }

  Future<void> resetTo(String revision, {String mode = 'mixed'}) async {
    await executable.execute(
      Commands.resetTo(revision, mode: mode),
      throwOnError: true,
    );
  }

  Future<void> checkoutRevision(String revision) async {
    await executable.execute(
      Commands.checkoutRevision(revision),
      throwOnError: true,
    );
  }

  Future<void> remoteAdd(String name, String url) async {
    await executable.execute(Commands.remoteAdd(name, url), throwOnError: true);
  }

  Future<void> remoteRemove(String name) async {
    await executable.execute(Commands.remoteRemove(name), throwOnError: true);
  }

  Future<String> remotesVerbose() =>
      executable.getOutput(Commands.remoteVerbose());

  /// Fetch URLs keyed by remote name. Empty when the repo has no remotes.
  Future<Map<String, String>> loadRemoteUrls() async {
    try {
      return parseRemoteUrls(await remotesVerbose());
    } catch (_) {
      return const {};
    }
  }

  static Map<String, String> parseRemoteUrls(String verbose) {
    final urls = <String, String>{};
    for (final raw in verbose.split(RegExp(r'\r?\n'))) {
      final line = raw.trim();
      if (line.isEmpty || !line.endsWith('(fetch)')) continue;
      final parts = line.split(RegExp(r'\s+'));
      if (parts.length < 2) continue;
      urls[parts.first] = parts[1];
    }
    return urls;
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

  static Future<void> cloneRepository({
    required String gitPath,
    required String url,
    required String destination,
    String? branch,
    bool recursive = false,
    ConsoleLogSink? onLog,
  }) async {
    final dest = destination.replaceAll('\\', '/');
    final slash = dest.lastIndexOf('/');
    final parent = slash <= 0 ? dest : dest.substring(0, slash);
    final name = slash < 0 ? dest : dest.substring(slash + 1);
    await Directory(parent).create(recursive: true);
    final exe = GitExecutable(
      gitPath: gitPath,
      workingDirectory: parent,
      onLog: onLog,
    );
    await exe.execute(
      Commands.clone(
        url: url,
        directoryName: name,
        branch: branch,
        recursive: recursive,
      ),
      throwOnError: true,
    );
  }

  static Future<void> initRepository({
    required String gitPath,
    required String path,
    ConsoleLogSink? onLog,
  }) async {
    await Directory(path).create(recursive: true);
    final exe = GitExecutable(
      gitPath: gitPath,
      workingDirectory: path,
      onLog: onLog,
    );
    await exe.execute(Commands.initRepo(), throwOnError: true);
  }
}

bool _isUnbornHead(String stderr) {
  final err = stderr.toLowerCase();
  return err.contains('does not have any commits yet') ||
      err.contains('bad default revision') ||
      err.contains('unknown revision or path not in the working tree');
}
