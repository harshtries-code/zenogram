/// Runs [tasks] with at most [maxParallel] in flight at once.
///
/// Tasks start in list order in waves: every wave awaits all of its tasks
/// before the next wave starts. If any task in a wave throws, the error is
/// rethrown after the wave settles and later waves are skipped.
Future<void> runWithParallelLimit(
  int maxParallel,
  List<Future<void> Function()> tasks,
) async {
  final limit = maxParallel < 1 ? 1 : maxParallel;
  for (var start = 0; start < tasks.length; start += limit) {
    final end = (start + limit).clamp(0, tasks.length);
    final wave = tasks.sublist(start, end);
    Object? firstError;
    StackTrace? firstStack;
    await Future.wait(
      wave.map((task) async {
        try {
          await task();
        } catch (error, stack) {
          firstError ??= error;
          firstStack ??= stack;
        }
      }),
      eagerError: false,
    );
    if (firstError != null) {
      Error.throwWithStackTrace(firstError!, firstStack!);
    }
  }
}
