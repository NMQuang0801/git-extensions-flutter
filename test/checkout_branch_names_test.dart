import 'package:flutter_test/flutter_test.dart';
import 'package:git_extensions_flutter/domain/checkout_branch_names.dart';

void main() {
  test('remote checkout names match Git Extensions defaults', () {
    expect(
      CheckoutBranchNames.localNameForRemote('origin/main', ['origin']),
      'main',
    );
    expect(
      CheckoutBranchNames.customLocalName(
        remoteBranch: 'origin/main',
        remotes: ['origin'],
        localBranches: ['main'],
      ),
      'origin_main',
    );
    expect(
      CheckoutBranchNames.customLocalName(
        remoteBranch: 'origin/main',
        remotes: ['origin'],
        localBranches: ['main', 'origin_main'],
      ),
      'origin_main_2',
    );
  });
}
