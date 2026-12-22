import 'dart:async';

import 'internal/eager.dart';
import 'internal/throws.dart';
import 'internal/typedefs.dart';
import 'flow.dart';
import 'preconditions.dart';
import 'task.dart';

/// An eager, stateful hot-stream wrapper that holds the latest value of type [T]
/// and broadcasts subsequent changes to all listeners.
///
/// Unlike [Flow], [Snapshot] always has a current [value]. Consecutive duplicate
/// values are suppressed — the stream only emits when the value actually changes.
/// An optional [source] stream can be supplied to seed the snapshot from an
/// external producer.
///
/// Snapshots derived with [map], [filter], [onEach], [take], or [drop] update
/// synchronously with their parent, so their [value] is never out of date.
/// Streams returned by [collect] still deliver events asynchronously.
///
/// Call [close] when a snapshot is no longer needed.
@eager
extension type Snapshot<T>._(_SnapshotState<T> _data) implements Object {
  // @throws because source.listen() throws StateError if source is a
  // single-subscription stream that already has a listener.

  /// Creates a [Snapshot] with the given [initial] value.
  ///
  /// If [source] is provided its events are forwarded into the snapshot,
  /// deduplicated against the current [value], and the snapshot closes when
  /// [source] does. Throws [StateError] if [source] is a single-subscription
  /// stream that already has a listener.
  @throws
  factory Snapshot(T initial, [Stream<T>? source]) {
    final data = _SnapshotState<T>(initial);
    if (source != null) data.listenTo(source);
    return Snapshot._(data);
  }

  /// The current value held by this snapshot.
  ///
  /// The last value stays readable after the snapshot is closed.
  T get value => _data.value;

  /// Updates the current value and broadcasts it to all listeners.
  ///
  /// Setting the same value that is already held is a no-op. Throws
  /// [StateError], leaving [value] unchanged, if this snapshot is closed.
  @throws
  set value(T v) {
    if (v == _data.value) return;
    check(!_data.isClosed, () => 'Cannot set the value of a closed Snapshot');
    _data.update(v);
  }

  /// Whether this snapshot is closed, either by [close] or because its source
  /// ended.
  bool get isClosed => _data.isClosed;

  /// Closes this snapshot and every snapshot derived from it.
  ///
  /// Stops listening to the source stream or parent snapshot and closes the
  /// stream returned by [collect], which lets a pending [fold] or [forEach]
  /// complete. The parent snapshot is unaffected. Calling this more than once
  /// has no further effect.
  Future<void> close() => _data.close();

  // @throws because transformer is called immediately to derive the initial value.

  /// Returns a new [Snapshot] whose value is the result of applying [transformer]
  /// to the current value, and which reflects future transformed events.
  @throws
  Snapshot<R> map<R>(Transformation<T, R> transformer) => Snapshot._(
    _data.derive(
      transformer(_data.value),
      (value, child) => child.update(transformer(value)),
    ),
  );

  /// Returns a new [Snapshot] backed by the stream produced by [transformer],
  /// with [initial] as the starting value.
  ///
  /// The caller must supply [initial] because a synchronous starting value
  /// cannot be derived from an async [Flow].
  // flatMap cannot derive an initial value synchronously, so the caller supplies one.
  Snapshot<R> flatMap<R>(Transformation<T, Flow<R>> transformer, R initial) =>
      Snapshot(
        initial,
        _data.controller.stream.asyncExpand((s) => transformer(s).collect()),
      );

  /// Returns a new [Snapshot] that forwards only elements satisfying [predicate].
  ///
  /// The current [value] is always preserved as the initial value regardless of
  /// whether it passes [predicate].
  Snapshot<T> filter(Predicate<T> predicate) => Snapshot._(
    _data.derive(_data.value, (value, child) {
      if (predicate(value)) child.update(value);
    }),
  );

  /// Applies [process] to each emitted element as a side effect, then forwards
  /// the element unchanged.
  Snapshot<T> onEach(ValueCallable<T> process) => Snapshot._(
    _data.derive(_data.value, (value, child) {
      process(value);
      child.update(value);
    }),
  );

  /// Returns a new [Snapshot] limited to the next [n] emitted events, after
  /// which it closes.
  Snapshot<T> take(int n) {
    var remaining = n;
    final child = _data.derive<T>(_data.value, (value, child) {
      child.update(value);
      if (--remaining <= 0) child.close();
    });
    if (n <= 0) child.close();
    return Snapshot._(child);
  }

  /// Returns a new [Snapshot] that skips the next [n] emitted events.
  ///
  /// Throws [RangeError] if [n] is negative.
  @throws
  Snapshot<T> drop(int n) {
    var remaining = RangeError.checkNotNegative(n, 'n');
    return Snapshot._(
      _data.derive(_data.value, (value, child) {
        if (remaining > 0) {
          remaining--;
        } else {
          child.update(value);
        }
      }),
    );
  }

  //
  // Transformers
  //

  /// Exposes the underlying broadcast stream as a lazy [Flow].
  Flow<T> flow() => Flow(() => _data.controller.stream);

  /// Returns the underlying broadcast [Stream] directly.
  Stream<T> collect() => _data.controller.stream;

  /// Folds all emitted elements into a single value using [combine], starting
  /// from [initial]. Returns a [Task] that resolves when the snapshot closes.
  Task<R> fold<R>(R initial, Reducer<R, T> combine) =>
      Task(() => _data.controller.stream.fold(initial, combine));

  /// Calls [process] with each value as it is emitted.
  ///
  /// The returned [Future] completes when the snapshot closes. It completes with
  /// an error, and iteration stops, if the snapshot emits an error or [process]
  /// throws.
  @throws
  Future<void> forEach(ValueCallable<T> process) async {
    await for (final element in collect()) {
      process(element);
    }
  }
}

final class _SnapshotState<T> {
  T value;

  final StreamController<T> controller; // Broadcast controller

  /// Derived snapshots, notified synchronously so they never hold a stale value.
  final List<_SnapshotObserver<T>> _observers = [];

  /// Values not yet delivered to [_observers]. Holds more than one entry only
  /// when an observer updates this snapshot while it is being notified.
  final List<T> _pending = [];

  bool _notifying = false;

  bool isClosed = false;

  /// Detaches this state from its source stream or parent snapshot.
  FutureOr<void> Function()? _detach;

  _SnapshotState(this.value) : controller = StreamController<T>.broadcast();

  void listenTo(Stream<T> source) {
    final subscription = source.listen(
      update,
      onError: addError,
      onDone: close,
    );
    _detach = subscription.cancel;
  }

  _SnapshotState<R> derive<R>(
    R initial,
    void Function(T value, _SnapshotState<R> child) onValue,
  ) {
    final child = _SnapshotState<R>(initial);
    if (isClosed) {
      child.close();
      return child;
    }
    final _SnapshotObserver<T> observer = (
      onValue: (value) {
        if (child.isClosed) return;
        try {
          onValue(value, child);
        } catch (error, stackTrace) {
          child.addError(error, stackTrace);
        }
      },
      onError: child.addError,
      onClose: child.close,
    );
    _observers.add(observer);
    child._detach = () {
      _observers.remove(observer);
    };
    return child;
  }

  void update(T newValue) {
    if (isClosed || newValue == value) return;
    value = newValue;
    controller.add(newValue);
    _pending.add(newValue);
    // The outer call delivers this value once it is done with the current one,
    // so observers always see values in the order they were set.
    if (_notifying) return;
    _notifying = true;
    while (_pending.isNotEmpty) {
      final next = _pending.removeAt(0);
      for (final observer in _observers.toList()) {
        observer.onValue(next);
      }
    }
    _notifying = false;
  }

  void addError(Object error, StackTrace stackTrace) {
    if (isClosed) return;
    controller.addError(error, stackTrace);
    for (final observer in _observers.toList()) {
      observer.onError(error, stackTrace);
    }
  }

  Future<void> close() async {
    if (isClosed) return;
    isClosed = true;
    final detached = _detach?.call();
    _detach = null;
    controller.close();
    for (final observer in _observers.toList()) {
      observer.onClose();
    }
    _observers.clear();
    await detached;
  }
}

typedef _SnapshotObserver<T> = ({
  void Function(T value) onValue,
  void Function(Object error, StackTrace stackTrace) onError,
  void Function() onClose,
});
