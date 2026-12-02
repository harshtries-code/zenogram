import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/privacy/application/privacy_controller.dart';
import 'package:zenogram/features/privacy/domain/privacy_setting.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/ui/screens/blocked_users_screen.dart';

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  final PrivacyController _controller = PrivacyController.instance();

  static const _options = [
    PrivacyVisibility.everybody,
    PrivacyVisibility.contacts,
    PrivacyVisibility.nobody,
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Scaffold(
      backgroundColor: ext.windowBgGrey,
      appBar: FrostedAppBar(
        title: Text(
          'Privacy',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: ext.textPrimary,
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isLoading && _controller.states.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_controller.states.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.privacy_tip_outlined,
                      size: 48,
                      color: ext.textSecondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _controller.lastError == null
                          ? 'Could not load privacy settings.'
                          : presentableError(_controller.lastError!),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ext.textSecondary, fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _controller.refresh,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              for (final state in _controller.states) ...[
                _PrivacyRow(
                  ext: ext,
                  state: state,
                  busy: _controller.isBusy,
                  onTap: () => _openOptions(state),
                ),
                const SizedBox(height: 8),
              ],
              _BlockedRow(
                ext: ext,
                busy: _controller.isBusy,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BlockedUsersScreen(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openOptions(PrivacySettingState state) async {
    final choice = await showGlassSheet<PrivacyVisibility>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                state.key.label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (state.visibility == PrivacyVisibility.custom)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text(
                  'You have custom exceptions. Picking an option replaces them.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(
                      sheetContext,
                    ).extension<ZThemeExtension>()!.textSecondary,
                  ),
                ),
              ),
            RadioGroup<PrivacyVisibility>(
              groupValue: state.visibility == PrivacyVisibility.custom
                  ? null
                  : state.visibility,
              onChanged: (value) {
                if (value != null) {
                  Navigator.of(sheetContext).pop(value);
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final option in _options)
                    RadioListTile<PrivacyVisibility>(
                      value: option,
                      title: Text(option.label),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    final saved = await _controller.setVisibility(
      key: state.key,
      visibility: choice,
    );
    if (mounted && !saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            presentableError(_controller.lastError ?? 'Something went wrong.'),
          ),
        ),
      );
    }
  }
}

class _BlockedRow extends StatelessWidget {
  const _BlockedRow({
    required this.ext,
    required this.busy,
    required this.onTap,
  });

  final ZThemeExtension ext;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: busy ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ext.sectionBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Blocked users',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: ext.textPrimary,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: ext.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _PrivacyRow extends StatelessWidget {
  const _PrivacyRow({
    required this.ext,
    required this.state,
    required this.busy,
    required this.onTap,
  });

  final ZThemeExtension ext;
  final PrivacySettingState state;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: busy ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ext.sectionBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                state.key.label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: ext.textPrimary,
                ),
              ),
            ),
            Text(
              state.visibility.label,
              style: TextStyle(
                fontSize: 14,
                color: state.visibility == PrivacyVisibility.custom
                    ? ext.accentWarning
                    : ext.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: ext.textSecondary),
          ],
        ),
      ),
    );
  }
}
