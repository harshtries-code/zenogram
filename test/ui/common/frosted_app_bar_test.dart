import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_surface.dart';

void main() {
  Future<void> pumpBar(
    WidgetTester tester, {
    Color? tint,
    List<Widget>? actions,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: ZenogramAppTheme.themeData(
          preset: ZenogramThemePreset.telegramSky,
          brightness: Brightness.light,
        ),
        home: Scaffold(
          appBar: FrostedAppBar(
            title: const Text('Bar title'),
            actions: actions,
            tint: tint,
          ),
          body: const Text('body'),
        ),
      ),
    );
  }

  group('FrostedAppBar', () {
    testWidgets('renders title and actions over a blur surface', (
      tester,
    ) async {
      await pumpBar(
        tester,
        actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.add))],
      );

      expect(find.text('Bar title'), findsOneWidget);
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.byType(GlassSurface), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);

      await _flushFonts(tester);
    });

    testWidgets('bar background stays translucent', (tester) async {
      await pumpBar(tester);

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      final alpha = (appBar.backgroundColor?.a ?? 1.0);
      expect(alpha, lessThan(1.0));
      expect(alpha, greaterThan(0.0));

      await _flushFonts(tester);
    });

    testWidgets('tint overrides the theme bar color', (tester) async {
      await pumpBar(tester, tint: Colors.black);

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      final background = appBar.backgroundColor!;
      // Black tint at 0.72 alpha: channels stay near zero.
      expect(background.r, lessThan(0.05));
      expect(background.g, lessThan(0.05));
      expect(background.b, lessThan(0.05));

      await _flushFonts(tester);
    });

    testWidgets('preferred size grows with a bottom widget', (tester) async {
      const bar = FrostedAppBar(title: Text('t'));
      expect(bar.preferredSize.height, kToolbarHeight);

      const withBottom = FrostedAppBar(
        title: Text('t'),
        bottom: TabBar(
          tabs: [
            Tab(text: 'one'),
            Tab(text: 'two'),
          ],
        ),
      );
      expect(withBottom.preferredSize.height, greaterThan(kToolbarHeight));
    });
  });
}

Future<void> _flushFonts(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
  await tester.pump();
}
