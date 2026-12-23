import 'package:test/test.dart';
import 'package:zero_nads/zero_nads.dart';

void main() {
  group('Task', () {
    group('constructors', () {
      test('Task wraps a deferred async computation', () async {
        bool executed = false;
        final task = Task(() async {
          executed = true;
          return 42;
        });
        expect(executed, isFalse);
        expect(await task.run(), 42);
        expect(executed, isTrue);
      });

      test('Task.of completes immediately with value', () async {
        expect(await Task.of(42).run(), 42);
      });
    });

    group('run', () {
      test('executes the computation', () async {
        expect(await Task(() async => 7).run(), 7);
      });

      test('converts synchronous throw into a failed Future', () async {
        final task = Task<int>(() => throw Exception('boom'));
        await expectLater(task.run(), throwsException);
      });
    });

    group('map', () {
      test('transforms the resolved value', () async {
        expect(await Task.of(2).map((x) => x * 3).run(), 6);
      });
    });

    group('flatMap', () {
      test('chains tasks sequentially', () async {
        final task = Task.of(2).flatMap((x) => Task.of(x * 3));
        expect(await task.run(), 6);
      });
    });

    group('foldAsync', () {
      test('calls onSuccess when resolved', () async {
        final r = await Task.of(
          5,
        ).foldAsync(onSuccess: (v) => 'ok:$v', onFailure: (_) => 'err');
        expect(r, 'ok:5');
      });

      test('calls onFailure when task fails', () async {
        final task = Task<int>(() async => throw Exception('boom'));
        final r = await task.foldAsync(
          onSuccess: (_) => 'ok',
          onFailure: (_) => 'err',
        );
        expect(r, 'err');
      });
    });

    group('recover', () {
      test('recovers from error with a value', () async {
        final task = Task<int>(
          () async => throw Exception('boom'),
        ).recover((_) => 99);
        expect(await task.run(), 99);
      });

      test('leaves successful result unchanged', () async {
        expect(await Task.of(5).recover((_) => 0).run(), 5);
      });
    });

    group('onSuccess', () {
      test('calls side effect with resolved value', () async {
        int? captured;
        await Task.of(5).onSuccess((v) => captured = v).run();
        expect(captured, 5);
      });

      test('forwards the value after the side effect', () async {
        expect(await Task.of(5).onSuccess((_) {}).run(), 5);
      });
    });

    group('onFailure', () {
      test('calls side effect with error', () async {
        Object? captured;
        final task = Task<int>(
          () async => throw Exception('boom'),
        ).onFailure((e) => captured = e);
        await expectLater(task.run(), throwsException);
        expect(captured, isNotNull);
      });

      test('rethrows the error after the side effect', () async {
        final task = Task<int>(
          () async => throw Exception('boom'),
        ).onFailure((_) {});
        await expectLater(task.run(), throwsException);
      });
    });

    group('zip', () {
      test('combines two successful tasks into a tuple', () async {
        final task = Task.of(1).zip(Task.of('a'));
        expect(await task.run(), (1, 'a'));
      });
    });

    group('IterableTaskExtensions.flatten', () {
      test('emits each element of the iterable as a stream', () async {
        final task = Task<Iterable<int>>.of([1, 2, 3]);
        expect(await task.flatten().toList(), [1, 2, 3]);
      });

      test('emits nothing for an empty iterable', () async {
        final task = Task<Iterable<int>>.of([]);
        expect(await task.flatten().toList(), isEmpty);
      });
    });

    group('foldAsync errors', () {
      test('does not pass an error thrown by onSuccess to onFailure', () async {
        var failures = 0;
        await expectLater(
          Task.of(1).foldAsync<int>(
            onSuccess: (_) => throw StateError('bug'),
            onFailure: (_) => ++failures,
          ),
          throwsStateError,
        );
        expect(failures, 0);
      });

      test('passes a synchronous throw to onFailure', () async {
        final r = await Task<int>(
          () => throw Exception('boom'),
        ).foldAsync(onSuccess: (_) => 'ok', onFailure: (_) => 'err');
        expect(r, 'err');
      });
    });

    group('onFailure errors', () {
      test('is called when the computation throws synchronously', () async {
        Object? captured;
        final task = Task<int>(
          () => throw Exception('boom'),
        ).onFailure((e) => captured = e);
        await expectLater(task.run(), throwsException);
        expect(captured, isException);
      });

      test('keeps the original stack trace', () async {
        final trace = StackTrace.fromString('original');
        final task = Task<int>(
          () => Future.error('err', trace),
        ).onFailure((_) {});
        try {
          await task.run();
          fail('should throw');
        } on String catch (_, stackTrace) {
          expect(stackTrace.toString(), contains('original'));
        }
      });
    });

    group('nesting', () {
      test('maps to other wrapper types', () async {
        final result = await Task.of(1).map((x) => Result.success(x)).run();
        expect(result.getOrThrow(), 1);
        final option = await Task.of(1).map((x) => Option(x)).run();
        expect(option.getOrNull(), 1);
      });

      test('maps to nullable and void results', () async {
        expect(await Task.of('x').map(int.tryParse).run(), isNull);
        var called = false;
        await Task.of(1).map<void>((_) => called = true).run();
        expect(called, isTrue);
      });

      test('zips with a nullable task', () async {
        expect(await Task.of(1).zip(Task<int?>.of(null)).run(), (1, null));
      });
    });

    group('recoverWith', () {
      test('does not call the fallback when the task succeeds', () async {
        final task = Task.of(
          1,
        ).recoverWith((_) => fail('should not be called'));
        expect(await task.run(), 1);
      });

      test('runs the fallback task with the error', () async {
        Object? captured;
        final task = Task<int>(() => throw 'bad').recoverWith((error) {
          captured = error;
          return Task.of(2);
        });
        expect(captured, isNull);
        expect(await task.run(), 2);
        expect(captured, 'bad');
      });

      test('fails with the error of the fallback', () async {
        final task = Task<int>(
          () async => throw 'first',
        ).recoverWith((_) => Task(() async => throw 'second'));
        await expectLater(task.run(), throwsA('second'));
      });
    });

    group('attempt', () {
      test('is lazy and captures a value', () async {
        var ran = false;
        final task = Task(() async {
          ran = true;
          return 1;
        }).attempt();
        expect(ran, isFalse);
        expect((await task.run()).getOrThrow(), 1);
        expect(ran, isTrue);
      });

      test('captures asynchronous and synchronous errors', () async {
        final later = await Task<int>(() async => throw 'bad').attempt().run();
        final now = await Task<int>(() => throw 'bad').attempt().run();
        expect(later.getOrThrow, throwsA('bad'));
        expect(now.getOrThrow, throwsA('bad'));
      });
    });
  });
}
