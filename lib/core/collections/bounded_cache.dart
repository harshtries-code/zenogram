import 'dart:collection';

/// A least-recently-used cache with a fixed [maxEntries] bound.
///
/// Reads and writes refresh an entry's recency. When an insertion would
/// exceed the bound, the stalest entries are evicted first and reported
/// through [onEvict] so callers can release resources (stream
/// controllers, file handles). [clear] drops everything silently: it is
/// the caller's shutdown path, which already owns teardown.
class BoundedCache<K, V extends Object> {
  BoundedCache(this.maxEntries, {this.onEvict})
    : assert(maxEntries > 0, 'BoundedCache needs maxEntries >= 1');

  final int maxEntries;
  final void Function(V value)? onEvict;
  final LinkedHashMap<K, V> _entries = LinkedHashMap<K, V>();

  int get length => _entries.length;

  bool get isEmpty => _entries.isEmpty;

  Iterable<V> get values => _entries.values;

  Iterable<MapEntry<K, V>> get entries => _entries.entries;

  bool containsKey(K key) => _entries.containsKey(key);

  V? operator [](K key) {
    final value = _entries.remove(key);
    if (value == null) {
      return null;
    }
    _entries[key] = value;
    return value;
  }

  void operator []=(K key, V value) {
    _entries.remove(key);
    _entries[key] = value;
    _evictOverflow();
  }

  V putIfAbsent(K key, V Function() create) {
    final existing = this[key];
    if (existing != null) {
      return existing;
    }
    final created = create();
    _entries[key] = created;
    _evictOverflow();
    return created;
  }

  V? remove(K key) => _entries.remove(key);

  void addAll(Map<K, V> other) {
    for (final entry in other.entries) {
      this[entry.key] = entry.value;
    }
  }

  void clear() {
    _entries.clear();
  }

  void _evictOverflow() {
    while (_entries.length > maxEntries) {
      final oldest = _entries.keys.first;
      final evicted = _entries.remove(oldest);
      if (evicted != null) {
        onEvict?.call(evicted);
      }
    }
  }
}
