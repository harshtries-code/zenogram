import 'package:flutter/material.dart';

enum AppDestination {
  settings(
    label: 'Settings',
    inactiveIcon: Icons.settings_outlined,
    activeIcon: Icons.settings_rounded,
  ),
  chats(
    label: 'Chats',
    inactiveIcon: Icons.chat_bubble_outline_rounded,
    activeIcon: Icons.chat_bubble_rounded,
  ),
  search(
    label: 'Search',
    inactiveIcon: Icons.search_rounded,
    activeIcon: Icons.search_rounded,
  ),
  storage(
    label: 'Storage',
    inactiveIcon: Icons.inventory_2_outlined,
    activeIcon: Icons.inventory_2_rounded,
  );

  const AppDestination({
    required this.label,
    required this.inactiveIcon,
    required this.activeIcon,
  });

  final String label;
  final IconData inactiveIcon;
  final IconData activeIcon;
}
