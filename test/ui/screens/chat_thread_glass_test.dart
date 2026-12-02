import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/ui/common/measured_size.dart';
import 'package:zenogram/ui/screens/chat_thread_screen.dart';

void main() {
  group('ChatThreadScreen frosted bars', () {
    const chat = ChatSummary(
      chatId: 1,
      title: 'Ada',
      preview: 'Hello',
      timestampLabel: '9:41',
      unreadCount: 0,
      avatarLabel: 'A',
      avatarColor: Color(0xFF2AABEE),
      type: TelegramConversationType.privateChat,
      isMuted: false,
      isPinned: false,
      isArchived: false,
      folderIds: [],
    );

    Future<void> pumpThread(WidgetTester tester) {
      return tester.pumpWidget(
        MaterialApp(
          theme: ZenogramAppTheme.themeData(
            preset: ZenogramThemePreset.telegramSky,
            brightness: Brightness.light,
          ),
          home: const ChatThreadScreen(chat: chat),
        ),
      );
    }

    testWidgets('thread bar is frosted and the body extends under it', (
      tester,
    ) async {
      await pumpThread(tester);
      await tester.pump();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.extendBodyBehindAppBar, isTrue);
      // One blur for the top bar, one for the composer overlay.
      expect(find.byType(BackdropFilter), findsNWidgets(2));

      // Flush the asynchronous bundled-font load (see widget_test).
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pump();
    });

    testWidgets('composer floats over the list in a measured overlay', (
      tester,
    ) async {
      await pumpThread(tester);
      await tester.pump();

      expect(find.byType(MeasuredSize), findsOneWidget);
      expect(find.text('Message'), findsOneWidget);

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pump();
    });
  });
}
