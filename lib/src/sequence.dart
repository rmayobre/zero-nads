import 'dart:async';

import 'flow.dart';
import 'internal/lazy.dart';
import 'internal/typedefs.dart';
import 'iterable.dart';
import 'result.dart';

/// A lazy [Iterable] of [Result]s, where each element succeeds or fails on its
/// own.
///
/// An error thrown by a callback becomes a [Result.failure] in place of that
/// element, so one bad element does not stop the iteration. Errors thrown by
/// the underlying iterable itself, such as a `sync*` generator, still propagate.
///
/// Like any lazy [Iterable], the callbacks run again on every iteration. Call
/// [toList] to run them once and keep the results.
///
/// The members declared here work on the success values or the errors. Those
/// inherited from [Iterable], such as [where] and [fold], work on whole
/// [Result]s. This is decided by the static type, so [map] receives a [Result]
/// once a [Sequence] is assigned to an `Iterable<Result<T>>`.
///
/// ```dart
/// final ages = ['25', 'abc', '40'].attempt(int.parse).map((n) => n + 1);
/// for (final age in ages) {
///   print(age.getOrNull()); // 26, null, 41
/// }
/// ```
@lazy
extension type const Sequence<T>._(Iterable<Result<T>> _results)
    implements Iterable<Result<T>> {
  /// Creates a [Sequence] from existing [results].
  const Sequence(Iterable<Result<T>> results) : this._(results);

  /// Creates a [Sequence] in which every element of [values] is a success.
  factory Sequence.fromIterable(Iterable<T> values) =>
      Sequence(values.map(Result.success));

  /// Creates a [Sequence] of [length] elements, calling [generator] with each
  /// index from `0` to `length - 1`.
  ///
  /// [generator] is called lazily, as each element is iterated. If it throws,
  /// the error is captured as a failure of that element.
  factory Sequence.generate(int length, Transformation<int, T> generator) =>
      Sequence(
        Iterable.generate(
          length,
          (index) => Result.run(() => generator(index)),
        ),
      );

  //
  // Async
  //

  /// Asynchronous version of [Sequence.generate], for a [generator] that may
  /// return a [Future].
  ///
  /// Returns a [Flow], because an [Iterable] cannot wait for a [Future].
  /// Nothing runs until it is collected. [generator] is then called for one
  /// index at a time, after the previous element completes. If it throws or its
  /// [Future] fails, the error is captured as a failure of that element.
  static Flow<Result<T>> generateAsync<T>(
    int length,
    Transformation<int, FutureOr<T>> generator,
  ) => Iterable<int>.generate(length).attemptAsync(generator);

  /// Asynchronous version of [Sequence.fromIterable], for [values] that may be
  /// [Future]s.
  ///
  /// Returns a [Flow] that awaits the values in order, because an [Iterable]
  /// cannot wait for a [Future]. A [Future] that fails becomes a failure of that
  /// element.
  ///
  /// Futures held in a [List] or [Set] are already running, so one can fail
  /// before its turn. Those errors are kept for the [Flow] instead of being
  /// reported as unhandled, even if the [Flow] is never collected. For other
  /// iterables, create each [Future] on demand, as `ids.map(fetch)` does.
  static Flow<Result<T>> fromIterableAsync<T>(Iterable<FutureOr<T>> values) {
    if (values is List || values is Set) {
      for (final value in values) {
        if (value is Future<T>) value.ignore();
      }
    }
    return values.attemptAsync((value) => value);
  }

  //
  // Transformers
  //

  /// Transforms each success value using [transform].
  ///
  /// Failures are forwarded unchanged; exceptions thrown by [transform] are
  /// captured as a failure of that element.
  Sequence<R> map<R>(Transformation<T, R> transform) =>
      Sequence(_results.map((result) => result.map(transform)));

  /// Replaces each success with the results returned by [transform], in order.
  ///
  /// [transform] can return another [Sequence] or any iterable of [Result]s.
  /// Failures are forwarded unchanged. If [transform] throws, or the iterable
  /// it returns throws partway, the error is captured as a failure and the
  /// iteration carries on with the next element.
  Sequence<R> flatMap<R>(Transformation<T, Iterable<Result<R>>> transform) =>
      Sequence(_expand(transform));

  Iterable<Result<R>> _expand<R>(
    Transformation<T, Iterable<Result<R>>> transform,
  ) sync* {
    for (final result in _results) {
      final inner = result.map((value) => transform(value).iterator);
      while (true) {
        final hasNext = inner.map((iterator) => iterator.moveNext());
        if (!hasNext.getOrDefault(true)) break;
        yield hasNext.flatMap((_) => inner.getOrThrow().current);
        if (hasNext.isFailure) break;
      }
    }
  }

  /// Drops the success values that do not satisfy [predicate].
  ///
  /// Failures are kept; exceptions thrown by [predicate] are captured as a
  /// failure of that element.
  Sequence<T> filter(Predicate<T> predicate) =>
      flatMap((value) => [if (predicate(value)) Result.success(value)]);

  /// Drops the failures, keeping only the successes.
  ///
  /// Only failures from earlier steps are dropped. A step chained after this
  /// one can still add new failures.
  Sequence<T> ignoreFailures() =>
      Sequence(_results.where((result) => result.isSuccess));

  /// Converts each failure into a success by applying [transform] to the error.
  ///
  /// Successes are returned unchanged; exceptions thrown by [transform] are
  /// captured as a failure of that element.
  Sequence<T> recover(Transformation<Object, T> transform) =>
      Sequence(_results.map((result) => result.recover(transform)));

  /// Replaces each failure with the [Result] of applying [f] to the error.
  ///
  /// Successes are returned unchanged; exceptions thrown by [f] are captured as
  /// a failure of that element.
  Sequence<T> recoverWith(Transformation<Object, Result<T>> f) =>
      Sequence(_results.map((result) => result.recoverWith(f)));

  /// Transforms the error of each failure using [transform], keeping its
  /// original stack trace.
  ///
  /// Successes are returned unchanged; exceptions thrown by [transform] are
  /// captured as a failure of that element.
  Sequence<T> mapFailure(Transformation<Object, Object> transform) =>
      Sequence(_results.map((result) => result.mapFailure(transform)));

  /// Keeps at most the first [n] elements, counting failures.
  Sequence<T> take(int n) => Sequence(_results.take(n));

  /// Skips the first [n] elements, counting failures.
  Sequence<T> drop(int n) => Sequence(_results.skip(n));

  //
  // Side Effects
  //

  /// Calls [call] with each success value as it is iterated, then forwards the
  /// element unchanged.
  ///
  /// Unlike [Result.onSuccess], an exception thrown by [call] does not
  /// propagate. It is captured as a failure of that element.
  Sequence<T> onSuccess(ValueCallable<T> call) => map((value) {
    call(value);
    return value;
  });

  /// Calls [call] with the error of each failure as it is iterated, then
  /// forwards the element unchanged.
  ///
  /// Unlike [Result.onFailure], an exception thrown by [call] does not
  /// propagate. It replaces the failure of that element.
  Sequence<T> onFailure(ValueCallable<Object> call) => Sequence(
    _results.map(
      (result) => result.recoverWith((error) {
        call(error);
        return result;
      }),
    ),
  );
}
