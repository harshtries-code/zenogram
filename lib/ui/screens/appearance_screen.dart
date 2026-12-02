import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/settings/app_settings_controller.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';

class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({super.key});

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  Future<void> _pickWallpaper() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || path.isEmpty || !mounted) {
      return;
    }
    await AppSettingsController.instance.setChatWallpaper(path);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppSettingsController.instance;
    final ext = Theme.of(context).extension<ZThemeExtension>()!;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          appBar: FrostedAppBar(title: const Text('Appearance')),
          body: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _SectionCard(
                ext: ext,
                title: 'Theme Mode',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ThemeMode.values
                      .map(
                        (mode) => _ChoiceChipTile(
                          label: switch (mode) {
                            ThemeMode.system => 'System',
                            ThemeMode.light => 'Light',
                            ThemeMode.dark => 'Dark',
                          },
                          selected: settings.themeMode == mode,
                          ext: ext,
                          onTap: () => controller.setThemeMode(mode),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
              const SizedBox(height: 12),
              _SectionCard(
                ext: ext,
                title: 'Theme Preset',
                child: Column(
                  children: ZenogramThemePreset.values
                      .map(
                        (preset) => _SettingRow(
                          ext: ext,
                          title: preset.label,
                          subtitle: _presetSubtitle(preset),
                          trailing: settings.themePreset == preset
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  color: ext.accentPrimary,
                                )
                              : null,
                          onTap: () => controller.setThemePreset(preset),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
              const SizedBox(height: 12),
              _SectionCard(
                ext: ext,
                title: 'Effects',
                child: Column(
                  children: EffectsLevel.values
                      .map(
                        (level) => _SettingRow(
                          ext: ext,
                          title: level.label,
                          subtitle: _effectsSubtitle(level),
                          trailing: settings.effectsLevel == level
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  color: ext.accentPrimary,
                                )
                              : null,
                          onTap: () => controller.setEffectsLevel(level),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
              const SizedBox(height: 12),
              _SectionCard(
                ext: ext,
                title: 'Chat wallpaper',
                child: Column(
                  children: [
                    if (settings.chatWallpaperPath != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.file(
                            File(settings.chatWallpaperPath!),
                            height: 140,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    _SettingRow(
                      ext: ext,
                      title: settings.chatWallpaperPath == null
                          ? 'Choose wallpaper'
                          : 'Change wallpaper',
                      subtitle: 'Shown behind every chat thread.',
                      trailing: const Icon(Icons.image_outlined),
                      onTap: _pickWallpaper,
                    ),
                    if (settings.chatWallpaperPath != null)
                      _SettingRow(
                        ext: ext,
                        title: 'Remove wallpaper',
                        subtitle: 'Back to the plain theme.',
                        trailing: const Icon(Icons.delete_outline_rounded),
                        onTap: controller.clearChatWallpaper,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _SectionCard(
                ext: ext,
                title: 'Timestamps',
                child: _SettingRow(
                  ext: ext,
                  title: 'Show seconds',
                  subtitle: 'Include seconds in message times.',
                  trailing: Switch.adaptive(
                    value: settings.showSecondsInTimestamps,
                    activeThumbColor: ext.accentPrimary,
                    onChanged: controller.setShowSecondsInTimestamps,
                  ),
                  onTap: () => controller.setShowSecondsInTimestamps(
                    !settings.showSecondsInTimestamps,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _presetSubtitle(ZenogramThemePreset preset) {
    return switch (preset) {
      ZenogramThemePreset.telegramSky =>
        'Muted Telegram blue with cooler depth and softer glass.',
      ZenogramThemePreset.ivoryNoir =>
        'Warm off-black and ivory palette for a restrained premium look.',
      ZenogramThemePreset.washiVermilion =>
        'Japanese paper tones with vermilion and blue accents.',
    };
  }

  String _effectsSubtitle(EffectsLevel level) {
    return switch (level) {
      EffectsLevel.auto =>
        'Adaptive blur and motion based on device capability.',
      EffectsLevel.reduced => 'Lighter blur and motion for lower-end hardware.',
      EffectsLevel.full => 'Richer glass depth and stronger motion treatment.',
    };
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.ext,
    required this.title,
    required this.child,
  });

  final ZThemeExtension ext;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: ext.shadowColor.withValues(alpha: ext.isDark ? 0.18 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: ext.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ChoiceChipTile extends StatelessWidget {
  const _ChoiceChipTile({
    required this.label,
    required this.selected,
    required this.ext,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final ZThemeExtension ext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? ext.accentPrimary : ext.windowBgGrey,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : ext.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.ext,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final ZThemeExtension ext;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final rowChildren = <Widget>[
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: ext.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(color: ext.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    ];
    final trailingWidget = trailing;
    if (trailingWidget != null) {
      rowChildren.add(trailingWidget);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: rowChildren),
      ),
    );
  }
}
