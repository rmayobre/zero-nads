import 'dart:async';
import 'package:test/test.dart';
import 'package:zero_nads/zero_nads.dart';

void main() {
  group('Snapshot', () {
    group('constructor', () {
      test('holds initial value', () {
        expect(Snapshot(42).value, 42);
      });

      test('accepts a source stream and updates value when it emits', () async {
        final controller = StreamController<int>.broadcast();
        final s = Snapshot(0, controller.stream);
        expect(s.value, 0);
        controller.add(5);
        await Future.delayed(Duration.zero);
        expect(s.value, 5);
        await controller.close();
      });

      test('closes internal stream when source closes', () async {
        final controller = StreamController<int>();
        final s = Snapshot(0, controller.stream);
        final emitted = <int>[];
        s.collect().listen(emitted.add);
        controller.add(1);
        await controller.close();
        await Future.delayed(Duration.zero);
        expect(emitted, [1]);
      });
    });

    group('value setter', () {
      test('updates the current value', () {
        final s = Snapshot(1);
        s.value = 2;
        expect(s.value, 2);
      });

      test('broadcasts new value to listeners', () async {
        final s = Snapshot(0);
        final emitted = <int>[];
        s.collect().listen(emitted.add);
        s.value = 7;
        await Future.delayed(Duration.zero);
        expect(emitted, [7]);
      });

      test('deduplicates consecutive equal values', () async {
        final s = Snapshot(1);
        final emitted = <int>[];
        s.collect().listen(emitted.add);
        s.value = 1;
        s.value = 2;
        s.value = 2;
        s.value = 3;
        await Future.delayed(Duration.zero);
        expect(emitted, [2, 3]);
      });
    });

    group('map', () {
      test('transforms the initial value', () {
        final mapped = Snapshot(5).map((x) => x * 2);
        expect(mapped.value, 10);
      });

      test('streams transformed values when source updates', () async {
        final s = Snapshot(1);
        final mapped = s.map((x) => x * 10);
        final emitted = <int>[];
        mapped.collect().listen(emitted.add);
        s.value = 3;
        await Future.delayed(Duration.zero);
        expect(emitted, [30]);
      });
    });

    group('flatMap', () {
      test('uses the provided initial value', () {
        final s = Snapshot(1);
        final flat = s.flatMap((_) => Flow.fromIterable([10, 20]), 0);
        expect(flat.value, 0);
      });

      test('expands each update into a flow', () async {
        final s = Snapshot(1);
        final flat = s.flatMap((x) => Flow.fromIterable([x * 10, x * 100]), 0);
        final emitted = <int>[];
        flat.collect().listen(emitted.add);
        s.value = 2;
        await Future.delayed(const Duration(milliseconds: 10));
        expect(emitted, containsAll([20, 200]));
      });
    });

    group('filter', () {
      test('preserves current value regardless of predicate', () {
        final filtered = Snapshot(3).filter((x) => x.isEven);
        expect(filtered.value, 3);
      });

      test('only forwards values satisfying the predicate', () async {
        final s = Snapshot(0);
        final filtered = s.filter((x) => x.isEven);
        final emitted = <int>[];
        filtered.collect().listen(emitted.add);
        s.value = 1;
        s.value = 2;
        s.value = 3;
        s.value = 4;
        await Future.delayed(Duration.zero);
        expect(emitted, [2, 4]);
      });
    });

    group('onEach', () {
      test('calls side effect for each emitted value', () async {
        final s = Snapshot(0);
        final seen = <int>[];
        final s2 = s.onEach(seen.add);
        s2.collect().listen((_) {});
        s.value = 1;
        s.value = 2;
        await Future.delayed(Duration.zero);
        expect(seen, [1, 2]);
      });
    });

    group('take', () {
      test('limits to the first n emitted events', () async {
        final s = Snapshot(0);
        final taken = s.take(2);
        final emitted = <int>[];
        taken.collect().listen(emitted.add);
        s.value = 1;
        s.value = 2;
        s.value = 3;
        await Future.delayed(Duration.zero);
        expect(emitted, [1, 2]);
      });
    });

    group('drop', () {
      test('skips the first n emitted events', () async {
        final s = Snapshot(0);
        final dropped = s.drop(2);
        final emitted = <int>[];
        dropped.collect().listen(emitted.add);
        s.value = 1;
        s.value = 2;
        s.value = 3;
        await Future.delayed(Duration.zero);
        expect(emitted, [3]);
      });
    });

    group('flow', () {
      test('returns a Flow that emits future updates', () async {
        final s = Snapshot(0);
        final flow = s.flow();
        final emitted = <int>[];
        flow.collect().listen(emitted.add);
        s.value = 1;
        await Future.delayed(Duration.zero);
        expect(emitted, [1]);
      });
    });

    group('collect', () {
      test('returns the underlying broadcast stream', () async {
        final s = Snapshot(0);
        final emitted = <int>[];
        s.collect().listen(emitted.add);
        s.value = 7;
        await Future.delayed(Duration.zero);
        expect(emitted, [7]);
      });
    });

    group('fold', () {
      test('accumulates values until the stream closes', () async {
        final controller = StreamController<int>();
        final s = Snapshot(0, controller.stream);
        final foldFuture = s.fold(0, (acc, x) => acc + x).run();
        controller.add(1);
        controller.add(2);
        controller.add(3);
        await controller.close();
        expect(await foldFuture, 6);
      });
    });

    group('forEach', () {
      test('calls process for each emitted value', () async {
        final s = Snapshot(0);
        final seen = <int>[];
        s.forEach(seen.add);
        s.value = 1;
        s.value = 2;
        await Future.delayed(const Duration(milliseconds: 5));
        expect(seen, containsAll([1, 2]));
      });
    });

    group('close', () {
      test('completes a pending fold and forEach', () async {
        final s = Snapshot(0);
        final sum = s.fold(0, (acc, x) => acc + x).run();
        final seen = <int>[];
        final done = s.forEach(seen.add);
        s.value = 1;
        s.value = 2;
        await s.close();
        expect(await sum, 3);
        await done;
        expect(seen, [1, 2]);
      });

      test('keeps the last value and rejects new ones', () async {
        final s = Snapshot(1);
        await s.close();
        expect(s.isClosed, isTrue);
        expect(() => s.value = 2, throwsStateError);
        expect(s.value, 1);
      });

      test('can be called more than once', () async {
        final s = Snapshot(1);
        await s.close();
        await s.close();
        expect(s.isClosed, isTrue);
      });

      test('cancels the source subscription', () async {
        final controller = StreamController<int>();
        final s = Snapshot(0, controller.stream);
        expect(controller.hasListener, isTrue);
        await s.close();
        expect(controller.hasListener, isFalse);
      });

      test('happens when the source ends, without losing the value', () async {
        final s = Snapshot(0, Stream.fromIterable([1]));
        await s.collect().drain<void>();
        expect(s.isClosed, isTrue);
        expect(() => s.value = 9, throwsStateError);
        expect(s.value, 1);
      });

      test('closes derived snapshots but not the parent', () async {
        final parent = Snapshot(0);
        final child = parent.map((x) => x + 1);
        final sibling = parent.filter((_) => true);
        await child.close();
        expect(parent.isClosed, isFalse);
        parent.value = 5;
        expect(child.value, 1);
        expect(sibling.value, 5);
        await parent.close();
        expect(sibling.isClosed, isTrue);
      });

      test('derived from a closed snapshot is already closed', () async {
        final parent = Snapshot(2);
        await parent.close();
        final child = parent.map((x) => x * 2);
        expect(child.value, 4);
        expect(child.isClosed, isTrue);
      });
    });

    group('derived values', () {
      test('are current as soon as the parent changes', () {
        final s = Snapshot(1);
        final mapped = s.map((x) => x * 2);
        final chained = mapped.filter((x) => x > 4).onEach((_) {});
        s.value = 2;
        expect(mapped.value, 4);
        expect(chained.value, 2);
        s.value = 5;
        expect(mapped.value, 10);
        expect(chained.value, 10);
      });

      test('follow take and drop limits', () {
        final s = Snapshot(0);
        final taken = s.take(1);
        final dropped = s.drop(1);
        s.value = 1;
        expect((taken.value, dropped.value), (1, 0));
        expect(taken.isClosed, isTrue);
        s.value = 2;
        expect((taken.value, dropped.value), (1, 2));
        expect(s.take(0).isClosed, isTrue);
        expect(() => s.drop(-1), throwsRangeError);
      });

      test('stay in order when an observer updates the parent', () async {
        final s = Snapshot(0);
        s.onEach((x) {
          if (x > 3) s.value = 0;
        });
        final mapped = s.map((x) => x * 10);
        final emitted = <int>[];
        mapped.collect().listen(emitted.add);
        s.value = 4;
        expect((s.value, mapped.value), (0, 0));
        await Future<void>.delayed(Duration.zero);
        expect(emitted, [40, 0]);
      });

      test('forward errors from the source and from callbacks', () async {
        final controller = StreamController<int>();
        final s = Snapshot(1, controller.stream);
        final mapped = s.map((x) => 10 ~/ x);
        final errors = <Object>[];
        mapped.collect().listen((_) {}, onError: errors.add);
        controller.addError(StateError('boom'));
        controller.add(0);
        controller.add(5);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        expect(errors, hasLength(2));
        expect(errors.first, isStateError);
        expect(mapped.value, 2);
        await s.close();
      });

      test('work through a wider static type', () {
        final ints = Snapshot<int>(1);
        final Snapshot<num> nums = ints;
        final mapped = nums.map((x) => x / 2);
        final kept = nums.filter((x) => x > 0);
        ints.value = 3;
        expect((mapped.value, kept.value), (1.5, 3));
      });
    });

    group('nesting', () {
      test('holds other wrapper types and nullable values', () {
        final s = Snapshot(Option(1));
        s.value = Option<int>.nothing();
        expect(s.value.isNone, isTrue);
        final n = Snapshot<int?>(1);
        n.value = null;
        expect(n.value, isNull);
      });
    });
  });
}
