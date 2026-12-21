import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/checkout_branch_names.dart';
import '../../domain/git_ref.dart';
import '../../state/checkout_settings.dart';
import '../../state/repo_controller.dart';

enum _RemoteCheckoutMode { resetLocal, customName, detached }

class _CheckoutChoice {
  const _CheckoutChoice({
    required this.branch,
    required this.remote,
    required this.mode,
    required this.localName,
    required this.changes,
    required this.setDefault,
  });

  final String branch;
  final bool remote;
  final _RemoteCheckoutMode mode;
  final String localName;
  final CheckoutLocalChanges changes;
  final bool setDefault;
}

/// BOUNDARY: checkout branch dialog. Git failures → GitModule.checkoutBranch.
Future<void> showCheckoutBranchDialog(
  BuildContext context,
  WidgetRef ref, {
  String? branch,
  bool remote = false,
}) async {
  final repo = ref.read(repoControllerProvider);
  if (!repo.isOpen) return;

  final locals = repo.refs
      .where((r) => r.kind == GitRefKind.localBranch)
      .map((r) => r.shortName)
      .toList();
  final remotes = repo.refs
      .where(
        (r) =>
            r.kind == GitRefKind.remoteBranch && !r.shortName.endsWith('/HEAD'),
      )
      .map((r) => r.shortName)
      .toList();
  if (locals.isEmpty && remotes.isEmpty) return;

  final saved =
      ref.read(checkoutSettingsProvider).value ??
      CheckoutLocalChanges.dontChange;
  final choice = await showDialog<_CheckoutChoice>(
    context: context,
    builder: (ctx) => _CheckoutBranchDialog(
      locals: locals,
      remotes: remotes,
      remoteNames: repo.remoteUrls.keys.toList(),
      currentBranch: repo.currentBranch,
      initialBranch: branch,
      initialRemote:
          remote ||
          (branch != null && remotes.contains(branch)) ||
          (locals.isEmpty && remotes.isNotEmpty),
      hasLocalChanges: repo.changeCount > 0,
      initialChanges: saved,
      moduleCounts: (name) =>
          ref.read(repoControllerProvider).module!.commitCountLabel(name),
    ),
  );
  if (choice == null || !context.mounted) return;

  if (choice.setDefault && choice.changes != CheckoutLocalChanges.reset) {
    await ref.read(checkoutSettingsProvider.notifier).setAction(choice.changes);
  }
  if (!context.mounted) return;
  await _performCheckout(context, ref, choice);
}

Future<void> _performCheckout(
  BuildContext context,
  WidgetRef ref,
  _CheckoutChoice choice,
) async {
  final module = ref.read(repoControllerProvider).module;
  if (module == null) return;

  if (choice.remote && choice.mode == _RemoteCheckoutMode.customName) {
    if (choice.localName.isEmpty) {
      await _showError(context, 'Custom branch name is empty.');
      return;
    }
    final valid = await module.isValidBranchName(choice.localName);
    if (!valid) {
      if (context.mounted) {
        await _showError(
          context,
          '"${choice.localName}" is not a valid branch name.',
        );
      }
      return;
    }
  }

  if (choice.remote && choice.mode == _RemoteCheckoutMode.resetLocal) {
    final localSha = await module.revParse(choice.localName);
    final remoteSha = await module.revParse(choice.branch);
    if (localSha != null && remoteSha != null && localSha != remoteSha) {
      final base = await module.mergeBase(choice.localName, choice.branch);
      final fastForward = base != null && localSha == base;
      if (!fastForward && context.mounted) {
        final ok = await _confirm(
          context,
          title: 'Reset branch',
          message:
              'You are going to reset the "${choice.localName}" branch to ${choice.branch} and discard commits that are not on that revision.\n\nAre you sure?',
          action: 'Reset',
        );
        if (ok != true) return;
      }
    }
  }

  var stashed = false;
  try {
    if (choice.changes == CheckoutLocalChanges.stash &&
        ref.read(repoControllerProvider).changeCount > 0) {
      await module.stashPush(
        message: 'Auto stash before checkout',
        includeUntracked: true,
      );
      stashed = true;
    }

    await module.checkoutBranch(
      choice.branch,
      merge: choice.changes == CheckoutLocalChanges.merge,
      force: choice.changes == CheckoutLocalChanges.reset,
      createBranch:
          choice.remote && choice.mode == _RemoteCheckoutMode.customName
          ? choice.localName
          : null,
      resetBranch:
          choice.remote && choice.mode == _RemoteCheckoutMode.resetLocal
          ? choice.localName
          : null,
      track:
          choice.remote &&
          (choice.mode == _RemoteCheckoutMode.customName ||
              choice.mode == _RemoteCheckoutMode.resetLocal),
    );
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();

    if (stashed && context.mounted) {
      final pop = await _confirm(
        context,
        title: 'Auto stash',
        message: 'Apply stashed items to working directory again?',
        action: 'Apply',
      );
      if (pop == true) {
        await module.stashPop(0);
        await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
      }
    }
  } catch (e) {
    await ref.read(repoControllerProvider.notifier).refreshAfterMutation();
    if (context.mounted) {
      await displayInfoBar(
        context,
        builder: (ctx, close) => InfoBar(
          title: const Text('Checkout failed'),
          content: Text('$e'),
          severity: InfoBarSeverity.error,
          onClose: close,
        ),
      );
    }
  }
}

Future<void> _showError(BuildContext context, String message) {
  return displayInfoBar(
    context,
    builder: (ctx, close) => InfoBar(
      title: const Text('Checkout branch'),
      content: Text(message),
      severity: InfoBarSeverity.error,
      onClose: close,
    ),
  );
}

Future<bool?> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => ContentDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        Button(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
}

class _CheckoutBranchDialog extends StatefulWidget {
  const _CheckoutBranchDialog({
    required this.locals,
    required this.remotes,
    required this.remoteNames,
    required this.currentBranch,
    required this.initialBranch,
    required this.initialRemote,
    required this.hasLocalChanges,
    required this.initialChanges,
    required this.moduleCounts,
  });

  final List<String> locals;
  final List<String> remotes;
  final List<String> remoteNames;
  final String? currentBranch;
  final String? initialBranch;
  final bool initialRemote;
  final bool hasLocalChanges;
  final CheckoutLocalChanges initialChanges;
  final Future<String> Function(String branch) moduleCounts;

  @override
  State<_CheckoutBranchDialog> createState() => _CheckoutBranchDialogState();
}

class _CheckoutBranchDialogState extends State<_CheckoutBranchDialog> {
  late bool _remote;
  String? _selected;
  var _mode = _RemoteCheckoutMode.resetLocal;
  late final TextEditingController _customName;
  late CheckoutLocalChanges _changes;
  var _setDefault = false;
  var _countLabel = '-';
  var _countGen = 0;

  List<String> get _branches => _remote ? widget.remotes : widget.locals;

  String get _localName {
    final branch = _selected;
    if (branch == null) return '';
    return CheckoutBranchNames.localNameForRemote(branch, widget.remoteNames);
  }

  bool get _localExists => widget.locals.contains(_localName);

  @override
  void initState() {
    super.initState();
    _remote = widget.initialRemote;
    _changes = widget.hasLocalChanges
        ? widget.initialChanges
        : CheckoutLocalChanges.dontChange;
    _customName = TextEditingController();
    _selected = _initialSelection();
    _syncCustomName();
    _refreshCount();
  }

  String? _initialSelection() {
    final branches = _branches;
    if (branches.isEmpty) return null;
    final initial = widget.initialBranch;
    if (initial != null && branches.contains(initial)) return initial;
    if (!_remote &&
        widget.currentBranch != null &&
        branches.contains(widget.currentBranch)) {
      return widget.currentBranch;
    }
    return branches.first;
  }

  void _syncCustomName() {
    final branch = _selected;
    if (branch == null || !_remote) {
      _customName.text = '';
      return;
    }
    _customName.text = CheckoutBranchNames.customLocalName(
      remoteBranch: branch,
      remotes: widget.remoteNames,
      localBranches: widget.locals,
    );
  }

  Future<void> _refreshCount() async {
    final branch = _selected;
    final gen = ++_countGen;
    if (branch == null) {
      setState(() => _countLabel = '-');
      return;
    }
    setState(() => _countLabel = '-');
    final label = await widget.moduleCounts(branch);
    if (!mounted || gen != _countGen) return;
    setState(() => _countLabel = label);
  }

  @override
  void dispose() {
    _customName.dispose();
    super.dispose();
  }

  void _submit() {
    final branch = _selected;
    if (branch == null || branch.isEmpty) return;
    Navigator.pop(
      context,
      _CheckoutChoice(
        branch: branch,
        remote: _remote,
        mode: _mode,
        localName: _mode == _RemoteCheckoutMode.customName
            ? _customName.text.trim()
            : _localName,
        changes: widget.hasLocalChanges
            ? _changes
            : CheckoutLocalChanges.dontChange,
        setDefault: _setDefault,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ContentDialog(
      constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
      title: const Text('Checkout branch'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RadioGroup<bool>(
                groupValue: _remote,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _remote = value;
                    _selected = _initialSelection();
                    _syncCustomName();
                  });
                  _refreshCount();
                },
                child: const Row(
                  children: [
                    RadioButton<bool>(
                      value: false,
                      content: Text('Local branch'),
                    ),
                    SizedBox(width: 16),
                    RadioButton<bool>(
                      value: true,
                      content: Text('Remote branch'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const SizedBox(
                    width: 92,
                    child: Text(
                      'Select branch',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  Expanded(
                    child: ComboBox<String>(
                      key: const Key('checkout-branch-select'),
                      value: _branches.contains(_selected) ? _selected : null,
                      isExpanded: true,
                      items: [
                        for (final name in _branches)
                          ComboBoxItem(value: name, child: Text(name)),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _selected = value;
                          _syncCustomName();
                        });
                        _refreshCount();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 64,
                    child: Text(
                      _countLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF666666),
                      ),
                    ),
                  ),
                ],
              ),
              if (_remote) ...[
                const SizedBox(height: 12),
                RadioGroup<_RemoteCheckoutMode>(
                  groupValue: _mode,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _mode = value);
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          RadioButton<_RemoteCheckoutMode>(
                            value: _RemoteCheckoutMode.resetLocal,
                            content: Text(
                              _localExists
                                  ? 'Reset local branch with the name:'
                                  : 'Create local branch with same name:',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _localName.isEmpty ? '' : "'$_localName'",
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const RadioButton<_RemoteCheckoutMode>(
                            value: _RemoteCheckoutMode.customName,
                            content: Text(
                              'Create local branch with custom name:',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextBox(
                              key: const Key('checkout-custom-name'),
                              controller: _customName,
                              enabled: _mode == _RemoteCheckoutMode.customName,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const RadioButton<_RemoteCheckoutMode>(
                        value: _RemoteCheckoutMode.detached,
                        content: Text('Checkout the commit (in detached head)'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFC8C8C8)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Local changes',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    RadioGroup<CheckoutLocalChanges>(
                      groupValue: _changes,
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _changes = value;
                          if (value == CheckoutLocalChanges.reset) {
                            _setDefault = false;
                          }
                        });
                      },
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const RadioButton<CheckoutLocalChanges>(
                            value: CheckoutLocalChanges.dontChange,
                            content: Text("Don't change"),
                          ),
                          const RadioButton<CheckoutLocalChanges>(
                            value: CheckoutLocalChanges.merge,
                            content: Text('Merge'),
                          ),
                          const RadioButton<CheckoutLocalChanges>(
                            value: CheckoutLocalChanges.stash,
                            content: Text('Stash'),
                          ),
                          const RadioButton<CheckoutLocalChanges>(
                            value: CheckoutLocalChanges.reset,
                            content: Text('Reset'),
                          ),
                          Checkbox(
                            checked: _setDefault,
                            onChanged: _changes == CheckoutLocalChanges.reset
                                ? null
                                : (value) => setState(
                                    () => _setDefault = value ?? false,
                                  ),
                            content: const Text('Set as default'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        Button(
          key: const Key('checkout-cancel'),
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('checkout-confirm'),
          onPressed: _selected == null ? null : _submit,
          child: const Text('Checkout'),
        ),
      ],
    );
  }
}
