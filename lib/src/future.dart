import 'result.dart';
import 'task.dart';

/// Extensions on [Future] for converting to zero-nads types.
extension FutureExtensions<T> on Future<T> {
  /// Wraps this [Future] in a [Task].
  ///
  /// A [Future] is already running by the time it is wrapped, so only the steps
  /// chained onto the [Task] are deferred. Every [Task.run] call resolves with
  /// this same [Future]. To defer the work itself, construct the [Task] from a
  /// function instead: `Task(() => load())`.
  Task<T> task() => Task(() => this);

  /// Captures the outcome of this [Future] in a [Result].
  ///
  /// The returned [Future] never fails: an error becomes a failure that keeps
  /// its stack trace.
  Future<Result<T>> result() => Result.runAsync(() => this);
}
