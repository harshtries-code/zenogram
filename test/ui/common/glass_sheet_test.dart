import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';

void main() {
  group('showGlassSheet', () {
    Future<void> pumpHarness(WidgetTester tester) {
      return tester.pumpWidget(
        MaterialApp(
          theme: ZenogramAppTheme.themeData(
            preset: ZenogramThemePreset.telegramSky,
            brightness: Brightness.light,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showGlassSheet<void>(
                    context: context,
                    builder: (_) => const Text('sheet body'),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('renders a frosted sheet with a drag handle', (tester) async {
      await pumpHarness(tester);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('sheet body'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);

      await _flushFonts(tester);
    });

    testWidgets('dismisses and returns the popped value', (tester) async {
      var result = 'unset';
      await tester.pumpWidget(
        MaterialApp(
          theme: ZenogramAppTheme.themeData(
            preset: ZenogramThemePreset.telegramSky,
            brightness: Brightness.light,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    result =
                        await showGlassSheet<String>(
                          context: context,
                          showDragHandle: false,
                          builder: (sheetContext) => TextButton(
                            onPressed: () =>
                                Navigator.of(sheetContext).pop('picked'),
                            child: const Text('pick'),
                          ),
                        ) ??
                        'null';
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('pick'));
      await tester.pumpAndSettle();
      expect(result, 'picked');
      expect(find.text('pick'), findsNothing);

      await _flushFonts(tester);
    });
  });

  group('showGlassDialog', () {
    Future<void> pumpHarness(WidgetTester tester) {
      return tester.pumpWidget(
        MaterialApp(
          theme: ZenogramAppTheme.themeData(
            preset: ZenogramThemePreset.telegramSky,
            brightness: Brightness.light,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showGlassDialog<void>(
                    context: context,
                    builder: (_) =>
                        const AlertDialog(title: Text('dialog title')),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('renders a frosted dialog backdrop', (tester) async {
      await pumpHarness(tester);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('dialog title'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);

      await _flushFonts(tester);
    });

    testWidgets('dialog surface stays translucent', (tester) async {
      await pumpHarness(tester);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final background = Theme.of(
        tester.element(find.byType(AlertDialog)),
      ).dialogTheme.backgroundColor;
      expect(background!.a, lessThan(1.0));

      await _flushFonts(tester);
    });
  });
}

/// Settles the asynchronous bundled-font load (see widget_test).
Future<void> _flushFonts(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
  await tester.pump();
}
