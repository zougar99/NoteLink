/// Simple fixed-window rate limiter for sensitive endpoints.
class RateLimiter {
  RateLimiter({this.maxAttempts = 100, this.window = const Duration(minutes: 1)});

  final int maxAttempts;
  final Duration window;

  final Map<String, List<int>> _hits = <String, List<int>>{};

  /// Returns true if [key] is within its rate limit; records this attempt.
  bool allow(String key) {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final int cutoff = now - window.inMilliseconds;
    final List<int> list = _hits.putIfAbsent(key, () => <int>[]);
    list.removeWhere((t) => t < cutoff);
    if (list.length >= maxAttempts) {
      return false;
    }
    list.add(now);
    return true;
  }

  /// Clears recorded attempts for [key].
  void reset(String key) => _hits.remove(key);

  /// Clears all recorded attempts.
  void clear() => _hits.clear();

  /// Current attempts in window for [key].
  int attempts(String key) {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final int cutoff = now - window.inMilliseconds;
    return _hits[key]?.where((t) => t >= cutoff).length ?? 0;
  }
}
