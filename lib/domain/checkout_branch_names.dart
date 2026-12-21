/// BOUNDARY: names used by the checkout-branch dialog. No git process.
class CheckoutBranchNames {
  const CheckoutBranchNames._();

  static String remotePrefix(String remoteBranch, Iterable<String> remotes) {
    final sorted = remotes.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final remote in sorted) {
      if (remoteBranch.startsWith('$remote/')) return remote;
    }
    final slash = remoteBranch.indexOf('/');
    return slash <= 0 ? '' : remoteBranch.substring(0, slash);
  }

  static String localNameForRemote(
    String remoteBranch,
    Iterable<String> remotes,
  ) {
    final remote = remotePrefix(remoteBranch, remotes);
    if (remote.isEmpty) return remoteBranch;
    return remoteBranch.substring(remote.length + 1);
  }

  static String customLocalName({
    required String remoteBranch,
    required Iterable<String> remotes,
    required Iterable<String> localBranches,
  }) {
    final remote = remotePrefix(remoteBranch, remotes);
    final local = localNameForRemote(remoteBranch, remotes);
    var candidate = remote.isEmpty ? local : '${remote}_$local';
    var i = 2;
    final existing = localBranches.map((e) => e.toLowerCase()).toSet();
    while (existing.contains(candidate.toLowerCase())) {
      candidate = remote.isEmpty ? '${local}_$i' : '${remote}_${local}_$i';
      i++;
    }
    return candidate;
  }
}
