import 'package:zero_nads/zero_nads.dart';

int parseAge(String raw) {
  final n = int.parse(raw);
  require(n >= 0 && n <= 150, () => 'Age out of range: $n');
  return n;
}

Result<String> lookupUser(int id) {
  const db = {1: 'Alice', 2: 'Bob'};
  return db.containsKey(id)
      ? Result.success(db[id]!)
      : Result.failure('User $id not found');
}

Future<String> fetchUser(int id) async {
  await Future.delayed(Duration(milliseconds: 10)); // simulated network
  return lookupUser(id).getOrThrow();
}

void main() async {
  // --- One bad element does not stop the loop ---
  final ages = ['25', 'abc', '40'].attempt(parseAge);
  for (final age in ages) {
    print(age.isSuccess ? 'Age: ${age.getOrThrow()}' : 'Invalid age');
  }
  // Age: 25
  // Invalid age
  // Age: 40

  // --- Construction ---
  final users = Sequence([1, 99, 2].map(lookupUser));
  final numbers = Sequence.fromIterable([1, 2, 3]);
  print(users.length); // 3
  print(numbers.combine().getOrNull()); // [1, 2, 3]

  final generated = Sequence.generate(4, (i) => 12 ~/ i); // 12 ~/ 0 throws
  print(generated.length); // 4

  // --- Map (successes only) ---
  final greetings = users.map((name) => 'Hello, $name!');
  print(greetings.partition().successes); // [Hello, Alice!, Hello, Bob!]

  // --- FlatMap (expand each success) ---
  final repeated = numbers.flatMap(
    (n) => Sequence.fromIterable(List.filled(n, n)),
  );
  print(repeated.combine().getOrNull()); // [1, 2, 2, 3, 3, 3]

  // Wrap a single Result in a list to chain a step that returns one.
  final looked = numbers.flatMap((id) => [lookupUser(id)]);
  print(looked.partition().failures); // [User 3 not found]

  // --- Filter (keeps failures) ---
  final adults = ages.filter((age) => age >= 30);
  print(adults.length); // 2 (the failure and 40)

  // --- IgnoreFailures (keeps successes) ---
  print(generated.ignoreFailures().combine().getOrNull()); // [12, 6, 4]

  // --- Recover ---
  print(users.recover((_) => 'Guest').combine().getOrNull());
  // [Alice, Guest, Bob]

  final recoveredWith = users.recoverWith((_) => lookupUser(1));
  print(recoveredWith.combine().getOrNull()); // [Alice, Alice, Bob]

  // --- MapFailure ---
  final remapped = users.mapFailure((e) => 'Lookup failed: $e');
  print(remapped.partition().failures); // [Lookup failed: User 99 not found]

  // --- Limit / skip ---
  print(users.take(1).combine().getOrNull()); // [Alice]
  print(users.drop(2).combine().getOrNull()); // [Bob]

  // --- Side effects (lazy: they run on each iteration) ---
  final logged = users
      .onSuccess((name) => print('Success: $name'))
      .onFailure((e) => print('Failed: $e'));
  final results = logged.toList(); // runs the callbacks once
  // Success: Alice
  // Failed: User 99 not found
  // Success: Bob

  // --- Combine (all or nothing) ---
  print(results.combine().isFailure); // true

  // --- Async versions (return a Flow of Results) ---
  await for (final user in [1, 99, 2].attemptAsync(fetchUser).collect()) {
    print(user.getOrDefault('Unknown'));
  }
  // Alice
  // Unknown
  // Bob

  final fetched = Sequence.generateAsync(3, fetchUser); // 0 is not a user
  final loaded = Sequence(await fetched.collect().toList());
  print(loaded.ignoreFailures().combine().getOrNull()); // [Alice, Bob]

  final running = Sequence.fromIterableAsync([fetchUser(1), fetchUser(99)]);
  print((await running.collect().toList()).partition().failures);
  // [User 99 not found]
}
