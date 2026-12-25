import 'dart:async';

import 'package:test/test.dart';
import 'package:zero_nads/zero_nads.dart';

/// Success values as they are, and errors as `'!error'`.
List<Object?> outcomes<T>(Iterable<Result<T>> results) => [
  for (final result in results)
    result.fold<Object?>(onSuccess: (v) => v, onFailure: (e) => '!$e'),
];

void main() {
  /// Yields 1, fails with 'bad', then yields 3.
  Sequence<int> mixed() =>
      Sequence([Result.success(1), Result.failure('bad'), Result.success(3)]);

  group('Sequence', () {
    group('constructors', () {
      test('wraps existing results', () {
        expect(outcomes(mixed()), [1, '!bad', 3]);
      });

      test('fromIterable makes every element a success', () {
        expect(outcomes(Sequence.fromIterable([1, null])), [1, null]);
      });

      test('generate creates each element from its index', () {
        expect(outcomes(Sequence.generate(3, (i) => i * 10)), [0, 10, 20]);
        expect(Sequence.generate(0, (i) => i), isEmpty);
      });

      test('generate captures errors', () {
        final sequence = Sequence<int>.generate(
          3,
          (i) => i == 1 ? throw 'bad $i' : i,
        );
        expect(outcomes(sequence), [0, '!bad 1', 2]);
      });

      test('generate is lazy', () {
        final indexes = <int>[];
        final sequence = Sequence.generate(5, (i) {
          indexes.add(i);
          return i;
        });
        expect(indexes, isEmpty);
        expect(outcomes(sequence.take(2)), [0, 1]);
        expect(indexes, [0, 1]);
      });

      test('can be empty', () {
        expect(Sequence<int>([]), isEmpty);
      });
    });

    group('generateAsync', () {
      test('captures thrown errors and failed futures', () async {
        final Flow<Result<int>> flow = Sequence.generateAsync(4, (i) {
          if (i == 1) throw 'sync';
          if (i == 2) return Future.error('async');
          return i == 0 ? i : Future.value(i);
        });
        expect(outcomes(await flow.collect().toList()), [
          0,
          '!sync',
          '!async',
          3,
        ]);
      });

      test('is lazy, runs one at a time, and can be collected again', () async {
        final log = <String>[];
        final flow = Sequence.generateAsync(5, (i) async {
          log.add('start $i');
          await Future<void>.delayed(Duration.zero);
          log.add('end $i');
          return i;
        }).take(2);
        await Future<void>.delayed(Duration.zero);
        expect(log, isEmpty);
        expect(outcomes(await flow.collect().toList()), [0, 1]);
        expect(log.take(4), ['start 0', 'end 0', 'start 1', 'end 1']);
        expect(outcomes(await flow.collect().toList()), [0, 1]);
      });
    });

    group('fromIterableAsync', () {
      test('accepts values and futures, keeping their order', () async {
        final slow = Future.delayed(Duration(milliseconds: 5), () => 1);
        final flow = Sequence.fromIterableAsync<int>([
          slow,
          2,
          Future.error('bad'),
          Future.value(4),
        ]);
        expect(outcomes(await flow.collect().toList()), [1, 2, '!bad', 4]);
      });

      test('a future failing before its turn is not unhandled', () async {
        final unhandled = <Object>[];
        final done = Completer<List<Object?>>();
        runZonedGuarded(() async {
          final flow = Sequence.fromIterableAsync([
            Future.delayed(Duration(milliseconds: 20), () => 1),
            Future<int>.error('early'),
          ]);
          await Future<void>.delayed(Duration(milliseconds: 5));
          done.complete(outcomes(await flow.collect().toList()));
        }, (error, _) => unhandled.add(error));
        expect(await done.future, [1, '!early']);
        expect(unhandled, isEmpty);
      });

      test('does not iterate a lazy iterable until collected', () async {
        var created = 0;
        final flow = Sequence.fromIterableAsync(
          [1, 2, 3].map((x) async {
            created++;
            return x;
          }),
        );
        expect(created, 0);
        expect(outcomes(await flow.collect().toList()), [1, 2, 3]);
        expect(created, 3);
      });
    });

    group('iteration', () {
      test('a throwing callback does not stop the loop', () {
        final visited = <int>[];
        final sequence = [1, 2, 3].attempt((x) {
          visited.add(x);
          return x == 2 ? throw 'bad $x' : x * 10;
        });
        expect(outcomes(sequence), [10, '!bad 2', 30]);
        expect(visited, [1, 2, 3]);
      });

      test('is lazy, and runs the callbacks on each iteration', () {
        var calls = 0;
        int count(int x) {
          calls++;
          return x;
        }

        final sequence = [1, 2]
            .attempt(count)
            .map(count)
            .flatMap((x) => [Result.success(count(x))])
            .filter((x) => count(x) > 0)
            .onSuccess(count);
        expect(calls, 0);
        outcomes(sequence);
        expect(calls, 10);
        outcomes(sequence);
        expect(calls, 20);
      });

      test('works with an infinite source', () {
        Iterable<int> naturals() sync* {
          for (var i = 0; ; i++) {
            yield i;
          }
        }

        final sequence = naturals()
            .attempt((x) => x)
            .filter((x) => x.isOdd)
            .flatMap((x) => [Result.success(x)]);
        expect(outcomes(sequence.take(2)), [1, 3]);
      });

      test('errors thrown by the source propagate', () {
        Iterable<int> broken() sync* {
          yield 1;
          throw 'broken source';
        }

        final seen = <int?>[];
        expect(() {
          for (final result in broken().attempt((x) => x)) {
            seen.add(result.getOrNull());
          }
        }, throwsA('broken source'));
        expect(seen, [1]);
      });

      test('can be used as an Iterable of results', () {
        final Iterable<Result<int>> results = mixed();
        expect(results.map((r) => r.isSuccess), [true, false, true]);
        expect(mixed().combine().isFailure, isTrue);
        expect(mixed().partition().successes, [1, 3]);
      });
    });

    group('map', () {
      test('transforms successes and forwards failures', () {
        expect(outcomes(mixed().map((x) => 'v$x')), ['v1', '!bad', 'v3']);
      });

      test('captures errors', () {
        final sequence = mixed().map((x) => x == 1 ? throw 'oops' : x);
        expect(outcomes(sequence), ['!oops', '!bad', 3]);
      });
    });

    group('flatMap', () {
      test('expands successes in order and forwards failures', () {
        final sequence = mixed().flatMap(
          (x) => Sequence.fromIterable([x, x * 10]),
        );
        expect(outcomes(sequence), [1, 10, '!bad', 3, 30]);
      });

      test('drops elements that expand to nothing', () {
        expect(outcomes(mixed().flatMap((_) => <Result<int>>[])), ['!bad']);
      });

      test('keeps the failures of the inner results', () {
        final sequence = mixed().flatMap(
          (x) => [Result<int>.failure('inner $x'), Result.success(x)],
        );
        expect(outcomes(sequence), ['!inner 1', 1, '!bad', '!inner 3', 3]);
      });

      test('captures errors thrown by the callback', () {
        final sequence = mixed().flatMap(
          (x) => x == 1 ? throw 'oops' : [Result.success(x)],
        );
        expect(outcomes(sequence), ['!oops', '!bad', 3]);
      });

      test('captures errors thrown partway through the inner iterable', () {
        Iterable<Result<int>> broken(int x) sync* {
          yield Result.success(x);
          throw 'broken $x';
        }

        expect(outcomes(mixed().flatMap(broken)), [
          1,
          '!broken 1',
          '!bad',
          3,
          '!broken 3',
        ]);
      });

      test('keeps the stack trace of forwarded failures', () {
        final trace = StackTrace.fromString('original');
        final sequence = Sequence([
          Result<int>.failure('bad', trace),
        ]).flatMap((x) => [Result.success(x)]);
        try {
          sequence.single.getOrThrow();
          fail('should throw');
        } catch (error, stackTrace) {
          expect(error, 'bad');
          expect(stackTrace.toString(), contains('original'));
        }
      });

      test('obeys the monad laws', () {
        Sequence<int> f(int x) =>
            [x, x + 1].attempt((y) => y == 2 ? throw 'f$x' : y);
        Sequence<int> g(int x) =>
            [x * 10, x].attempt((y) => y == 3 ? throw 'g$x' : y);

        expect(
          outcomes(Sequence.fromIterable([1]).flatMap(f)),
          outcomes(f(1)),
          reason: 'left identity',
        );
        expect(
          outcomes(mixed().flatMap((x) => Sequence.fromIterable([x]))),
          outcomes(mixed()),
          reason: 'right identity',
        );
        expect(
          outcomes(mixed().flatMap(f).flatMap(g)),
          outcomes(mixed().flatMap((x) => f(x).flatMap(g))),
          reason: 'associativity',
        );
      });
    });

    group('filter', () {
      test('drops successes that do not match and keeps failures', () {
        expect(outcomes(mixed().filter((x) => x > 1)), ['!bad', 3]);
      });

      test('captures errors', () {
        final sequence = mixed().filter((x) => x == 1 ? throw 'oops' : true);
        expect(outcomes(sequence), ['!oops', '!bad', 3]);
      });
    });

    group('ignoreFailures', () {
      test('keeps only the successes, in order', () {
        expect(outcomes(mixed().ignoreFailures()), [1, 3]);
      });

      test('is empty when every element failed', () {
        expect(
          Sequence([Result<int>.failure('bad')]).ignoreFailures(),
          isEmpty,
        );
      });

      test('keeps failures added by later steps', () {
        final sequence = mixed().ignoreFailures().map(
          (x) => x == 3 ? throw 'late' : x,
        );
        expect(outcomes(sequence), [1, '!late']);
      });
    });

    group('recover', () {
      test('replaces failures with a value', () {
        expect(outcomes(mixed().recover((_) => 0)), [1, 0, 3]);
      });

      test('captures errors', () {
        final sequence = mixed().recover((e) => throw 'again $e');
        expect(outcomes(sequence), [1, '!again bad', 3]);
      });
    });

    group('recoverWith', () {
      test('replaces failures with a result', () {
        expect(outcomes(mixed().recoverWith((_) => Result.success(0))), [
          1,
          0,
          3,
        ]);
        expect(outcomes(mixed().recoverWith((_) => Result.failure('new'))), [
          1,
          '!new',
          3,
        ]);
      });

      test('captures errors', () {
        final sequence = mixed().recoverWith((_) => throw 'oops');
        expect(outcomes(sequence), [1, '!oops', 3]);
      });
    });

    group('mapFailure', () {
      test('transforms errors and leaves successes unchanged', () {
        expect(outcomes(mixed().mapFailure((e) => 'very $e')), [
          1,
          '!very bad',
          3,
        ]);
      });

      test('captures errors', () {
        final sequence = mixed().mapFailure((_) => throw 'oops');
        expect(outcomes(sequence), [1, '!oops', 3]);
      });
    });

    test('take and drop count failures', () {
      expect(outcomes(mixed().take(2).map((x) => x)), [1, '!bad']);
      expect(outcomes(mixed().drop(1).map((x) => x)), ['!bad', 3]);
    });

    group('side effects', () {
      test('onSuccess and onFailure see their own elements only', () {
        final log = <Object>[];
        final sequence = mixed()
            .onSuccess(log.add)
            .onFailure((e) => log.add('!$e'));
        expect(log, isEmpty);
        expect(outcomes(sequence), [1, '!bad', 3]);
        expect(log, [1, '!bad', 3]);
      });

      test('errors are captured instead of stopping the loop', () {
        expect(outcomes(mixed().onSuccess((_) => throw 'oops')), [
          '!oops',
          '!bad',
          '!oops',
        ]);
        expect(outcomes(mixed().onFailure((_) => throw 'oops')), [
          1,
          '!oops',
          3,
        ]);
      });
    });
  });
}
