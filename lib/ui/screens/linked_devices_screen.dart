import 'package:flutter/material.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/devices/application/linked_devices_controller.dart';
import 'package:zenogram/features/devices/domain/connected_website.dart';
import 'package:zenogram/features/devices/domain/linked_device.dart';

class LinkedDevicesScreen extends StatefulWidget {
  const LinkedDevicesScreen({super.key});

  @override
  State<LinkedDevicesScreen> createState() => _LinkedDevicesScreenState();
}

class _LinkedDevicesScreenState extends State<LinkedDevicesScreen> {
  static const _ttlOptions = [7, 30, 90, 180, 365];

  final LinkedDevicesController _controller =
      LinkedDevicesController.instance();

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: ext.windowBgGrey,
          appBar: FrostedAppBar(
            title: const Text('Linked Devices'),
            actions: [
              if (_controller.devices.any((device) => !device.isCurrent))
                TextButton(
                  onPressed: _controller.isBusy
                      ? null
                      : _confirmTerminateAllOthers,
                  child: const Text('End Others'),
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _controller.load,
            child: _buildBody(ext),
          ),
        );
      },
    );
  }

  Widget _buildBody(ZThemeExtension ext) {
    if (_controller.isLoading &&
        _controller.devices.isEmpty &&
        _controller.websites.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _SectionCard(
          ext: ext,
          title: 'Automatic Session Cleanup',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose how long inactive sessions stay signed in before Telegram terminates them automatically.',
                style: TextStyle(color: ext.textSecondary, height: 1.35),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _ttlOptions
                    .map(
                      (days) => ChoiceChip(
                        label: Text(_ttlLabel(days)),
                        selected: _controller.inactiveSessionTtlDays == days,
                        onSelected: _controller.isBusy
                            ? null
                            : (selected) {
                                if (selected) {
                                  _controller.updateInactiveSessionTtlDays(
                                    days,
                                  );
                                }
                              },
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          ext: ext,
          title: 'Active Sessions',
          child: _controller.devices.isEmpty
              ? Text(
                  'No active sessions found.',
                  style: TextStyle(color: ext.textSecondary),
                )
              : Column(
                  children: _controller.devices
                      .map(
                        (device) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _DeviceCard(
                            device: device,
                            ext: ext,
                            busy: _controller.isBusy,
                            onToggleCalls: (value) =>
                                _controller.toggleAcceptCalls(
                                  device: device,
                                  canAcceptCalls: value,
                                ),
                            onToggleSecretChats: (value) =>
                                _controller.toggleAcceptSecretChats(
                                  device: device,
                                  canAcceptSecretChats: value,
                                ),
                            onTerminate: device.isCurrent
                                ? null
                                : () => _confirmTerminate(device),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          ext: ext,
          title: 'Connected Websites',
          child: _controller.websites.isEmpty
              ? Text(
                  'No websites are currently signed in with Telegram Login.',
                  style: TextStyle(color: ext.textSecondary),
                )
              : Column(
                  children: _controller.websites
                      .map(
                        (website) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _WebsiteCard(
                            website: website,
                            ext: ext,
                            busy: _controller.isBusy,
                            onDisconnect: () =>
                                _confirmDisconnectWebsite(website),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
        ),
        if (_controller.error != null) ...[
          const SizedBox(height: 12),
          Text(
            _controller.error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: ext.accentDanger),
          ),
        ],
      ],
    );
  }

  String _ttlLabel(int days) {
    if (days >= 365) {
      return '1 year';
    }
    if (days >= 30) {
      final months = (days / 30).round();
      return months == 1 ? '1 month' : '$months months';
    }
    return days == 1 ? '1 day' : '$days days';
  }

  Future<void> _confirmTerminate(LinkedDevice device) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End device session'),
        content: Text(
          'Terminate ${device.displayTitle} on ${device.deviceModel}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Terminate'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _controller.terminateDevice(device.sessionId);
    }
  }

  Future<void> _confirmTerminateAllOthers() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End all other sessions'),
        content: const Text(
          'This will terminate every device except the current one.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('End all'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _controller.terminateAllOtherDevices();
    }
  }

  Future<void> _confirmDisconnectWebsite(ConnectedWebsite website) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Disconnect website'),
        content: Text(
          'Disconnect Telegram Login from ${website.displayTitle}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _controller.disconnectWebsite(website.websiteId);
    }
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
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ext.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.ext,
    required this.busy,
    required this.onToggleCalls,
    required this.onToggleSecretChats,
    required this.onTerminate,
  });

  final LinkedDevice device;
  final ZThemeExtension ext;
  final bool busy;
  final ValueChanged<bool> onToggleCalls;
  final ValueChanged<bool> onToggleSecretChats;
  final VoidCallback? onTerminate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.windowBgGrey,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: ext.accentPrimary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.devices_rounded, color: ext.accentPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.displayTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ext.textPrimary,
                      ),
                    ),
                    Text(
                      device.displaySubtitle,
                      style: TextStyle(fontSize: 13, color: ext.textSecondary),
                    ),
                  ],
                ),
              ),
              if (device.isCurrent)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: ext.accentPrimary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'Current',
                    style: TextStyle(
                      color: ext.accentPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '${device.location} - ${device.ipAddress}',
            style: TextStyle(fontSize: 13, color: ext.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            'Last active ${_formatDate(device.lastActiveDate)}',
            style: TextStyle(fontSize: 13, color: ext.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            'Signed in ${_formatDate(device.loginDate)}',
            style: TextStyle(fontSize: 13, color: ext.textSecondary),
          ),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Accept calls'),
            subtitle: const Text('Allow this session to take Telegram calls'),
            value: device.canAcceptCalls,
            onChanged: busy ? null : onToggleCalls,
          ),
          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Accept secret chats'),
            subtitle: const Text('Allow this session to receive secret chats'),
            value: device.canAcceptSecretChats,
            onChanged: busy ? null : onToggleSecretChats,
          ),
          if (onTerminate != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: busy ? null : onTerminate,
                child: const Text('Terminate'),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDate(int timestamp) {
    if (timestamp <= 0) {
      return 'unknown';
    }
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day}/${date.month}/${date.year} ${date.hour}:$minute';
  }
}

class _WebsiteCard extends StatelessWidget {
  const _WebsiteCard({
    required this.website,
    required this.ext,
    required this.busy,
    required this.onDisconnect,
  });

  final ConnectedWebsite website;
  final ZThemeExtension ext;
  final bool busy;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.windowBgGrey,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: ext.accentSecondary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.language_rounded, color: ext.accentSecondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      website.displayTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ext.textPrimary,
                      ),
                    ),
                    Text(
                      website.displaySubtitle,
                      style: TextStyle(fontSize: 13, color: ext.textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: busy ? null : onDisconnect,
                child: const Text('Disconnect'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${website.location} - ${website.ipAddress}',
            style: TextStyle(fontSize: 13, color: ext.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            'Last active ${_formatDate(website.lastActiveDate)}',
            style: TextStyle(fontSize: 13, color: ext.textSecondary),
          ),
          if (website.botUserId > 0) ...[
            const SizedBox(height: 6),
            Text(
              'Bot user ID ${website.botUserId}',
              style: TextStyle(fontSize: 13, color: ext.textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(int timestamp) {
    if (timestamp <= 0) {
      return 'unknown';
    }
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day}/${date.month}/${date.year} ${date.hour}:$minute';
  }
}
