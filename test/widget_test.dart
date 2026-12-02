import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/app.dart';

void main() {
  testWidgets('Zenogram app renders a startup surface', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ZenogramApp());
    // Let the asynchronous bundled-font load finish on real time, then
    // flush its frame callback. pumpAndSettle would hang on the startup
    // progress indicator.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
