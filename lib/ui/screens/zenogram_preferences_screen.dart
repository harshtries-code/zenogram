import 'package:flutter/material.dart';
import 'package:zenogram/core/settings/app_settings.dart';
import 'package:zenogram/core/settings/app_settings_controller.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/ui/screens/appearance_screen.dart';

class ZenogramPreferencesScreen extends StatelessWidget {
  const ZenogramPreferencesScreen({super.key});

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
          appBar: AppBar(
            backgroundColor: ext.appBarBg,
            title: const Text('Zenogram Preferences'),
          ),
          body: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              _PreferencesSection(
                ext: ext,
                label: 'Appearance',
                child: Column(
                  children: [
                    _PreferencesRow(
                      ext: ext,
                      title: 'Appearance',
                      subtitle: 'Theme mode, theme preset, and visual effects.',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AppearanceScreen(),
                        ),
                      ),
                    ),
                    Divider(height: 1, indent: 52, color: ext.dividerColor),
                    _SegmentedSetting<EffectsLevel>(
                      ext: ext,
                      title: 'Effects level',
                      value: settings.effectsLevel,
                      values: EffectsLevel.values,
                      labelBuilder: (level) => level.label,
                      onChanged: controller.setEffectsLevel,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _PreferencesSection(
                ext: ext,
                label: 'Transfers',
                child: _SegmentedSetting<TransferMode>(
                  ext: ext,
                  title: 'Transfer mode',
                  value: settings.transferMode,
                  values: TransferMode.values,
                  labelBuilder: (mode) => mode.label,
                  onChanged: controller.setTransferMode,
                ),
              ),
              const SizedBox(height: 12),
              _PreferencesSection(
                ext: ext,
                label: 'Notifications',
                child: Column(
                  children: [
                    _SwitchRow(
                      ext: ext,
                      title: 'Chat notifications',
                      subtitle: 'Allow message and mention notifications.',
                      value: settings.chatNotificationsEnabled,
                      onChanged: controller.setChatNotificationsEnabled,
                    ),
                    Divider(height: 1, indent: 52, color: ext.dividerColor),
                    _SwitchRow(
                      ext: ext,
                      title: 'Storage notifications',
                      subtitle:
                          'Keep vault upload and restore notifications separate.',
                      value: settings.storageNotificationsEnabled,
                      onChanged: controller.setStorageNotificationsEnabled,
                    ),
                    Divider(height: 1, indent: 52, color: ext.dividerColor),
                    _SwitchRow(
                      ext: ext,
                      title: 'Transfer progress',
                      subtitle:
                          'Show progress updates for long-running transfers.',
                      value: settings.transferProgressNotificationsEnabled,
                      onChanged:
                          controller.setTransferProgressNotificationsEnabled,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _PreferencesSection(
                ext: ext,
                label: 'Battery',
                child: _SwitchRow(
                  ext: ext,
                  title: 'Battery optimization helper',
                  subtitle:
                      'Keep transfer guidance visible for large uploads and downloads.',
                  value: settings.batteryOptimizationHelperEnabled,
                  onChanged: controller.setBatteryOptimizationHelperEnabled,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PreferencesSection extends StatelessWidget {
  const _PreferencesSection({
    required this.ext,
    required this.label,
    required this.child,
  });

  final ZThemeExtension ext;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            label,
            style: TextStyle(
              color: ext.accentPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: ext.sectionBg,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: ext.shadowColor.withValues(
                  alpha: ext.isDark ? 0.18 : 0.05,
                ),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: child,
        ),
      ],
    );
  }
}

class _PreferencesRow extends StatelessWidget {
  const _PreferencesRow({
    required this.ext,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final ZThemeExtension ext;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: ext.accentPrimary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.palette_outlined,
                color: ext.accentPrimary,
                size: 19,
              ),
            ),
            const SizedBox(width: 12),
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
            Icon(Icons.chevron_right_rounded, color: ext.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.ext,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final ZThemeExtension ext;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      value: value,
      onChanged: onChanged,
      activeThumbColor: ext.accentPrimary,
      activeTrackColor: ext.accentPrimary.withValues(alpha: 0.4),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      title: Text(
        title,
        style: TextStyle(
          color: ext.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: ext.textSecondary, fontSize: 12),
      ),
    );
  }
}

class _SegmentedSetting<T> extends StatelessWidget {
  const _SegmentedSetting({
    required this.ext,
    required this.title,
    required this.value,
    required this.values,
    required this.labelBuilder,
    required this.onChanged,
  });

  final ZThemeExtension ext;
  final String title;
  final T value;
  final List<T> values;
  final String Function(T value) labelBuilder;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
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
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: values
                .map((item) {
                  final selected = item == value;
                  return ChoiceChip(
                    label: Text(labelBuilder(item)),
                    selected: selected,
                    onSelected: (_) => onChanged(item),
                  );
                })
                .toList(growable: false),
          ),
        ],
      ),
    );
  }
}
