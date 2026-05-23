import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/app.dart';

void main() {
  testWidgets('Zenogram app renders a startup surface', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ZenogramApp());

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
