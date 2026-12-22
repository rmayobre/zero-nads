import 'flow.dart';
import 'option.dart';

/// Extensions on [Iterable] for converting to zero-nads types.
extension IterableExtensions<T> on Iterable<T> {
  /// Wraps this [Iterable] in a lazy [Flow] that emits its elements in order.
  Flow<T> flow() => Flow.fromIterable(this);
}

/// Extensions on an [Iterable] of nullable elements.
extension IterableOptionTransformer<T extends Object> on Iterable<T?> {
  /// Lazily wraps each element in an [Option].
  ///
  /// `null` elements become [Option.nothing], so the length is preserved.
  Iterable<Option<T>> options<R extends Object>() sync* {
    for (final element in this) {
      yield Option(element);
    }
  }
}
