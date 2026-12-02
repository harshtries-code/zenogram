import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/privacy/application/privacy_controller.dart';
import 'package:zenogram/features/privacy/domain/blocked_user.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final PrivacyController _controller = PrivacyController.instance();

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refreshBlockedUsers());
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Scaffold(
      backgroundColor: ext.windowBgGrey,
      appBar: FrostedAppBar(
        title: Text(
          'Blocked users',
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
          if (_controller.isLoading && _controller.blockedUsers.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_controller.lastError != null &&
              _controller.blockedUsers.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.block_rounded,
                      size: 48,
                      color: ext.textSecondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      presentableError(_controller.lastError!),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ext.textSecondary, fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _controller.refreshBlockedUsers,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (_controller.blockedUsers.isEmpty) {
            return Center(
              child: Text(
                'Nobody is blocked.',
                style: TextStyle(color: ext.textSecondary, fontSize: 15),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            itemCount: _controller.blockedUsers.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final user = _controller.blockedUsers[index];
              return _BlockedUserTile(
                ext: ext,
                user: user,
                busy: _controller.isBusy,
                onUnblock: () => _unblock(user),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _unblock(BlockedUser user) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Unblock user?'),
        content: Text('${user.displayName} will be able to message you again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Unblock'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final done = await _controller.unblockUser(user.userId);
    if (mounted && !done) {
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

class _BlockedUserTile extends StatelessWidget {
  const _BlockedUserTile({
    required this.ext,
    required this.user,
    required this.busy,
    required this.onUnblock,
  });

  final ZThemeExtension ext;
  final BlockedUser user;
  final bool busy;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    final initial = user.displayName.trim().isEmpty
        ? '?'
        : user.displayName.trim()[0].toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: ext.accentDanger.withValues(alpha: 0.15),
            child: Text(
              initial,
              style: TextStyle(
                color: ext.accentDanger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              user.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: ext.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: busy ? null : onUnblock,
            child: const Text('Unblock'),
          ),
        ],
      ),
    );
  }
}
