import 'dart:async';

import 'package:test/test.dart';
import 'package:zero_nads/zero_nads.dart';

void main() {
  group('FutureExtensions', () {
    group('task', () {
      test('resolves with the value of the future', () async {
        expect(await Future.value(42).task().run(), 42);
      });

      test('forwards the error of the future', () async {
        final completer = Completer<int>();
        final task = completer.future.task();
        final expectation = expectLater(task.run(), throwsStateError);
        completer.completeError(StateError('boom'));
        await expectation;
      });

      test('defers steps chained onto the task until run', () async {
        var mapped = false;
        final task = Future.value(1).task().map((x) {
          mapped = true;
          return x + 1;
        });
        await Future<void>.delayed(Duration.zero);
        expect(mapped, isFalse);
        expect(await task.run(), 2);
        expect(mapped, isTrue);
      });

      test('can be run more than once', () async {
        final task = Future.value(42).task();
        expect(await task.run(), 42);
        expect(await task.run(), 42);
      });
    });
  });
}
