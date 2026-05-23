import 'package:flutter/material.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/core/theme/theme_controller.dart';

class ZenogramAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ZenogramAppBar({
    super.key,
    this.showTransferPill = true,
  });

  final bool showTransferPill;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final controller = ZenogramThemeController.instance;

    return AppBar(
      backgroundColor: ext.appBarBg,
      title: Text(
        'Zenogram',
        style: TextStyle(
          color: ext.appBarTitle,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      actions: [
        if (showTransferPill)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: _TransferPill(accent: ext.accentPrimary),
          ),
        PopupMenuButton<_AppBarAction>(
          icon: Icon(Icons.more_vert_rounded, color: ext.textSecondary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          color: ext.sectionBg,
          onSelected: (action) {
            switch (action) {
              case _AppBarAction.toggleMode:
                controller.toggleThemeMode();
              case _AppBarAction.cycleTheme:
                controller.cyclePreset();
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: _AppBarAction.toggleMode,
              child: Row(
                children: [
                  Icon(
                    controller.themeMode == ThemeMode.dark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                    size: 20,
                    color: ext.textPrimary,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    controller.themeMode == ThemeMode.dark
                        ? 'Light Mode'
                        : 'Dark Mode',
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: _AppBarAction.cycleTheme,
              child: Row(
                children: [
                  Icon(Icons.palette_rounded, size: 20, color: ext.textPrimary),
                  const SizedBox(width: 12),
                  const Text('Cycle Theme'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

enum _AppBarAction { toggleMode, cycleTheme }

class _TransferPill extends StatelessWidget {
  const _TransferPill({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.84),
            accent,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.swap_vert_rounded,
          size: 18,
          color: Colors.white.withValues(alpha: 0.96),
        ),
      ),
    );
  }
}
