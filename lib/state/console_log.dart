import 'package:flutter_riverpod/flutter_riverpod.dart';

/// BOUNDARY: console text only. GitExecutable pushes lines here.
/// Do not run git from UI just to log.
class ConsoleLogNotifier extends Notifier<List<String>> {
  static const maxLines = 2000;

  @override
  List<String> build() => const [];

  void append(String line) {
    final next = [...state, ...line.split('\n')];
    if (next.length > maxLines) {
      state = next.sublist(next.length - maxLines);
    } else {
      state = next;
    }
  }

  void clear() => state = const [];
}

final consoleLogProvider =
    NotifierProvider<ConsoleLogNotifier, List<String>>(ConsoleLogNotifier.new);
