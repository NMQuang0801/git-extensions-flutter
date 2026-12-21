import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/git_ref.dart';
import '../../domain/git_submodule.dart';
import '../../state/repo_controller.dart';
import '../dialogs/branch_dialogs.dart';
import '../dialogs/merge_rebase_dialogs.dart';
import '../dialogs/repo_command_dialogs.dart';
import '../dialogs/stash_dialogs.dart';
import '../dialogs/submodule_dialogs.dart';
import '../util/context_menu.dart';

/// BOUNDARY: left tree UI only.
/// Wrong refs → RefParser; stashes → StashParser; submodules → SubmoduleParser.
class RepoObjectsTree extends ConsumerWidget {
  const RepoObjectsTree({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repoControllerProvider);
    if (!repo.isOpen) {
      return const Center(child: Text('Open a repository'));
    }

    final locals =
        repo.refs.where((r) => r.kind == GitRefKind.localBranch).toList();
    final remotes =
        repo.refs.where((r) => r.kind == GitRefKind.remoteBranch).toList();
    final tags = repo.refs.where((r) => r.kind == GitRefKind.tag).toList();

    return ListView(
      padding: const EdgeInsets.all(4),
      children: [
        _Section(
          title: 'Branches',
          children: [
            for (final b in locals)
              _RefTile(
                label: '${b.shortName}${b.aheadBehindLabel}',
                selected: b.isHead ||
                    b.shortName == repo.currentBranch ||
                    b.shortName == repo.selectedRefName,
                onPressed: () => checkoutBranch(context, ref, b.shortName),
                onContextMenu: (pos) => _showBranchMenu(
                  context,
                  ref,
                  pos,
                  b.shortName,
                ),
              ),
          ],
        ),
        _Section(
          title: 'Remotes',
          children: [
            for (final r in remotes)
              _RefTile(
                label: r.shortName,
                selected: false,
                onPressed: () => checkoutBranch(context, ref, r.shortName),
              ),
          ],
        ),
        _Section(
          title: 'Tags',
          children: [
            for (final t in tags)
              _RefTile(
                label: t.shortName,
                selected: false,
                onPressed: () => checkoutBranch(context, ref, t.shortName),
              ),
          ],
        ),
        _Section(
          title: 'Submodules',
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
              const Padding(
                padding: EdgeInsets.only(left: 16, top: 4),
                child: Text('(none)', style: TextStyle(fontSize: 11)),
              )
            else
              for (final s in repo.submodules)
                _RefTile(
                  label: '${s.path} [${s.shortSha}] ${_statusMark(s.status)}',
                  selected: false,
                  onPressed: () {},
                ),
          ],
        ),
        _Section(
          title: 'Stashes',
          trailing: HyperlinkButton(
            onPressed: () => showStashPushDialog(context, ref),
            child: const Text('Stash…', style: TextStyle(fontSize: 11)),
          ),
          children: [
            if (repo.stashes.isEmpty)
              const Padding(
                padding: EdgeInsets.only(left: 16, top: 4),
                child: Text('(none)', style: TextStyle(fontSize: 11)),
              )
            else
              for (final s in repo.stashes)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                      HyperlinkButton(
                        onPressed: () =>
                            stashApplyAt(context, ref, s.index),
                        child: const Text('Apply', style: TextStyle(fontSize: 10)),
                      ),
                      HyperlinkButton(
                        onPressed: () =>
                            stashApplyAt(context, ref, s.index, pop: true),
                        child: const Text('Pop', style: TextStyle(fontSize: 10)),
                      ),
                      HyperlinkButton(
                        onPressed: () => stashDropAt(context, ref, s.index),
                        child: const Text('Drop', style: TextStyle(fontSize: 10)),
                      ),
                    ],
                  ),
                ),
          ],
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
          onPressed: () => checkoutBranch(context, ref, name),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Merge into current branch…',
          onPressed: () => showMergeDialog(context, ref),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Rename branch…',
          onPressed: () =>
              showRenameBranchDialog(context, ref, currentName: name),
        ),
        geMenuItem(
          menuContext: menuContext,
          label: 'Delete branch…',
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

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.children,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

class _RefTile extends StatelessWidget {
  const _RefTile({
    required this.label,
    required this.selected,
    required this.onPressed,
    this.onContextMenu,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final ValueChanged<Offset>? onContextMenu;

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
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          color: selected
              ? const Color(0xFFCCE8FF)
              : states.isHovered
                  ? const Color(0x11000000)
                  : null,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        );
      },
    ),
    );
  }
}
