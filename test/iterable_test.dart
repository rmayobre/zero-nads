import 'package:test/test.dart';
import 'package:zero_nads/zero_nads.dart';

void main() {
  group('IterableExtensions', () {
    group('flow', () {
      test('emits the elements in order', () async {
        expect(await [1, 2, 3].flow().collect().toList(), [1, 2, 3]);
      });

      test('emits nothing for an empty iterable', () async {
        expect(await <int>[].flow().collect().toList(), isEmpty);
      });

      test('is lazy — does not iterate until collected', () async {
        var iterated = false;
        final flow = [1, 2].map((x) {
          iterated = true;
          return x;
        }).flow();
        expect(iterated, isFalse);
        await flow.collect().drain<void>();
        expect(iterated, isTrue);
      });
    });

    group('attempt', () {
      test('captures each outcome in order', () {
        final results = ['1', 'x', '3'].attempt(int.parse).toList();
        expect(results.map((r) => r.getOrNull()), [1, null, 3]);
        expect(results[1].getOrThrow, throwsFormatException);
      });

      test('is lazy — does not call the function until iterated', () {
        var called = false;
        final sequence = [1].attempt((x) => called = true);
        expect(called, isFalse);
        expect(sequence.single.isSuccess, isTrue);
        expect(called, isTrue);
      });
    });

    group('attemptAsync', () {
      Future<int> parse(String raw) async => int.parse(raw);

      test('captures failed futures and carries on', () async {
        final Flow<Result<int>> flow = ['1', 'x', '3'].attemptAsync(parse);
        final results = await flow.collect().toList();
        expect(results.map((r) => r.getOrNull()), [1, null, 3]);
        expect(results[1].getOrThrow, throwsFormatException);
      });

      test('accepts a synchronous function', () async {
        final flow = ['1', 'x'].attemptAsync(int.parse);
        final results = await flow.collect().toList();
        expect(results.map((r) => r.isSuccess), [true, false]);
      });

      test('errors thrown by the source end the stream', () {
        Iterable<int> broken() sync* {
          yield 1;
          throw 'broken source';
        }

        expect(
          broken().attemptAsync((x) => x).collect().map((r) => r.getOrNull()),
          emitsInOrder([1, emitsError('broken source'), emitsDone]),
        );
      });
    });
  });

  group('IterableOptionTransformer', () {
    group('options', () {
      test('wraps values in Some and nulls in None', () {
        final options = [1, null, 3].options().toList();
        expect(options.map((o) => o.isSome), [true, false, true]);
        expect(options.map((o) => o.getOrNull()), [1, null, 3]);
      });

      test('returns nothing for an empty iterable', () {
        expect(<int?>[].options(), isEmpty);
      });

      test('is lazy — does not iterate until consumed', () {
        var iterated = false;
        final options = [1, null].map((x) {
          iterated = true;
          return x;
        }).options();
        expect(iterated, isFalse);
        options.toList();
        expect(iterated, isTrue);
      });
    });
  });

  group('IterableOptionExtensions', () {
    group('somes', () {
      test('keeps the values in order and drops empty options', () {
        expect([1, null, 3].options().somes(), [1, 3]);
        expect(<Option<int>>[].somes(), isEmpty);
      });

      test('is lazy — does not iterate until consumed', () {
        var iterated = false;
        final values = [1, 2].map((x) {
          iterated = true;
          return Option(x);
        }).somes();
        expect(iterated, isFalse);
        expect(values.toList(), [1, 2]);
        expect(iterated, isTrue);
      });
    });
  });

  group('IterableResultExtensions', () {
    group('combine', () {
      test('collects the values in order when all succeed', () {
        final results = [Result.success(1), Result.success(2)];
        expect(results.combine().getOrThrow(), [1, 2]);
      });

      test('is an empty success for an empty iterable', () {
        expect(<Result<int>>[].combine().getOrThrow(), isEmpty);
      });

      test('returns the first failure and stops there', () {
        final visited = <int>[];
        final result = [1, 2, 3].map((x) {
          visited.add(x);
          return x == 1 ? Result.success(x) : Result<int>.failure('bad $x');
        }).combine();
        expect(result.getOrThrow, throwsA('bad 2'));
        expect(visited, [1, 2]);
      });

      test('keeps null success values', () {
        final results = [Result<int?>.success(null), Result<int?>.success(1)];
        expect(results.combine().getOrThrow(), [null, 1]);
      });
    });

    group('partition', () {
      test('splits successes and failures, each in order', () {
        final (:successes, :failures) = [
          Result.success(1),
          Result<int>.failure('a'),
          Result.success(2),
          Result<int>.failure('b'),
        ].partition();
        expect(successes, [1, 2]);
        expect(failures, ['a', 'b']);
      });

      test('returns two empty lists for an empty iterable', () {
        final (:successes, :failures) = <Result<int>>[].partition();
        expect(successes, isEmpty);
        expect(failures, isEmpty);
      });
    });
  });
}
