import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/ui/common/measured_size.dart';

void main() {
  group('MeasuredSize', () {
    testWidgets('reports the child size after layout', (tester) async {
      Size? reported;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: MeasuredSize(
              onChange: (size) => reported = size,
              child: const SizedBox(width: 120, height: 44),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(reported, const Size(120, 44));
    });

    testWidgets('reports size changes and ignores repeats', (tester) async {
      final reports = <Size>[];

      Future<void> pumpWithHeight(double height) {
        return tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: MeasuredSize(
                onChange: reports.add,
                child: SizedBox(width: 120, height: height),
              ),
            ),
          ),
        );
      }

      await pumpWithHeight(44);
      await tester.pump();
      expect(reports, [const Size(120, 44)]);

      // A plain rebuild without a size change reports nothing.
      await pumpWithHeight(44);
      await tester.pump();
      expect(reports, hasLength(1));

      await pumpWithHeight(88);
      await tester.pump();
      expect(reports, [const Size(120, 44), const Size(120, 88)]);
    });
  });
}
