import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/shell/widgets/zenogram_app_bar.dart';

void main() {
  group('ZenogramAppBar', () {
    Future<void> pumpBar(WidgetTester tester) {
      return tester.pumpWidget(
        MaterialApp(
          theme: ZenogramAppTheme.themeData(
            preset: ZenogramThemePreset.telegramSky,
            brightness: Brightness.light,
          ),
          home: const Scaffold(appBar: ZenogramAppBar(), body: Text('body')),
        ),
      );
    }

    testWidgets('renders frosted glass when effects are full', (tester) async {
      await pumpBar(tester);
      await tester.pump();

      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.text('Zenogram'), findsOneWidget);

      // Flush the asynchronous bundled-font load (see widget_test).
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pump();
    });

    testWidgets('bar background stays translucent over content', (
      tester,
    ) async {
      await pumpBar(tester);
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.backgroundColor!.a, lessThan(1.0));
    });
  });
}
