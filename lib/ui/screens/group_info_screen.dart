import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/groups/application/group_info_controller.dart';
import 'package:zenogram/features/groups/domain/group_info.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/screens/join_requests_screen.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';

class GroupInfoScreen extends StatefulWidget {
  const GroupInfoScreen({super.key, required this.chat});

  final ChatSummary chat;

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  late final GroupInfoController _controller;

  @override
  void initState() {
    super.initState();
    _controller = GroupInfoController.forChat(widget.chat.chatId);
    unawaited(_controller.refresh());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _manageable(GroupMember member) {
    final rights = _controller.ownRights;
    if (!rights.canManageAnyone ||
        member.userId == rights.ownUserId ||
        member.roleLabel == 'Owner') {
      return false;
    }
    return switch (member.roleLabel) {
      'Admin' => rights.canPromote || rights.canRestrict,
      'Banned' => rights.canRestrict,
      _ => rights.canPromote || rights.canRestrict,
    };
  }

  Future<void> _showDescriptionSheet() async {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final textController = TextEditingController(text: _controller.description);
    try {
      final saved = await showGlassSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 8,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Group description',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: ext.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: textController,
                autofocus: true,
                minLines: 1,
                maxLines: 5,
                maxLength: 255,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'What is this group about?',
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      );
      if (saved != true || !mounted) {
        return;
      }
      try {
        await _controller.setDescription(textController.text);
      } catch (error) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(presentableError(error.toString()))),
        );
      }
    } finally {
      textController.dispose();
    }
  }

  Future<void> _showSlowModeSheet() async {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final picked = await showGlassSheet<int>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Slow mode',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: ext.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Members wait this long between messages.',
              style: TextStyle(fontSize: 13, color: ext.textSecondary),
            ),
            const SizedBox(height: 8),
            for (final seconds in slowModeOptions)
              RadioListTile<int>(
                value: seconds,
                groupValue: _controller.slowModeDelaySeconds,
                onChanged: (_) => Navigator.of(sheetContext).pop(seconds),
                title: Text(
                  seconds == 0
                      ? 'Off'
                      : '1 message per ${formatSlowMode(seconds)}',
                ),
                contentPadding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
    );
    if (picked == null || picked == _controller.slowModeDelaySeconds) {
      return;
    }
    try {
      await _controller.setSlowMode(picked);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            picked == 0
                ? 'Slow mode turned off.'
                : 'Slow mode set to ${formatSlowMode(picked)}.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(presentableError(error.toString()))),
      );
    }
  }

  Future<void> _showMemberActions(GroupMember member) async {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final titleController = TextEditingController();
    try {
      await showGlassSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 8,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: _MemberActionsSheet(
            ext: ext,
            controller: _controller,
            member: member,
            titleController: titleController,
            onDone: (message) {
              Navigator.of(sheetContext).pop();
              if (!mounted) {
                return;
              }
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(message)));
            },
          ),
        ),
      );
    } finally {
      titleController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Scaffold(
      backgroundColor: ext.windowBgGrey,
      appBar: FrostedAppBar(
        title: Text(
          widget.chat.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
          if (_controller.isLoading && _controller.members.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_controller.lastError != null &&
              _controller.members.isEmpty &&
              _controller.description.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.group_outlined,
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
              _HeaderCard(
                ext: ext,
                chat: widget.chat,
                controller: _controller,
                onSlowModeTap: _showSlowModeSheet,
                onDescriptionTap: _showDescriptionSheet,
                onJoinRequestsTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => JoinRequestsScreen(
                      chatId: widget.chat.chatId,
                      title: widget.chat.title,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _controller.isChannel ? 'Subscribers' : 'Members',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ext.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              if (_controller.members.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Members are not visible here.',
                    style: TextStyle(color: ext.textSecondary, fontSize: 14),
                  ),
                )
              else
                for (final member in _controller.members)
                  _MemberTile(
                    ext: ext,
                    member: member,
                    onLongPress: _manageable(member)
                        ? () => _showMemberActions(member)
                        : null,
                  ),
              if (_controller.hasMore)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: _controller.isLoadingMore
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          )
                        : TextButton(
                            onPressed: _controller.loadMore,
                            child: const Text('Load more'),
                          ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.ext,
    required this.chat,
    required this.controller,
    this.onSlowModeTap,
    this.onDescriptionTap,
    this.onJoinRequestsTap,
  });

  final ZThemeExtension ext;
  final ChatSummary chat;
  final GroupInfoController controller;
  final VoidCallback? onSlowModeTap;
  final VoidCallback? onDescriptionTap;
  final VoidCallback? onJoinRequestsTap;

  @override
  Widget build(BuildContext context) {
    final count = controller.memberCount;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: chat.avatarColor,
                child: Text(
                  chat.avatarLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chat.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: ext.textPrimary,
                      ),
                    ),
                    if (count > 0)
                      Text(
                        controller.isChannel
                            ? '$count subscribers'
                            : '$count members',
                        style: TextStyle(
                          fontSize: 13,
                          color: ext.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (controller.description.isNotEmpty ||
              controller.canEditDescription) ...[
            const SizedBox(height: 12),
            InkWell(
              onTap: controller.canEditDescription ? onDescriptionTap : null,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        controller.description.isEmpty
                            ? 'Add a description'
                            : controller.description,
                        style: TextStyle(
                          fontSize: 14,
                          color: controller.description.isEmpty
                              ? ext.textSecondary
                              : ext.textPrimary,
                          fontStyle: controller.description.isEmpty
                              ? FontStyle.italic
                              : null,
                        ),
                      ),
                    ),
                    if (controller.canEditDescription) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.edit_rounded,
                        size: 16,
                        color: ext.textSecondary,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          if (controller.canSetSlowMode) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            InkWell(
              onTap: onSlowModeTap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 20,
                      color: ext.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Slow mode',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      formatSlowMode(controller.slowModeDelaySeconds),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: ext.accentPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, color: ext.textSecondary),
                  ],
                ),
              ),
            ),
          ],
          if (controller.canReviewJoinRequests) ...[
            const Divider(height: 1),
            InkWell(
              onTap: onJoinRequestsTap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.person_add_alt_rounded,
                      size: 20,
                      color: ext.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Join requests',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: ext.textSecondary),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.ext,
    required this.member,
    this.onLongPress,
  });

  final ZThemeExtension ext;
  final GroupMember member;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final initial = member.displayName.trim().isEmpty
        ? '?'
        : member.displayName.trim()[0].toUpperCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: ext.sectionBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: ext.accentPrimary.withValues(alpha: 0.15),
                child: Text(
                  initial,
                  style: TextStyle(
                    color: ext.accentPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  member.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ext.textPrimary,
                  ),
                ),
              ),
              if (member.roleLabel.isNotEmpty)
                Text(
                  member.roleLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: ext.accentPrimary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberActionsSheet extends StatefulWidget {
  const _MemberActionsSheet({
    required this.ext,
    required this.controller,
    required this.member,
    required this.titleController,
    required this.onDone,
  });

  final ZThemeExtension ext;
  final GroupInfoController controller;
  final GroupMember member;
  final TextEditingController titleController;
  final ValueChanged<String> onDone;

  @override
  State<_MemberActionsSheet> createState() => _MemberActionsSheetState();
}

class _MemberActionsSheetState extends State<_MemberActionsSheet> {
  bool _working = false;
  bool _confirmBan = false;

  Future<void> _run(GroupAdminAction action, String success) async {
    if (_working) {
      return;
    }
    setState(() => _working = true);
    try {
      await widget.controller.applyAdminAction(
        widget.member,
        action,
        customTitle: action == GroupAdminAction.promote
            ? widget.titleController.text
            : '',
      );
      widget.onDone(success);
    } catch (error) {
      widget.onDone(presentableError(error.toString()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = widget.ext;
    final rights = widget.controller.ownRights;
    final role = widget.member.roleLabel;
    final name = widget.member.displayName;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: ext.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          role.isEmpty ? 'Member' : role,
          style: TextStyle(fontSize: 13, color: ext.textSecondary),
        ),
        const SizedBox(height: 16),
        if ((role == '' || role == 'Restricted') && rights.canPromote) ...[
          if (!widget.controller.isChannel)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: widget.titleController,
                maxLength: 16,
                decoration: const InputDecoration(
                  labelText: 'Admin title (optional)',
                  hintText: 'e.g. moderator',
                ),
              ),
            ),
          _ActionRow(
            ext: ext,
            icon: Icons.admin_panel_settings_outlined,
            label: 'Promote to admin',
            enabled: !_working,
            onTap: () =>
                _run(GroupAdminAction.promote, '$name is now an admin'),
          ),
        ],
        if (role == 'Admin' && rights.canPromote)
          _ActionRow(
            ext: ext,
            icon: Icons.remove_moderator_outlined,
            label: 'Dismiss as admin',
            enabled: !_working,
            onTap: () =>
                _run(GroupAdminAction.dismiss, '$name is no longer an admin'),
          ),
        if (role == 'Banned' && rights.canRestrict)
          _ActionRow(
            ext: ext,
            icon: Icons.person_add_alt_outlined,
            label: 'Unban',
            enabled: !_working,
            onTap: () => _run(GroupAdminAction.unban, '$name was unbanned'),
          ),
        if (role != 'Banned' && rights.canRestrict)
          _ActionRow(
            ext: ext,
            icon: Icons.block_outlined,
            label: _confirmBan ? 'Tap again to confirm ban' : 'Ban from group',
            destructive: true,
            enabled: !_working,
            onTap: () {
              if (!_confirmBan) {
                setState(() => _confirmBan = true);
                return;
              }
              _run(GroupAdminAction.ban, '$name was banned');
            },
          ),
        if (_working)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.ext,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.destructive = false,
  });

  final ZThemeExtension ext;
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? ext.accentDanger : ext.textPrimary;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
