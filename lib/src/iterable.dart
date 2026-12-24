import 'flow.dart';
import 'internal/typedefs.dart';
import 'option.dart';
import 'result.dart';
import 'sequence.dart';

/// Extensions on [Iterable] for converting to zero-nads types.
extension IterableExtensions<T> on Iterable<T> {
  /// Wraps this [Iterable] in a lazy [Flow] that emits its elements in order.
  Flow<T> flow() => Flow.fromIterable(this);

  /// Lazily applies [transform] to each element, capturing each outcome in a
  /// [Sequence].
  ///
  /// If [transform] throws, the error becomes a failure of that element and the
  /// iteration carries on.
  Sequence<R> attempt<R>(Transformation<T, R> transform) =>
      Sequence.fromIterable(this).map(transform);
}

/// Extensions on an [Iterable] of nullable elements.
extension IterableOptionTransformer<T extends Object> on Iterable<T?> {
  /// Lazily wraps each element in an [Option].
  ///
  /// `null` elements become [Option.nothing], so the length is preserved.
  Iterable<Option<T>> options() sync* {
    for (final element in this) {
      yield Option(element);
    }
  }
}

/// Extensions on an [Iterable] of [Option]s.
extension IterableOptionExtensions<T extends Object> on Iterable<Option<T>> {
  /// Lazily unwraps the options that hold a value, dropping the empty ones.
  Iterable<T> somes() => map((option) => option.getOrNull()).nonNulls;
}

/// Extensions on an [Iterable] of [Result]s.
extension IterableResultExtensions<T> on Iterable<Result<T>> {
  /// Collects the success values, in order, into a single [Result].
  ///
  /// The first failure is forwarded unchanged, and the elements after it are
  /// not visited. An empty iterable is a success holding an empty list.
  Result<List<T>> combine() {
    final values = <T>[];
    for (final result in this) {
      if (result.isFailure) return result.map((_) => values);
      values.add(result.getOrThrow());
    }
    return Result.success(values);
  }

  /// Splits the results into success values and failure errors, each in order.
  ///
  /// The stack traces of the failures are not kept.
  ({List<T> successes, List<Object> failures}) partition() {
    final successes = <T>[];
    final failures = <Object>[];
    for (final result in this) {
      result.onSuccess(successes.add).onFailure(failures.add);
    }
    return (successes: successes, failures: failures);
  }
}
