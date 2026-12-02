import 'package:flutter_test/flutter_test.dart';
import 'package:note_link/services/rate_limiter.dart';

void main() {
  test('RateLimiter allows up to maxAttempts then blocks', () {
    final RateLimiter rl = RateLimiter(maxAttempts: 3, window: const Duration(minutes: 1));
    expect(rl.allow('k'), isTrue);
    expect(rl.allow('k'), isTrue);
    expect(rl.allow('k'), isTrue);
    expect(rl.allow('k'), isFalse);
    expect(rl.attempts('k'), 3);
  });

  test('RateLimiter reset clears', () {
    final RateLimiter rl = RateLimiter(maxAttempts: 1);
    expect(rl.allow('k'), isTrue);
    expect(rl.allow('k'), isFalse);
    rl.reset('k');
    expect(rl.allow('k'), isTrue);
  });

  test('RateLimiter separate keys', () {
    final RateLimiter rl = RateLimiter(maxAttempts: 1);
    expect(rl.allow('a'), isTrue);
    expect(rl.allow('b'), isTrue);
  });
}
