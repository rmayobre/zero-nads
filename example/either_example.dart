import 'package:zero_nads/zero_nads.dart';

// Validation returns Either<String, ValidUsername> where left = error, right = valid
Either<String, String> validateUsername(String name) {
  if (name.isEmpty) return Either.left('Username cannot be empty');
  if (name.length < 3) return Either.left('Username too short (min 3 chars)');
  if (name.contains(' ')) return Either.left('Username cannot contain spaces');
  return Either.right(name);
}

Either<String, int> parseInt(String raw) {
  final n = int.tryParse(raw);
  return n != null ? Either.right(n) : Either.left('Not a number: $raw');
}

void main() {
  // --- Construction ---
  final left = Either<String, int>.left('error');
  final right = Either<String, int>.right(42);

  print(left.isLeft); // true
  print(right.isRight); // true

  // --- Retrieval ---
  print(left.left); // error
  print(right.right); // 42
  print(right.rightOrNull()); // 42
  print(left.rightOrNull()); // null
  print(left.leftOrDefault('fallback')); // error
  print(right.leftOrDefault('fallback')); // fallback

  // --- Validation pattern ---
  final valid = validateUsername('alice');
  final tooShort = validateUsername('al');
  final empty = validateUsername('');

  print(valid.rightOrNull()); // alice
  print(tooShort.leftOrNull()); // Username too short (min 3 chars)
  print(empty.leftOrNull()); // Username cannot be empty

  // --- Fold ---
  final message = validateUsername('bob').fold(
    left: (err) => 'Validation failed: $err',
    right: (name) => 'Welcome, $name!',
  );
  print(message); // Welcome, bob!

  // --- Map (transforms the right side) ---
  final doubled = parseInt('42').map((n) => n * 2);
  print(doubled.rightOrNull()); // 84

  final failed = parseInt('bad').map((n) => n * 2);
  print(failed.leftOrNull()); // Not a number: bad

  // --- MapLeft / MapRight ---
  final uppercased = validateUsername(
    'alice',
  ).mapRight((name) => name.toUpperCase());
  print(uppercased.rightOrNull()); // ALICE

  final labelled = validateUsername('al').mapLeft((err) => 'Error: $err');
  print(labelled.leftOrNull()); // Error: Username too short (min 3 chars)

  // --- FlatMap (chain validations) ---
  Either<String, String> validateEmail(String email) {
    if (!email.contains('@')) return Either.left('Invalid email: $email');
    return Either.right(email);
  }

  final registration = validateUsername('alice').flatMap(
    (name) => validateEmail('alice@example.com').map((email) => '$name:$email'),
  );
  print(registration.rightOrNull()); // alice:alice@example.com

  // --- Swap ---
  final swapped = Either<String, int>.right(10).swap();
  print(swapped.isLeft); // true
  print(swapped.left); // 10

  // --- Convert to Option / Result ---
  final opt = validateUsername('eve').rightOption();
  print(opt.isSome); // true

  final res = parseInt('123').rightResult();
  print(res.isSuccess); // true

  // --- Side effects ---
  validateUsername('carol')
      .onRight((name) => print('Accepted: $name')) // Accepted: carol
      .onLeft((err) => print('Rejected: $err'));
}
