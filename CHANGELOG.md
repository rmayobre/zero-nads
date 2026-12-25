## 0.3.0

### Added

- `Sequence<T>`, a lazy `Iterable<Result<T>>` in which each element succeeds or fails on its own. An error thrown by a callback becomes a failure of that element, so it does not stop the iteration.
- `attempt()` on `Iterable<T>`, which applies a function that may throw to each element and returns a `Sequence`.
- `Sequence.generateAsync`, `Sequence.fromIterableAsync`, and `attemptAsync()` on `Iterable<T>`, which accept `FutureOr` values and return a `Flow<Result<T>>`. A failed `Future` becomes a failure of that element.

## 0.2.0

### Breaking changes

- `Result.either()` now returns `Either<Object, T>`, with the failure on the left and the success on the right, matching the `Either` convention. To migrate, swap `left` and `right` on its result, or call `.swap()` to get the old layout.
- `Snapshot`s derived with `map`, `filter`, `onEach`, `take`, and `drop` now update synchronously with their parent, so their `value` is never out of date. Their callbacks run during the assignment instead of in a later microtask. Streams still deliver events asynchronously.
- Setting `Snapshot.value` after the snapshot has closed still throws `StateError`, but no longer changes the value first.
- `Task.foldAsync` no longer passes errors thrown by `onSuccess` to `onFailure`. They fail the returned `Future` instead.
- `requireNotNull` throws `ArgumentError(message)` instead of `ArgumentError.notNull(message)`, which treated the message as a parameter name.
- `Flow.recover` passes its callback only the error, like `Task.recover` and `Result.recover`, instead of an `(error, stackTrace)` record. To migrate, take the error directly. The stack trace is no longer available in the callback.
- `options()` on `Iterable<T?>` no longer takes a type parameter, which had no effect. Calls that pass one, such as `.options<int>()`, need to drop it.
- `NonNullFlowExtensions` is renamed to `FlowSnapshotExtensions`. This only matters if you name the extension explicitly.

### Added

- `Snapshot.close()` and `Snapshot.isClosed`. Closing completes pending `fold` and `forEach` calls, cancels the source subscription, and closes derived snapshots.
- `option()` on any nullable value, and `Option.asResult` and `Option.either`, which convert an `Option` using a fallback for `None`.
- `Future.result()`, `Task.attempt()`, and `Effect.attempt()`, which capture a thrown error in a `Result`.
- `Task.recoverWith`, which runs another `Task` when the first one fails.
- `Result.zip`, which combines two successes into a record.
- `combine()` and `partition()` on `Iterable<Result<T>>`, and `somes()` on `Iterable<Option<T>>`.
- The wrapper types can now be nested in each other, such as `Task<Result<T>>`, `Result<Option<T>>`, and `Snapshot<Option<T>>`. `Option` still cannot be held by another `Option` or by an `Either`.
- `Result`, `Task`, `Flow`, `Effect`, and `Snapshot` accept nullable and `void` types. `Result.either()` and `Result.asOption()` still need a non-nullable success type.

### Fixed

- `Flow.forEach` and `Snapshot.forEach` return `Future<void>`, so they can be awaited and their errors caught.
- `Task.onFailure` keeps the original stack trace, and its callback also runs when the computation throws synchronously.
- `Result.mapFailure` keeps the original stack trace.

## 0.1.1

- Code style and formatting fixes across `lib/` and `example/`.

## 0.1.0

- Renamed the package from `zero` to `zero_nads`; the public entry point is now `package:zero_nads/zero_nads.dart`.
- Added runnable examples for each type in `example/`.
- Expanded `README.md` with documentation for every type.

## 0.0.1

### Core monadic types

- `Option<T>` — zero-cost extension type wrapping `T?`; `Option(value)`, `Option.nothing()`, and `Option.run()` constructors; `map`, `flatMap`, `filter`, `orElse`, `zip`, `getOrElse`, `getOrThrow`, `fold`, `toList`, and more.
- `Either<L, R>` — discriminated union of a left and right value; `Either.left` / `Either.right` constructors; `map`, `mapLeft`, `flatMap`, `flatMapLeft`, `fold`, `swap`, `leftOption`, `rightOption`, `leftResult`, `rightResult`, and more.
- `Result<T>` — success-or-failure with an optional `StackTrace`; `Result.success`, `Result.failure`, `Result.run`, and `Result.runAsync`; `map`, `flatMap`, `recover`, `recoverWith`, `mapFailure`, `fold`, `getOrThrow`, `asOption`, `asFuture`, `asTask`, `either`, and more.
- `Task<T>` — lazy, deferred `Future`-based computation; `run`, `map`, `flatMap`, `zip`, `recover`, `foldAsync`, `onSuccess`, `onFailure`, and `flatten` on `Task<Iterable<T>>`.
- `Flow<T>` — lazy, deferred `Stream`-based computation; `collect`, `map`, `flatMap`, `filter`, `take`, `drop`, `recover`, `catchErrors`, `fold`, `snapshot`, and more.
- `Effect<T>` — lazy synchronous computation; `run`, `map`, `flatMap`, `onEach`.

### Additional types

- `Snapshot<T>` — eager hot-stream wrapper with consecutive-distinct deduplication; exposes a writable `value` setter that pushes to the stream; optional source stream that feeds later values.

### Extension methods

- `FutureExtensions` — `task()` on `Future<T>`.
- `StreamExtensions` — `flow()` and `whereType<R>()` on `Stream<T>`.
- `IterableExtensions` — `flow()` on `Iterable<T>`.
- `IterableOptionTransformer` — `options()` on `Iterable<T?>`.

### Precondition helpers

- `check`, `checkNotNull`, `checkTypeOf`, `error` — throw `StateError` (internal invariant).
- `require`, `requireNotNull`, `requireTypeOf` — throw `ArgumentError` (bad caller input).
- `TODO` — throws `UnimplementedError`.

### Annotations

- `@inline` / `@noinline` — `vm:prefer-inline` / `vm:never-inline` pragmas for standalone hot-path and error-path functions.
