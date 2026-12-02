import 'package:flutter/material.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/core/theme/theme_controller.dart';
import 'package:zenogram/ui/common/glass_surface.dart';

class ZenogramAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ZenogramAppBar({
    super.key,
    this.showTransferPill = true,
    this.onTransferTap,
  });

  final bool showTransferPill;
  final VoidCallback? onTransferTap;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final controller = ZenogramThemeController.instance;
    final reduceGlass = controller.capabilityProfile(context).reduceGlass;

    return GlassSurface(
      blurEnabled: !reduceGlass,
      sigma: 20,
      borderRadius: BorderRadius.zero,
      child: AppBar(
        backgroundColor: reduceGlass
            ? ext.appBarBg
            : ext.appBarBg.withValues(alpha: 0.72),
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
              child: GestureDetector(
                onTap: onTransferTap,
                child: Tooltip(
                  message: 'Open Storage',
                  child: _TransferPill(accent: ext.accentPrimary),
                ),
              ),
            ),
          PopupMenuButton<_AppBarAction>(
            icon: Icon(Icons.more_vert_rounded, color: ext.textSecondary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            color: ext.sectionBg,
            onSelected: (action) {
              switch (action) {
                case _AppBarAction.lightMode:
                  controller.setThemeMode(ThemeMode.light);
                case _AppBarAction.darkMode:
                  controller.setThemeMode(ThemeMode.dark);
                case _AppBarAction.systemMode:
                  controller.setThemeMode(ThemeMode.system);
                case _AppBarAction.presetSky:
                  controller.setPreset(ZenogramThemePreset.telegramSky);
                case _AppBarAction.presetNoir:
                  controller.setPreset(ZenogramThemePreset.ivoryNoir);
                case _AppBarAction.presetWashi:
                  controller.setPreset(ZenogramThemePreset.washiVermilion);
              }
            },
            itemBuilder: (context) => [
              _ThemeMenuItem(
                value: _AppBarAction.lightMode,
                icon: Icons.light_mode_rounded,
                label: 'Light',
                selected: controller.themeMode == ThemeMode.light,
                ext: ext,
              ),
              _ThemeMenuItem(
                value: _AppBarAction.darkMode,
                icon: Icons.dark_mode_rounded,
                label: 'Dark',
                selected: controller.themeMode == ThemeMode.dark,
                ext: ext,
              ),
              _ThemeMenuItem(
                value: _AppBarAction.systemMode,
                icon: Icons.settings_suggest_rounded,
                label: 'System',
                selected: controller.themeMode == ThemeMode.system,
                ext: ext,
              ),
              const PopupMenuDivider(),
              _ThemeMenuItem(
                value: _AppBarAction.presetSky,
                icon: Icons.palette_rounded,
                label: ZenogramThemePreset.telegramSky.label,
                selected: controller.preset == ZenogramThemePreset.telegramSky,
                ext: ext,
              ),
              _ThemeMenuItem(
                value: _AppBarAction.presetNoir,
                icon: Icons.palette_rounded,
                label: ZenogramThemePreset.ivoryNoir.label,
                selected: controller.preset == ZenogramThemePreset.ivoryNoir,
                ext: ext,
              ),
              _ThemeMenuItem(
                value: _AppBarAction.presetWashi,
                icon: Icons.palette_rounded,
                label: ZenogramThemePreset.washiVermilion.label,
                selected:
                    controller.preset == ZenogramThemePreset.washiVermilion,
                ext: ext,
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

enum _AppBarAction {
  lightMode,
  darkMode,
  systemMode,
  presetSky,
  presetNoir,
  presetWashi,
}

class _ThemeMenuItem extends PopupMenuItem<_AppBarAction> {
  _ThemeMenuItem({
    required _AppBarAction value,
    required IconData icon,
    required String label,
    required bool selected,
    required ZThemeExtension ext,
  }) : super(
         value: value,
         child: Row(
           children: [
             Icon(icon, size: 20, color: ext.textPrimary),
             const SizedBox(width: 12),
             Expanded(child: Text(label)),
             if (selected)
               Icon(Icons.check_rounded, size: 18, color: ext.accentPrimary),
           ],
         ),
       );
}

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
          colors: [accent.withValues(alpha: 0.84), accent],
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
