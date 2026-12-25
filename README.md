# Zero Nads

A Dart 3.x functional programming library built on **extension types** — compile-time wrappers that add monadic abstractions without allocating a wrapper object.

Provides `Option`, `Either`, `Result`, `Sequence`, `Task`, `Flow`, `Effect`, and `Snapshot`, plus precondition helpers and stream/iterable/future extensions.

## Features

- **`Option<T>`** — represent presence or absence of a value without nullable `T?` leaking everywhere
- **`Either<L, R>`** — hold one of two distinct values (e.g. error on the left, result on the right)
- **`Result<T>`** — success or failure, with optional `StackTrace` preservation
- **`Sequence<T>`** — lazy iterable of `Result`s; one failed element doesn't stop the loop
- **`Task<T>`** — lazy asynchronous computation; nothing runs until you call `.run()`
- **`Flow<T>`** — lazy asynchronous stream; nothing is subscribed until you call `.collect()`
- **`Effect<T>`** — lazy synchronous computation
- **`Snapshot<T>`** — reactive mutable state backed by a broadcast `Stream`
- **Preconditions** — `check`, `require`, `checkNotNull`, etc. for guard clauses
- **Extensions** — `.flow()` on `Stream` and `Iterable`, `.attempt()` on `Iterable`, `.task()` and `.result()` on `Future`, `.option()` on `T?`, and helpers for iterables of nullable, `Option`, and `Result` values

All types are extension types, so the wrapper itself is never allocated. The value being wrapped still is: `Either` and `Result` hold a record, `Snapshot` holds a state object with a stream controller, `Sequence` holds an `Iterable`, and `Task`, `Flow`, and `Effect` hold a closure. `Option` holds the bare `T?`.

## Getting started

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  zero_nads: ^0.3.0
```

Then import:

```dart
import 'package:zero_nads/zero_nads.dart';
```

## Usage

### Option\<T\>

`Option<T>` wraps a nullable `T?`. Use `Some(value)` semantics when the value is present, `None` when it is absent.

```dart
// Construction
final name    = Option<String>('Alice');     // Some
final empty   = Option<String>(null);        // None
final nothing = Option<String>.nothing();   // None (explicit)
final email   = (user?.email).option();     // from any nullable value

// Run a computation that might return null
final parsed = Option.run(() => int.tryParse(input));

// Query
parsed.isSome; // true / false
parsed.isNone;

// Safe access
parsed.getOrDefault(0);
parsed.getOrElse(() => computeDefault());
parsed.getOrNull();    // T?
parsed.getOrThrow();   // throws StateError if None

// Transform
final doubled  = parsed.map((n) => n * 2);
final filtered = parsed.filter((n) => n > 0);
final chained  = parsed.flatMap((n) => Option(n > 0 ? n : null));
final fallback = parsed.orElse(Option(0));

// Fold both branches
final label = parsed.fold(
  () => 'nothing here',
  (n) => 'got $n',
);

// Side effects (returns same Option)
parsed.tap((n) => print('value is $n'));

// Zip two Options into a record — None if either is None
final pair = Option('hello').zip(Option(42)); // Some(('hello', 42))

// Convert
final list   = parsed.toList();                        // [value] or []
final result = parsed.asResult(() => 'not a number');  // Result<int>, failure if None
final either = parsed.either(() => 'not a number');    // Either<String, int>, left if None
```

---

### Either\<L, R\>

`Either<L, R>` holds exactly one of two values. By convention left is the error/secondary path and right is the success/primary path.

```dart
// Construction
final ok  = Either<String, int>.right(42);
final err = Either<String, int>.left('not a number');

// Query
ok.isRight; // true
err.isLeft;

// Access right (success) value
ok.right;                    // 42 — throws StateError if Left
ok.rightOrNull();            // int?
ok.rightOrDefault(0);
ok.rightOrElse(() => -1);

// Access left (error) value
err.left;                    // 'not a number' — throws StateError if Right
err.leftOrNull();            // String?
err.leftOrDefault('fallback');
err.leftOrElse(() => 'default');

// Transform
final mapped     = ok.map((n) => n * 2);               // Right(84)
final mappedLeft = err.mapLeft((s) => s.length);        // Left(13)
final mappedRight = ok.mapRight((n) => 'value: $n');

final chained = ok.flatMap(
  (n) => n > 0 ? Either.right('positive') : Either.left('non-positive'),
);
final chainedLeft = err.flatMapLeft((s) => Either.left(s.toUpperCase()));

// Fold both sides
final label = ok.fold(
  left:  (e) => 'error: $e',
  right: (n) => 'value: $n',
);

// Swap sides
final swapped = ok.swap(); // Left(42)

// Fallback access (right-biased)
ok.getOrDefault(0);
ok.getOrElse(() => -1);

// Side effects
ok
  .onRight((n) => print('success: $n'))
  .onLeft((e) => print('error: $e'));

// Convert
final result     = ok.rightResult(); // Result<int>
final leftResult = err.leftResult(); // Result<String>
final option     = ok.rightOption(); // Option<int>
final leftOption = err.leftOption(); // Option<String>
```

---

### Result\<T\>

`Result<T>` represents either a successful value or a failure (any `Object`, with an optional `StackTrace`). Unlike `Either`, `Result` is specifically designed for the success/failure pattern and integrates with Dart's error system.

```dart
// Construction
final ok   = Result.success(42);
final fail = Result<int>.failure('oops', StackTrace.current);

// Wrap a synchronous computation that might throw
final parsed = Result.run(() => int.parse(userInput));

// Wrap an asynchronous computation that might throw
final fetched = await Result.runAsync(() async => await api.getUser(id));

// Query
parsed.isSuccess;
parsed.isFailure;

// Access
parsed.getOrDefault(0);
parsed.getOrElse(() => -1);
parsed.getOrNull();       // T?
parsed.getOrThrow();      // re-throws original error with original StackTrace

// Transform
final doubled  = parsed.map((n) => n * 2);
final chained  = parsed.flatMap((n) => Result.run(() => expensiveOp(n)));

// Recovery
final recovered     = parsed.recover((error) => 0);
final recoveredWith = parsed.recoverWith((error) => Result.success(-1));
final mappedError   = parsed.mapFailure((e) => MyError('wrapped: $e'));

// Zip two Results into a record — the first failure wins
final pair = Result.success('hello').zip(Result.success(42)); // success(('hello', 42))

// Fold both branches
final label = parsed.fold(
  onSuccess: (n) => 'got $n',
  onFailure: (e) => 'failed: $e',
);

// Side effects
parsed
  .onSuccess((n) => print('done: $n'))
  .onFailure((e) => print('error: $e'));

// Convert
final either = parsed.either();   // Either<Object, T> (failure left, success right)
final option = parsed.asOption(); // Option<T>
final future = parsed.asFuture(); // Future<T>  (throws on failure)
final task   = parsed.asTask();   // Task<T>
```

---

### Sequence\<T\>

`Sequence<T>` is a lazy `Iterable<Result<T>>`. Each element succeeds or fails on its own: when a callback throws, that element becomes a failure and the loop carries on.

```dart
// Construction
final ages     = ['25', 'abc', '40'].attempt(int.parse); // success, failure, success
final existing = Sequence(listOfResults);                // from any Iterable<Result<T>>
final values   = Sequence.fromIterable([1, 2, 3]);       // every element is a success
final squares  = Sequence.generate(5, (i) => i * i);      // 0, 1, 4, 9, 16 (a throw is a failure)

// Transform the successes (still lazy; failures pass through)
final next     = ages.map((n) => n + 1);
final adults   = ages.filter((n) => n >= 18);
final expanded = ages.flatMap((n) => [n, n * 10].attempt(checkAge));
final users    = ages.flatMap((n) => [findByAge(n)]); // when findByAge returns a Result

// Handle the failures
final recovered     = ages.recover((error) => 0);
final recoveredWith = ages.recoverWith((error) => Result.success(-1));
final mappedError   = ages.mapFailure((e) => MyError('wrapped: $e'));
final successesOnly = ages.ignoreFailures(); // drops them; still a Sequence<int>

// Limit / skip (failures count as elements)
final first2 = ages.take(2);
final skip1  = ages.drop(1);

// Side effects (lazy)
final logged = ages
  .onSuccess((n) => print('parsed: $n'))
  .onFailure((e) => print('error: $e'));

// Iterate: each element is a Result<int>
for (final age in ages) {
  print(age.getOrDefault(0));
}

// Collapse
final all = ages.combine(); // Result<List<int>>, the first failure wins
final (:successes, :failures) = ages.partition();
```

#### Async versions

An `Iterable` can't wait for a `Future`, so an async callback passed to `attempt` gives you a `Sequence<Future<T>>` whose errors aren't captured. The async versions accept `FutureOr` and return a lazy `Flow<Result<T>>` instead. They process one element at a time, and a failed `Future` becomes a failure of that element.

```dart
final users   = [1, 2, 3].attemptAsync(fetchUser);           // Flow<Result<User>>
final pages   = Sequence.generateAsync(5, (i) => fetchPage(i));
final pending = Sequence.fromIterableAsync([futureA, futureB]); // already running

await for (final user in users.collect()) {
  print(user.isSuccess);
}

// Wait for everything, then carry on with a Sequence
final loaded = Sequence(await users.collect().toList());
```

#### Good to know

- **Callbacks run on every iteration**, as with any lazy `Iterable`. Call `.toList()` to run them once and keep the results.
- **Members inherited from `Iterable`** (`where`, `fold`, `expand`, ...) receive the whole `Result`. `map` does too once the `Sequence` is assigned to an `Iterable<Result<T>>`, because extension type members are chosen by the static type.
- **Only errors from callbacks are captured.** If the source iterable itself throws, such as a `sync*` generator, the error propagates and the loop ends.

---

### Task\<T\>

`Task<T>` is a lazy wrapper around `() -> Future<T>`. The computation does not start until `.run()` is called.

```dart
// Construction
final task      = Task<int>(() async => await fetchSomething());
final immediate = Task.of(100);  // resolves immediately with a constant

// Wrap an existing Future in a Task (the Future itself is already running)
final fromFuture = myFuture.task();

// Transform (still lazy — nothing runs yet)
final doubled = task.map((n) => n * 2);
final chained = task.flatMap((n) => Task(() async => n + 1));

// Recovery
final safe     = task.recover((error) => -1);
final fallback = task.recoverWith((error) => Task(() => loadFromCache()));

// Capture the outcome in a Result instead of throwing (still lazy)
final Task<Result<int>> attempted = task.attempt();

// Side effects (still lazy)
final logged = task
  .onSuccess((n) => print('result: $n'))
  .onFailure((e) => print('error: $e'));

// Zip two tasks — runs them concurrently with Future.wait
final pair = task.zip(Task.of('hello')); // Task<(int, String)>

// Execute
final result = await task.run();

// Fold async — handles both success and failure in one call
final label = await task.foldAsync(
  onSuccess: (n) => 'got $n',
  onFailure: (e) => 'failed: $e',
);
```

#### Task\<Iterable\<T\>\> extension

```dart
// Flatten a Task<Iterable<T>> into a Stream<T>
final Task<Iterable<String>> task = fetchNames();
await for (final name in task.flatten()) {
  print(name);
}
```

---

### Flow\<T\>

`Flow<T>` is a lazy wrapper around `() -> Stream<T>`. Nothing is subscribed until `.collect()` or `.forEach()` is called.

```dart
// Construction
final flow       = Flow<int>(() => Stream.fromIterable([1, 2, 3, 4, 5]));
final fromStream = Flow.of(existingStream);
final fromList   = Flow.fromIterable([1, 2, 3]);

// Convert a Stream or Iterable directly
final fromStreamExt   = myStream.flow();
final fromIterableExt = myList.flow();

// Transform (still lazy)
final evens     = flow.filter((n) => n.isEven);
final doubled   = flow.map((n) => n * 2);
final flattened = flow.flatMap((n) => Flow.fromIterable([n, n * 10]));

// Limit / skip
final first3 = flow.take(3);
final skip2  = flow.drop(2);

// Side effects (lazy)
final logged = flow.onEach((n) => print(n));

// Recovery from stream errors
final safe = flow.recover((error) {
  print('error: $error');
  return -1; // fallback element
});

// Silently drop errors
final silent = flow.catchErrors();

// Aggregate into a Task (lazy fold)
final sumTask = flow.fold(0, (acc, n) => acc + n);
final sum = await sumTask.run();

// Collect / iterate (subscribes now)
final stream = flow.collect();
await flow.forEach((n) => print(n)); // completes when the stream closes

// Convert to Snapshot (only for Flow<T> where T extends Object)
final snapshot = flow.snapshot(0); // initial value = 0
```

---

### Effect\<T\>

`Effect<T>` is a lazy wrapper around a synchronous `() -> T` computation. Nothing executes until `.run()` is called.

```dart
// Construction
final effect = Effect<String>(() => buildConfigString());

// Transform (still lazy)
final upper   = effect.map((s) => s.toUpperCase());
final chained = effect.flatMap((s) => Effect(() => processString(s)));

// Side effects (lazy, returns same value)
final logged = effect.onEach((s) => print('result: $s'));

// Execute
final value = effect.run(); // runs now, may throw

// Capture a thrown error in a Result
final result = effect.attempt().run(); // Result<String>
```

---

### Snapshot\<T\>

`Snapshot<T>` is reactive mutable state. It always holds a current `value` and broadcasts changes to all listeners via a broadcast stream. Consecutive duplicate values are suppressed.

```dart
// Construction
final counter = Snapshot<int>(0);

// Attach to an existing stream source
final fromStream = Snapshot<int>(0, myStream);

// Read / write
print(counter.value); // 0
counter.value = 1;    // emits 1 to subscribers; duplicate values are no-ops

// Listen for changes
counter.collect().listen((n) => print('changed: $n'));

// Convert to Flow / Stream for downstream use
final flow   = counter.flow();
final stream = counter.collect();

// Transform (produces a new Snapshot)
final doubled  = counter.map((n) => n * 2);
final positive = counter.filter((n) => n > 0);
final side     = counter.onEach((n) => print('changed: $n'));

// flatMap into a Flow (caller supplies the initial value)
final mapped = counter.flatMap((n) => Flow.fromIterable([n, n + 1]), 0);

// Limit / skip
final first5 = counter.take(5);
final skip2  = counter.drop(2);

// Aggregate (resolves when the snapshot closes)
final sum = counter.fold(0, (acc, n) => acc + n).run();

// Iterate
final done = counter.forEach((n) => print(n)); // completes when closed

// Close when finished: stops the source, closes derived snapshots, and
// completes pending fold and forEach calls. The last value stays readable.
await counter.close();
counter.isClosed; // true
print(await sum);
```

Derived snapshots update synchronously, so `doubled.value` is current as soon as `counter.value` changes. A snapshot with a source stream closes when that stream ends.

---

### Preconditions

Guard clause helpers that throw `StateError` (internal invariant violations) or `ArgumentError` (bad caller input).

```dart
import 'package:zero_nads/zero_nads.dart';

// StateError variants — for internal invariants
check(list.isNotEmpty, () => 'list must not be empty');
final str   = checkNotNull(maybeString, () => 'string is required');
final typed = checkTypeOf<String>(dynamicValue);
error('should never reach here'); // Never — always throws

// ArgumentError variants — for public API parameter validation
require(age >= 0, () => 'age must be non-negative');
final name = requireNotNull(maybeName, () => 'name must be provided');
final id   = requireTypeOf<int>(rawId);

// Placeholder for unimplemented branches
TODO('implement serialization'); // throws UnimplementedError
```

---

### Extensions

#### `Stream<T>` extensions

```dart
// Convert a Stream<T> to a lazy Flow<T>
final flow = myStream.flow();

// Filter and downcast — emits only elements of type R
final strings = mixedStream.whereType<String>();
```

#### `Iterable<T>` extensions

```dart
// Convert an Iterable<T> to a lazy Flow<T>
final flow = myList.flow();

// Apply a function that may throw to each element, capturing each outcome
final ages = rawAges.attempt(int.parse); // Sequence<int>

// The same for an async function
final users = ids.attemptAsync(fetchUser); // Flow<Result<User>>
```

#### `Iterable<T?>` extensions

```dart
// Wrap each element in an Option<T>
final options = nullableList.options(); // Iterable<Option<T>>
```

#### `Iterable<Option<T>>` extensions

```dart
// Keep only the values that are present
final values = options.somes(); // Iterable<T>
```

#### `Iterable<Result<T>>` extensions

```dart
// All or nothing: a success holding every value, or the first failure
final all = results.combine(); // Result<List<T>>

// Keep both sides
final (:successes, :failures) = results.partition(); // List<T>, List<Object>
```

#### `T?` extensions

```dart
// Wrap a nullable value in an Option<T>
final option = maybeName.option();

// Put parentheses around a ?. chain. Without them, the call is skipped when
// user is null, and the type is Option<String>?
final email = (user?.email).option();
```

#### `Future<T>` extensions

```dart
// Wrap a Future<T> in a Task<T>. The Future is already running, so only the
// steps chained onto the Task are deferred; use Task(() => ...) to defer the work.
final task = myFuture.task();

// Capture the outcome in a Result instead of throwing
final result = await myFuture.result(); // Result<T>
```

---

## Examples

Standalone examples for each type are in the [`example/`](example/) directory:

| File | Covers |
|---|---|
| [`option_example.dart`](example/option_example.dart) | `Option<T>` |
| [`result_example.dart`](example/result_example.dart) | `Result<T>` |
| [`sequence_example.dart`](example/sequence_example.dart) | `Sequence<T>` |
| [`either_example.dart`](example/either_example.dart) | `Either<L, R>` |
| [`task_example.dart`](example/task_example.dart) | `Task<T>` |
| [`effect_example.dart`](example/effect_example.dart) | `Effect<T>` |
| [`flow_example.dart`](example/flow_example.dart) | `Flow<T>` |
| [`snapshot_example.dart`](example/snapshot_example.dart) | `Snapshot<T>` |
| [`zero_example.dart`](example/zero_example.dart) | End-to-end composition |

---

## Additional information

- **Zero-cost wrappers** — all types are Dart 3 extension types; the wrapper itself has no heap allocation, though the record, closure, or state object it wraps does.
- **Nesting** — the types can hold each other, such as `Task<Result<T>>` or `Snapshot<Option<T>>`. The exception is `Option`, which is a bare `T?`, so it cannot be held by another `Option` or by an `Either`.
- **No shared interface** — extension types cannot implement ordinary interfaces, so `Option`, `Either`, `Result`, `Task`, `Flow`, and `Effect` are self-contained, and there is no common `Monad` supertype. `Sequence` is a subtype of the `Iterable` it wraps, so it works anywhere an `Iterable<Result<T>>` does.
- **Lazy by default for async** — `Task` and `Flow` do nothing until executed. This makes them composable without side effects.
- **Error transparency** — `Result.getOrThrow()` re-throws the original exception with the original `StackTrace`, preserving full context.

For bugs or feature requests, open an issue in the repository.
