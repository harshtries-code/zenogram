import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/async/concurrency.dart';

void main() {
  group('runWithParallelLimit', () {
    test('runs everything serially with limit 1 in order', () async {
      final order = <int>[];
      await runWithParallelLimit(
        1,
        List.generate(
          4,
          (index) => () async {
            await Future<void>.delayed(const Duration(milliseconds: 5));
            order.add(index);
          },
        ),
      );

      expect(order, [0, 1, 2, 3]);
    });

    test('never exceeds the parallel limit', () async {
      var inFlight = 0;
      var peak = 0;
      await runWithParallelLimit(
        2,
        List.generate(
          6,
          (_) => () async {
            inFlight += 1;
            if (inFlight > peak) {
              peak = inFlight;
            }
            await Future<void>.delayed(const Duration(milliseconds: 10));
            inFlight -= 1;
          },
        ),
      );

      expect(peak, 2);
      expect(inFlight, 0);
    });

    test('rethrows the first wave error and skips later waves', () async {
      var started = 0;
      await expectLater(
        runWithParallelLimit(
          2,
          List.generate(
            5,
            (index) => () async {
              started += 1;
              if (index == 1) {
                throw StateError('boom');
              }
            },
          ),
        ),
        throwsA(isA<StateError>()),
      );

      expect(started, 2);
    });

    test('clamps invalid limits to serial execution', () async {
      var inFlight = 0;
      var peak = 0;
      await runWithParallelLimit(
        0,
        List.generate(
          3,
          (_) => () async {
            inFlight += 1;
            if (inFlight > peak) {
              peak = inFlight;
            }
            await Future<void>.delayed(const Duration(milliseconds: 5));
            inFlight -= 1;
          },
        ),
      );

      expect(peak, 1);
    });
  });
}
