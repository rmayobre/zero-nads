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
