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
}
