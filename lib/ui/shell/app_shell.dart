import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zenogram/core/navigation/app_destination.dart';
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

class _AppShellState extends State<AppShell> {
  late final PageController _pageController;
  AppDestination _currentDestination = AppDestination.chats;
  bool _fromTap = false;

  static const _orderedDestinations = [
    AppDestination.settings,
    AppDestination.chats,
    AppDestination.search,
    AppDestination.storage,
  ];

  int get _currentIndex => _orderedDestinations.indexOf(_currentDestination);

  static const _pageList = [
    SettingsScreen(),
    ChatsScreen(),
    SearchScreen(),
    StorageScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
    );
  }
}
