import 'package:flutter/material.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/core/app/app_version.dart';
import 'package:zenogram/core/telegram/telegram_client.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/accounts/application/account_session_controller.dart';
import 'package:zenogram/features/accounts/domain/account_session.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/ui/screens/business_screen.dart';
import 'package:zenogram/ui/screens/calls_screen.dart';
import 'package:zenogram/ui/screens/chat_thread_screen.dart';
import 'package:zenogram/ui/screens/linked_devices_screen.dart';
import 'package:zenogram/ui/screens/data_usage_screen.dart';
import 'package:zenogram/ui/screens/privacy_screen.dart';
import 'package:zenogram/ui/screens/profile_screen.dart';
import 'package:zenogram/ui/screens/proxy_screen.dart';
import 'package:zenogram/ui/screens/security_screen.dart';
import 'package:zenogram/ui/screens/stories_screen.dart';
import 'package:zenogram/ui/screens/zenogram_preferences_screen.dart';
import 'package:zenogram/ui/shell/widgets/zenogram_app_bar.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AccountSessionController _accountController =
      AccountSessionController.instance();

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    final bottomPad = MediaQuery.of(context).padding.bottom + 90;
    final topPad = MediaQuery.of(context).padding.top + 56;

    return AnimatedBuilder(
      animation: _accountController,
      builder: (context, _) {
        final selected = _selectedAccount;
        final savedMessagesChat = _savedMessagesChat;

        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          extendBodyBehindAppBar: true,
          appBar: const ZenogramAppBar(showTransferPill: false),
          body: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            padding: EdgeInsets.only(top: topPad, bottom: bottomPad),
            children: [
              GestureDetector(
                onTap: selected == null
                    ? null
                    : () => _open(const ProfileScreen()),
                child: _ProfileHeader(ext: ext, session: selected),
              ),
              _SettingsGroup(
                ext: ext,
                label: 'Accounts',
                items: [
                  ..._accountController.sessions.map(
                    (session) => _SettingsAction(
                      icon: session.isSelected
                          ? Icons.check_circle_rounded
                          : Icons.account_circle_rounded,
                      color: session.isSelected
                          ? ext.accentPrimary
                          : ext.accentSecondary,
                      title: session.displayName,
                      subtitle: session.isSelected
                          ? 'Current account${session.isPremium ? ' - Premium' : ''}'
                          : 'Switch to this account${session.isPremium ? ' - Premium' : ''}',
                      onTap: () =>
                          _accountController.selectAccount(session.accountId),
                    ),
                  ),
                  _SettingsAction(
                    icon: Icons.add_circle_outline_rounded,
                    color: ext.accentSuccess,
                    title: 'Add Account',
                    subtitle: 'Create a new Telegram runtime slot',
                    onTap: _accountController.beginAddAccount,
                  ),
                  if (_accountController.hasPendingAccount)
                    _SettingsAction(
                      icon: Icons.close_rounded,
                      color: ext.accentDanger,
                      title: 'Cancel Pending Account',
                      subtitle:
                          'Return to an existing account without signing in',
                      onTap: _accountController.cancelPendingAccount,
                    ),
                ],
              ),
              _SettingsGroup(
                ext: ext,
                items: [
                  if (savedMessagesChat != null)
                    _SettingsAction(
                      icon: Icons.bookmark_rounded,
                      color: ext.accentSecondary,
                      title: 'Saved Messages',
                      subtitle: 'Open your Telegram cloud chat',
                      onTap: () =>
                          _open(ChatThreadScreen(chat: savedMessagesChat)),
                    ),
                  _SettingsAction(
                    icon: Icons.devices_rounded,
                    color: ext.accentSuccess,
                    title: 'Linked Devices',
                    subtitle: 'Manage active Telegram sessions',
                    onTap: () => _open(const LinkedDevicesScreen()),
                  ),
                  _SettingsAction(
                    icon: Icons.vpn_lock_rounded,
                    color: ext.accentTertiary,
                    title: 'Proxy',
                    subtitle: 'Route Telegram through SOCKS5, HTTP, or MTProto',
                    onTap: () => _open(const ProxyScreen()),
                  ),
                  _SettingsAction(
                    icon: Icons.lock_rounded,
                    color: ext.accentWarning,
                    title: 'Two-Step Verification',
                    subtitle: 'Password, hint, and recovery email',
                    onTap: () => _open(const SecurityScreen()),
                  ),
                  _SettingsAction(
                    icon: Icons.privacy_tip_rounded,
                    color: ext.accentSecondary,
                    title: 'Privacy',
                    subtitle: 'Last seen, photo, calls, and invites',
                    onTap: () => _open(const PrivacyScreen()),
                  ),
                  _SettingsAction(
                    icon: Icons.storage_rounded,
                    color: ext.accentPrimary,
                    title: 'Data & Storage',
                    subtitle: 'Usage breakdown and cache clearing',
                    onTap: () => _open(const DataUsageScreen()),
                  ),
                  _SettingsAction(
                    icon: Icons.tune_rounded,
                    color: ext.accentPrimary,
                    title: 'Zenogram Preferences',
                    subtitle:
                        'Appearance, transfers, notifications, and battery.',
                    onTap: () => _open(const ZenogramPreferencesScreen()),
                  ),
                ],
              ),
              _SettingsGroup(
                ext: ext,
                label: 'Telegram Surfaces',
                items: [
                  _SettingsAction(
                    icon: Icons.auto_stories_rounded,
                    color: ext.accentWarning,
                    title: 'Stories',
                    subtitle: 'View active Telegram stories',
                    onTap: () => _open(const StoriesScreen()),
                  ),
                  _SettingsAction(
                    icon: Icons.call_rounded,
                    color: ext.accentPrimary,
                    title: 'Calls & Streams',
                    subtitle: 'Direct call state, video chats, RTMP',
                    onTap: () => _open(const CallsScreen()),
                  ),
                  _SettingsAction(
                    icon: Icons.business_center_rounded,
                    color: ext.accentSecondary,
                    title: 'Business',
                    subtitle: 'Chat links, connected bot, account features',
                    onTap: () => _open(const BusinessScreen()),
                  ),
                ],
              ),
              _SettingsGroup(
                ext: ext,
                items: [
                  _SettingsAction(
                    icon: Icons.info_outline_rounded,
                    color: ext.accentPrimary,
                    title: 'About Zenogram',
                    subtitle: 'Version $kZenogramVersion',
                    onTap: _showAbout,
                  ),
                ],
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                decoration: BoxDecoration(
                  color: ext.sectionBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: InkWell(
                  onTap: selected == null ? null : () => _logout(selected),
                  borderRadius: BorderRadius.circular(14),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          size: 19,
                          color: Color(0xFFFF3B30),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Log Out',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFFF3B30),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  AccountSession? get _selectedAccount {
    final sessions = _accountController.sessions;
    if (sessions.isEmpty) {
      return null;
    }
    for (final session in sessions) {
      if (session.isSelected) {
        return session;
      }
    }
    return sessions.first;
  }

  ChatSummary? get _savedMessagesChat {
    final chats = TelegramChatRepository.instance().currentChats;
    final selfId = _selectedAccount?.accountId;
    if (selfId != null) {
      for (final chat in chats) {
        if (chat.type == TelegramConversationType.privateChat &&
            chat.peerUserId == selfId) {
          return chat;
        }
      }
    }
    for (final chat in chats) {
      if (chat.title == 'Saved Messages') {
        return chat;
      }
    }
    return null;
  }

  Future<void> _logout(AccountSession session) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: Text(
          'This signs out ${session.displayName} on this device. '
          'Your cloud chats stay safe on Telegram.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _accountController.logoutAccount(session.accountId);
    }
  }

  Future<void> _open(Widget screen) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'Zenogram',
      applicationVersion: kZenogramVersion,
      applicationLegalese: 'Flutter Telegram client rebuild',
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.ext, required this.session});

  final ZThemeExtension ext;
  final AccountSession? session;

  @override
  Widget build(BuildContext context) {
    final name = session?.displayName ?? 'Zenogram';
    final initials = _initialsForName(name);
    final detail = session == null
        ? 'No active account session'
        : 'Account ID ${session!.accountId}${session!.isPremium ? ' - Premium' : ''}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [ext.accentSecondary, ext.accentPrimary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ext.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: TextStyle(fontSize: 13, color: ext.textSecondary),
          ),
        ],
      ),
    );
  }

  String _initialsForName(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) {
      return 'ZG';
    }
    if (words.length == 1) {
      return words.first.substring(0, 1).toUpperCase();
    }
    return '${words.first[0]}${words[1][0]}'.toUpperCase();
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.ext, required this.items, this.label});

  final ZThemeExtension ext;
  final List<_SettingsAction> items;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(left: 20, bottom: 6),
            child: Text(
              label!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ext.accentPrimary,
                letterSpacing: 0.2,
              ),
            ),
          ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          decoration: BoxDecoration(
            color: ext.sectionBg,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: ext.shadowColor.withValues(
                  alpha: ext.isDark ? 0.2 : 0.05,
                ),
                blurRadius: 14,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isLast = index == items.length - 1;
              return Column(
                children: [
                  InkWell(
                    onTap: item.onTap,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: item.color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(item.icon, color: item.color, size: 19),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: ext.textPrimary,
                                  ),
                                ),
                                Text(
                                  item.subtitle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: ext.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: ext.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isLast)
                    Divider(height: 0.5, indent: 58, color: ext.dividerColor),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _SettingsAction {
  const _SettingsAction({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}
