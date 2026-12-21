import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/artificial_change_counts.dart';
import '../domain/conflict_file.dart';
import '../domain/git_item_status.dart';
import '../domain/git_ref.dart';
import '../domain/git_revision.dart';
import '../domain/git_stash.dart';
import '../domain/git_submodule.dart';
import '../domain/object_id.dart';
import '../git/executable.dart';
import '../git/git_path.dart';
import '../git/module.dart';
import 'console_log.dart';
import 'recent_repos.dart';

/// BOUNDARY: single orchestrator for open repo + refresh.
/// Dialogs MUST call [refreshAfterMutation] after write ops — do not
/// invalidate providers ad-hoc (avoids race / double load).
class RepoState {
  const RepoState({
    this.gitPath,
    this.module,
    this.revisions = const [],
    this.refs = const [],
    this.status = const [],
    this.stashes = const [],
    this.submodules = const [],
    this.conflicts = const [],
    this.remoteUrls = const {},
    this.currentBranch,
    this.selectedId,
    this.selectedRefName,
    this.filter = '',
    this.busy = false,
    this.error,
  });

  final String? gitPath;
  final GitModule? module;
  final List<GitRevision> revisions;
  final List<GitRef> refs;
  final List<GitItemStatus> status;
  final List<GitStash> stashes;
  final List<GitSubmodule> submodules;
  final List<ConflictFile> conflicts;
  final Map<String, String> remoteUrls;
  final String? currentBranch;
  final ObjectId? selectedId;
  final String? selectedRefName;
  final String filter;
  final bool busy;
  final String? error;

  bool get isOpen => module != null;

  int get changeCount => status.length;

  ArtificialChangeCounts get workTreeCounts =>
      ArtificialChangeCounts.fromStatus(status, index: false);

  ArtificialChangeCounts get indexCounts =>
      ArtificialChangeCounts.fromStatus(status, index: true);

  bool get hasConflicts => conflicts.isNotEmpty;

  GitRevision? get selected {
    if (selectedId == null) return null;
    for (final r in revisions) {
      if (r.id == selectedId) return r;
    }
    return null;
  }

  List<GitRevision> get filteredRevisions {
    final f = filter.trim().toLowerCase();
    if (f.isEmpty) return revisions;
    return revisions
        .where(
          (r) =>
              r.isArtificial ||
              r.subject.toLowerCase().contains(f) ||
              r.author.toLowerCase().contains(f) ||
              r.id.sha.contains(f) ||
              r.refNames.any((n) => n.toLowerCase().contains(f)),
        )
        .toList();
  }

  RepoState copyWith({
    String? gitPath,
    GitModule? module,
    List<GitRevision>? revisions,
    List<GitRef>? refs,
    List<GitItemStatus>? status,
    List<GitStash>? stashes,
    List<GitSubmodule>? submodules,
    List<ConflictFile>? conflicts,
    Map<String, String>? remoteUrls,
    String? currentBranch,
    ObjectId? selectedId,
    String? selectedRefName,
    String? filter,
    bool? busy,
    String? error,
    bool clearModule = false,
    bool clearError = false,
    bool clearSelected = false,
    bool clearSelectedRef = false,
  }) {
    return RepoState(
      gitPath: gitPath ?? this.gitPath,
      module: clearModule ? null : (module ?? this.module),
      revisions: revisions ?? this.revisions,
      refs: refs ?? this.refs,
      status: status ?? this.status,
      stashes: stashes ?? this.stashes,
      submodules: submodules ?? this.submodules,
      conflicts: conflicts ?? this.conflicts,
      remoteUrls: remoteUrls ?? this.remoteUrls,
      currentBranch: currentBranch ?? this.currentBranch,
      selectedId: clearSelected ? null : (selectedId ?? this.selectedId),
      selectedRefName:
          clearSelectedRef ? null : (selectedRefName ?? this.selectedRefName),
      filter: filter ?? this.filter,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class RepoController extends Notifier<RepoState> {
  @override
  RepoState build() => const RepoState();

  Future<void> ensureGitPath() async {
    if (state.gitPath != null) return;
    final path = await GitPathResolver.detect();
    state = state.copyWith(
      gitPath: path,
      error: path == null ? 'Không tìm thấy git trên PATH.' : null,
      clearError: path != null,
    );
  }

  Future<void> cloneAndOpen({
    required String url,
    required String destination,
    String? branch,
    bool recursive = false,
  }) async {
    await ensureGitPath();
    final gitPath = state.gitPath;
    if (gitPath == null) {
      state = state.copyWith(
        error: 'Git was not found. Install Git and ensure it is on PATH.',
      );
      return;
    }
    state = state.copyWith(busy: true, clearError: true);
    final log = ref.read(consoleLogProvider.notifier);
    try {
      await GitModule.cloneRepository(
        gitPath: gitPath,
        url: url,
        destination: destination,
        branch: branch,
        recursive: recursive,
        onLog: log.append,
      );
      await openRepository(destination);
    } catch (e) {
      state = state.copyWith(busy: false, error: e.toString());
    }
  }

  Future<void> initAndOpen(String path) async {
    await ensureGitPath();
    final gitPath = state.gitPath;
    if (gitPath == null) {
      state = state.copyWith(
        error: 'Git was not found. Install Git and ensure it is on PATH.',
      );
      return;
    }
    state = state.copyWith(busy: true, clearError: true);
    final log = ref.read(consoleLogProvider.notifier);
    try {
      await GitModule.initRepository(
        gitPath: gitPath,
        path: path,
        onLog: log.append,
      );
      await openRepository(path);
    } catch (e) {
      state = state.copyWith(busy: false, error: e.toString());
    }
  }

  Future<void> openRepository(String path) async {
    await ensureGitPath();
    final gitPath = state.gitPath;
    if (gitPath == null) {
      state = state.copyWith(
        error: state.error ??
            'Git was not found. Install Git and ensure it is on PATH.',
      );
      return;
    }

    state = state.copyWith(busy: true, clearError: true);
    final log = ref.read(consoleLogProvider.notifier);

    try {
      final root = await GitModule.resolveRepoRoot(
        gitPath: gitPath,
        path: path,
        onLog: log.append,
      );
      final exe = GitExecutable(
        gitPath: gitPath,
        workingDirectory: root,
        onLog: log.append,
      );
      final module = GitModule(exe);
      state = state.copyWith(module: module, busy: true);
      await ref.read(recentReposProvider.notifier).add(root);
      await _reloadAll(module);
    } catch (e) {
      state = state.copyWith(
        busy: false,
        error: e.toString(),
        clearModule: true,
      );
    }
  }

  Future<void> refreshAfterMutation() async {
    final module = state.module;
    if (module == null) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _reloadAll(module);
    } catch (e) {
      state = state.copyWith(busy: false, error: e.toString());
    }
  }

  Future<void> _reloadAll(GitModule module) async {
    final revisions = [
      GitRevision.workTree(),
      GitRevision.stagingArea(),
      ...await module.loadRevisions(),
    ];
    final refs = await module.loadRefs();
    final status = await module.loadStatus();
    final stashes = await module.loadStashes();
    final submodules = await module.loadSubmodules();
    final conflicts = await module.loadConflicts();
    final remoteUrls = await module.loadRemoteUrls();
    String? branch;
    try {
      branch = await module.currentBranch();
    } catch (_) {
      branch = 'DETACHED';
    }

    final keepSelection = state.selectedId;
    final stillExists = revisions.any((r) => r.id == keepSelection);

    state = state.copyWith(
      revisions: revisions,
      refs: refs,
      status: status,
      stashes: stashes,
      submodules: submodules,
      conflicts: conflicts,
      remoteUrls: remoteUrls,
      currentBranch: branch,
      selectedId: stillExists
          ? keepSelection
          : (revisions.isNotEmpty ? revisions.first.id : null),
      busy: false,
      clearError: true,
    );
  }

  void selectRevision(ObjectId id) {
    state = state.copyWith(selectedId: id);
  }

  void selectRef(String name) {
    state = state.copyWith(selectedRefName: name);
  }

  void setFilter(String value) {
    state = state.copyWith(filter: value);
  }

  void closeRepository() {
    state = const RepoState().copyWith(gitPath: state.gitPath);
  }
}

final repoControllerProvider =
    NotifierProvider<RepoController, RepoState>(RepoController.new);
