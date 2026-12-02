import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/navigation/app_destination.dart';
import 'package:zenogram/core/notifications/notification_route.dart';
import 'package:zenogram/core/notifications/zenogram_notifications.dart';
import 'package:zenogram/core/share/share_receive_service.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/storage_vault/application/storage_vault_controller.dart';
import 'package:zenogram/ui/screens/chat_thread_screen.dart';
import 'package:zenogram/ui/screens/chats_screen.dart';
import 'package:zenogram/ui/screens/search_screen.dart';
import 'package:zenogram/ui/screens/settings_screen.dart';
import 'package:zenogram/ui/screens/storage_screen.dart';
import 'package:zenogram/ui/shell/widgets/floating_nav_bar.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late final PageController _pageController;
  AppDestination _currentDestination = AppDestination.chats;
  bool _fromTap = false;
  bool _checkingShares = false;
  bool _launchRouteHandled = false;
  final ShareReceiveService _shareService = ShareReceiveService();
  StreamSubscription<String?>? _notificationResponses;

  static const _orderedDestinations = [
    AppDestination.settings,
    AppDestination.chats,
    AppDestination.search,
    AppDestination.storage,
  ];

  int get _currentIndex => _orderedDestinations.indexOf(_currentDestination);

  List<Widget> get _pageList => [
    const SettingsScreen(),
    ChatsScreen(
      onOpenSearch: () => _goToDestination(AppDestination.search),
      onOpenStorage: () => _goToDestination(AppDestination.storage),
    ),
    const SearchScreen(),
    const StorageScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _drainSharedFiles());
    _notificationResponses = ZenogramNotifications.instance
        .watchResponses()
        .listen(_openNotificationRoute);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openLaunchNotification(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationResponses?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _openLaunchNotification() async {
    if (_launchRouteHandled) {
      return;
    }
    _launchRouteHandled = true;
    final payload = await ZenogramNotifications.instance.consumeLaunchPayload();
    if (!mounted) {
      return;
    }
    _openNotificationRoute(payload);
  }

  void _openNotificationRoute(String? payload) {
    final route = parseNotificationRoute(payload);
    if (route == null || !mounted) {
      return;
    }
    if (!route.isChat) {
      _goToDestination(AppDestination.storage);
      return;
    }
    final chats = TelegramChatRepository.instance().currentChats;
    for (final chat in chats) {
      if (chat.chatId == route.chatId) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => ChatThreadScreen(chat: chat)),
        );
        return;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _drainSharedFiles();
    }
  }

  Future<void> _drainSharedFiles() async {
    if (_checkingShares) {
      return;
    }
    _checkingShares = true;
    try {
      final files = await _shareService.drainSharedFiles();
      if (files.isEmpty || !mounted) {
        return;
      }
      _goToDestination(AppDestination.storage);
      try {
        await StorageVaultController.instance().uploadFiles([
          for (final file in files) file.path,
        ]);
      } catch (error) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(presentableError(error))));
        return;
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            files.length == 1
                ? 'Saved ${files.single.name} to the vault.'
                : 'Saved ${files.length} shared files to the vault.',
          ),
        ),
      );
    } finally {
      _checkingShares = false;
    }
  }

  void _onNavTap(int index) {
    if (index == _currentIndex) {
      return;
    }

    _fromTap = true;
    HapticFeedback.selectionClick();
    setState(() => _currentDestination = _orderedDestinations[index]);

    final distance = (_pageController.page ?? _currentIndex.toDouble()) - index;
    if (distance.abs() <= 1.0) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    } else {
      _pageController.jumpToPage(index);
    }
  }

  void _goToDestination(AppDestination destination) {
    _onNavTap(_orderedDestinations.indexOf(destination));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentDestination == AppDestination.chats,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _goToDestination(AppDestination.chats);
        }
      },
      child: Scaffold(
        extendBody: true,
        body: PageView(
          controller: _pageController,
          physics: const PageScrollPhysics(),
          onPageChanged: (index) {
            if (!_fromTap) {
              HapticFeedback.selectionClick();
            }
            _fromTap = false;
            setState(() => _currentDestination = _orderedDestinations[index]);
          },
          children: _pageList,
        ),
        bottomNavigationBar: FloatingNavBar(
          currentDestination: _currentDestination,
          onTap: _onNavTap,
        ),
      ),
    );
  }
}
