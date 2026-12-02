import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/collections/bounded_cache.dart';

void main() {
  group('BoundedCache', () {
    test('evicts the stalest entry past the bound', () {
      final evicted = <String>[];
      final cache = BoundedCache<int, String>(2, onEvict: evicted.add);

      cache[1] = 'a';
      cache[2] = 'b';
      cache[3] = 'c';

      expect(cache.length, 2);
      expect(cache.containsKey(1), isFalse);
      expect(cache[2], 'b');
      expect(cache[3], 'c');
      expect(evicted, ['a']);
    });

    test('reads refresh recency', () {
      final cache = BoundedCache<int, String>(2);

      cache[1] = 'a';
      cache[2] = 'b';
      expect(cache[1], 'a');
      cache[3] = 'c';

      expect(cache.containsKey(1), isTrue);
      expect(cache.containsKey(2), isFalse);
    });

    test('putIfAbsent returns the existing entry untouched', () {
      final cache = BoundedCache<int, String>(2);

      cache[1] = 'a';
      final value = cache.putIfAbsent(1, () => 'zzz');

      expect(value, 'a');
      expect(cache.length, 1);
    });

    test('overwrite refreshes recency and reports one eviction', () {
      final evicted = <String>[];
      final cache = BoundedCache<int, String>(2, onEvict: evicted.add);

      cache[1] = 'a';
      cache[2] = 'b';
      cache[1] = 'a2';
      cache[3] = 'c';

      expect(cache[1], 'a2');
      expect(cache.containsKey(2), isFalse);
      expect(evicted, ['b']);
    });

    test('remove and clear drop entries silently', () {
      var evictions = 0;
      final cache = BoundedCache<int, String>(
        4,
        onEvict: (_) => evictions += 1,
      );

      cache[1] = 'a';
      cache[2] = 'b';
      expect(cache.remove(1), 'a');
      cache.clear();

      expect(cache.isEmpty, isTrue);
      expect(evictions, 0);
    });

    test('missing keys read as null', () {
      final cache = BoundedCache<int, String>(2);
      expect(cache[99], isNull);
    });

    test('addAll inserts every entry within the bound', () {
      final evicted = <String>[];
      final cache = BoundedCache<int, String>(2, onEvict: evicted.add);

      cache.addAll({1: 'a', 2: 'b', 3: 'c'});

      expect(cache.length, 2);
      expect(cache.containsKey(1), isFalse);
      expect(evicted, ['a']);
    });
  });
}
