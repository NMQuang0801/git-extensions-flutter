import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_ref.dart';
import '../../domain/git_submodule.dart';
import '../../state/repo_controller.dart';
import '../dialogs/branch_dialogs.dart';
import '../dialogs/checkout_dialog.dart';
import '../dialogs/merge_rebase_dialogs.dart';
import '../dialogs/repo_command_dialogs.dart';
import '../dialogs/stash_dialogs.dart';
import '../dialogs/submodule_dialogs.dart';
import '../util/context_menu.dart';
import '../util/ge_icons.dart';

/// BOUNDARY: left tree UI only.
/// Wrong refs → RefParser; stashes → StashParser; submodules → SubmoduleParser.
class RepoObjectsTree extends ConsumerStatefulWidget {
  const RepoObjectsTree({super.key});

  @override
  ConsumerState<RepoObjectsTree> createState() => _RepoObjectsTreeState();
}

class _RepoObjectsTreeState extends ConsumerState<RepoObjectsTree> {
  final _search = TextEditingController();
  final _collapsed = <String>{};
  var _showBranches = true;
  var _showRemotes = true;
  var _showTags = true;
  var _showSubmodules = true;
  var _showStashes = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _isExpanded(String key) => !_collapsed.contains(key);

  void _toggle(String key) {
    setState(() {
      if (!_collapsed.add(key)) _collapsed.remove(key);
    });
  }

  void _collapseAll() {
    setState(() {
      _collapsed
        ..clear()
        ..addAll(const [
          'branches',
          'remotes',
          'tags',
          'submodules',
          'stashes',
        ]);
      for (final name in ref.read(repoControllerProvider).remoteUrls.keys) {
        _collapsed.add('remote:$name');
      }
      for (final r in ref.read(repoControllerProvider).refs) {
        if (r.kind == GitRefKind.remoteBranch && r.remoteName != null) {
          _collapsed.add('remote:${r.remoteName}');
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repoControllerProvider);
    if (!repo.isOpen) {
      return const Center(child: Text('Open a repository'));
    }

    final query = _search.text.trim().toLowerCase();
    bool matches(String label) =>
        query.isEmpty || label.toLowerCase().contains(query);

    final locals = repo.refs
        .where((r) => r.kind == GitRefKind.localBranch)
        .where((r) => matches(r.shortName))
        .toList();
    final remotes = repo.refs
        .where((r) => r.kind == GitRefKind.remoteBranch)
        .where((r) => matches(r.shortName))
        .toList();
    final tags = repo.refs
        .where((r) => r.kind == GitRefKind.tag)
        .where((r) => matches(r.shortName))
        .toList();
    final remotesByName = <String, List<GitRef>>{};
    for (final name in repo.remoteUrls.keys) {
      remotesByName.putIfAbsent(name, () => []);
    }
    for (final r in remotes) {
      remotesByName.putIfAbsent(r.remoteName ?? 'remote', () => []).add(r);
    }
    if (query.isNotEmpty) {
      remotesByName.removeWhere(
        (name, branches) =>
            branches.isEmpty && !name.toLowerCase().contains(query),
      );
    }

    return Column(
      children: [
        Container(
          height: 26,
          color: const Color(0xFFF0F0F0),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              _ToolIcon(
                key: const Key('left-collapse-all'),
                asset: GeIcons.collapseAll,
                tooltip: 'Collapse all',
                onPressed: _collapseAll,
              ),
              _ToolIcon(
                asset: GeIcons.branchesRoot,
                tooltip: 'Branches',
                checked: _showBranches,
                onPressed: () => setState(() => _showBranches = !_showBranches),
              ),
              _ToolIcon(
                asset: GeIcons.remotesRoot,
                tooltip: 'Remotes',
                checked: _showRemotes,
                onPressed: () => setState(() => _showRemotes = !_showRemotes),
              ),
              _ToolIcon(
                asset: GeIcons.tagsRoot,
                tooltip: 'Tags',
                checked: _showTags,
                onPressed: () => setState(() => _showTags = !_showTags),
              ),
              _ToolIcon(
                asset: GeIcons.submodulesRoot,
                tooltip: 'Submodules',
                checked: _showSubmodules,
                onPressed: () =>
                    setState(() => _showSubmodules = !_showSubmodules),
              ),
              _ToolIcon(
                asset: GeIcons.stash,
                tooltip: 'Stashes',
                checked: _showStashes,
                onPressed: () => setState(() => _showStashes = !_showStashes),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 2, 2),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 22,
                  child: TextBox(
                    key: const Key('left-search'),
                    controller: _search,
                    placeholder: 'Search',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: GeIcon(GeIcons.search, size: 16),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              if (_showBranches)
                _TreeNode(
                  key: const Key('left-node-branches'),
                  keyName: 'branches',
                  icon: GeIcons.branchesRoot,
                  label: 'Branches',
                  expanded: query.isNotEmpty || _isExpanded('branches'),
                  onToggle: () => _toggle('branches'),
                  children: [
                    for (final b in locals)
                      _Leaf(
                        key: Key('left-leaf-${b.shortName}'),
                        icon: GeIcons.branchLocal,
                        label: '${b.shortName}${b.aheadBehindLabel}',
                        bold: b.isHead || b.shortName == repo.currentBranch,
                        selected: b.isHead ||
                            b.shortName == repo.currentBranch ||
                            b.shortName == repo.selectedRefName,
                        onPressed: () => showCheckoutBranchDialog(
                          context,
                          ref,
                          branch: b.shortName,
                        ),
                        onContextMenu: (pos) => _showBranchMenu(
                          context,
                          ref,
                          pos,
                          b.shortName,
                        ),
                      ),
                  ],
                ),
              if (_showRemotes)
                _TreeNode(
                  key: const Key('left-node-remotes'),
                  keyName: 'remotes',
                  icon: GeIcons.remotesRoot,
                  label: 'Remotes',
                  expanded: query.isNotEmpty || _isExpanded('remotes'),
                  onToggle: () => _toggle('remotes'),
                  children: [
                    for (final entry in remotesByName.entries)
                      _TreeNode(
                        key: Key('left-node-remote-${entry.key}'),
                        keyName: 'remote:${entry.key}',
                        icon: GeIcons.remoteHost(repo.remoteUrls[entry.key]),
                        label: entry.key,
                        indent: 16,
                        expanded: query.isNotEmpty ||
                            _isExpanded('remote:${entry.key}'),
                        onToggle: () => _toggle('remote:${entry.key}'),
                        children: [
                          for (final r in entry.value)
                            _Leaf(
                              key: Key('left-leaf-${r.shortName}'),
                              icon: GeIcons.branchRemote,
                              label: r.shortName.contains('/')
                                  ? r.shortName.split('/').skip(1).join('/')
                                  : r.shortName,
                              selected: r.shortName == repo.selectedRefName,
                              indent: 32,
                              onPressed: () => showCheckoutBranchDialog(
                                context,
                                ref,
                                branch: r.shortName,
                                remote: true,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              if (_showTags)
                _TreeNode(
                  key: const Key('left-node-tags'),
                  keyName: 'tags',
                  icon: GeIcons.tagsRoot,
                  label: 'Tags',
                  expanded: query.isNotEmpty || _isExpanded('tags'),
                  onToggle: () => _toggle('tags'),
                  children: [
                    for (final t in tags)
                      _Leaf(
                        key: Key('left-leaf-tag-${t.shortName}'),
                        icon: GeIcons.tagsRoot,
                        label: t.shortName,
                        selected: false,
                        onPressed: () =>
                            checkoutBranch(context, ref, t.shortName),
                      ),
                  ],
                ),
              if (_showSubmodules)
                _TreeNode(
                  key: const Key('left-node-submodules'),
                  keyName: 'submodules',
                  icon: GeIcons.submodulesRoot,
                  label: 'Submodules',
                  expanded: query.isNotEmpty || _isExpanded('submodules'),
                  onToggle: () => _toggle('submodules'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HyperlinkButton(
                        onPressed: () => submoduleUpdate(context, ref),
                        child: const Text('Update', style: TextStyle(fontSize: 11)),
                      ),
                      HyperlinkButton(
                        onPressed: () => submoduleSync(context, ref),
                        child: const Text('Sync', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                  children: [
                    if (repo.submodules.isEmpty)
                      const _Leaf(
                        icon: GeIcons.submodulesRoot,
                        label: '(none)',
                        selected: false,
                        onPressed: null,
                      )
                    else
                      for (final s in repo.submodules)
                        if (matches(s.path))
                          _Leaf(
                            icon: GeIcons.submodulesRoot,
                            label:
                                '${s.path} [${s.shortSha}] ${_statusMark(s.status)}',
                            selected: false,
                            onPressed: () {},
                          ),
                  ],
                ),
              if (_showStashes)
                _TreeNode(
                  key: const Key('left-node-stashes'),
                  keyName: 'stashes',
                  icon: GeIcons.stash,
                  label: 'Stashes',
                  expanded: query.isNotEmpty || _isExpanded('stashes'),
                  onToggle: () => _toggle('stashes'),
                  trailing: HyperlinkButton(
                    onPressed: () => showStashPushDialog(context, ref),
                    child: const Text('Stash…', style: TextStyle(fontSize: 11)),
                  ),
                  children: [
                    if (repo.stashes.isEmpty)
                      const _Leaf(
                        icon: GeIcons.stash,
                        label: '(none)',
                        selected: false,
                        onPressed: null,
                      )
                    else
                      for (final s in repo.stashes)
                        if (matches(s.label))
                          _Leaf(
                            icon: GeIcons.stash,
                            label: s.label,
                            selected: false,
                            onPressed: () {},
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                HyperlinkButton(
                                  onPressed: () =>
                                      stashApplyAt(context, ref, s.index),
                                  child: const Text(
                                    'Apply',
                                    style: TextStyle(fontSize: 10),
                                  ),
                                ),
                                HyperlinkButton(
                                  onPressed: () => stashApplyAt(
                                    context,
                                    ref,
                                    s.index,
                                    pop: true,
                                  ),
                                  child: const Text(
                                    'Pop',
                                    style: TextStyle(fontSize: 10),
                                  ),
                                ),
                                HyperlinkButton(
                                  onPressed: () =>
                                      stashDropAt(context, ref, s.index),
                                  child: const Text(
                                    'Drop',
                                    style: TextStyle(fontSize: 10),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  static Future<void> _showBranchMenu(
    BuildContext context,
    WidgetRef ref,
    Offset pos,
    String name,
  ) {
    return showGeContextMenu(
      context: context,
      globalPosition: pos,
      itemsBuilder: (menuContext) => [
        geMenuItem(
          menuContext: menuContext,
          label: 'Checkout',
          leading: const GeIcon(GeIcons.branchCheckout, size: 16),
          onPressed: () => showCheckoutBranchDialog(
            context,
            ref,
            branch: name,
          ),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Merge into current branch…',
          leading: const GeIcon(GeIcons.merge, size: 16),
          onPressed: () => showMergeDialog(context, ref),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Rename branch…',
          leading: const GeIcon(GeIcons.renamed, size: 16),
          onPressed: () =>
              showRenameBranchDialog(context, ref, currentName: name),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Delete branch…',
          leading: const GeIcon(GeIcons.branchDelete, size: 16),
          onPressed: () =>
              showDeleteBranchDialog(context, ref, branchName: name),
        ),
      ],
    );
  }

  static String _statusMark(SubmoduleStatus s) => switch (s) {
        SubmoduleStatus.uninitialized => '-',
        SubmoduleStatus.conflict => 'U',
        SubmoduleStatus.initialized => '',
        SubmoduleStatus.unknown => '?',
      };
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon({
    super.key,
    required this.asset,
    required this.tooltip,
    required this.onPressed,
    this.checked = false,
  });

  final String asset;
  final String tooltip;
  final VoidCallback onPressed;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: HoverButton(
        onPressed: onPressed,
        builder: (context, states) {
          return Container(
            width: 24,
            height: 22,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            color: checked
                ? const Color(0xFFCCE8FF)
                : states.isHovered
                    ? const Color(0xFFE1E1E1)
                    : const Color(0x00000000),
            alignment: Alignment.center,
            child: GeIcon(asset, size: 16),
          );
        },
      ),
    );
  }
}

class _TreeNode extends StatelessWidget {
  const _TreeNode({
    super.key,
    required this.keyName,
    required this.icon,
    required this.label,
    required this.expanded,
    required this.onToggle,
    required this.children,
    this.indent = 0,
    this.trailing,
  });

  final String keyName;
  final String icon;
  final String label;
  final bool expanded;
  final VoidCallback onToggle;
  final List<Widget> children;
  final double indent;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: onToggle,
          child: Container(
            height: 20,
            padding: EdgeInsets.only(left: 2 + indent, right: 4),
            child: Row(
              children: [
                _Expander(expanded: expanded),
                const SizedBox(width: 2),
                GeIcon(icon, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
        if (expanded) ...children,
      ],
    );
  }
}

class _Expander extends StatelessWidget {
  const _Expander({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFF808080)),
      ),
      child: Text(
        expanded ? '−' : '+',
        style: const TextStyle(
          fontSize: 8,
          height: 1,
          color: Color(0xFF222222),
        ),
      ),
    );
  }
}

class _Leaf extends StatelessWidget {
  const _Leaf({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.bold = false,
    this.indent = 16,
    this.onContextMenu,
    this.trailing,
  });

  final String icon;
  final String label;
  final bool selected;
  final bool bold;
  final double indent;
  final VoidCallback? onPressed;
  final ValueChanged<Offset>? onContextMenu;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onSecondaryTapDown: onContextMenu == null
          ? null
          : (details) => onContextMenu!(details.globalPosition),
      child: HoverButton(
        onPressed: onPressed,
        builder: (context, states) {
          return Container(
            height: 20,
            padding: EdgeInsets.only(left: 14 + indent, right: 4),
            color: selected
                ? const Color(0xFFCCE8FF)
                : states.isHovered
                    ? const Color(0x11000000)
                    : null,
            child: Row(
              children: [
                GeIcon(icon, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          );
        },
      ),
    );
  }
}
