import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/data_usage/application/data_usage_controller.dart';
import 'package:zenogram/features/data_usage/domain/data_usage.dart';

class DataUsageScreen extends StatefulWidget {
  const DataUsageScreen({super.key});

  @override
  State<DataUsageScreen> createState() => _DataUsageScreenState();
}

class _DataUsageScreenState extends State<DataUsageScreen> {
  final DataUsageController _controller = DataUsageController.instance();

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
          'Data & Storage',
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
          if (_controller.isLoading && _controller.usage == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final usage = _controller.usage;
          if (usage == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.storage_rounded,
                      size: 48,
                      color: ext.textSecondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _controller.lastError == null
                          ? 'Could not load storage statistics.'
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
          return RefreshIndicator(
            onRefresh: _controller.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _TotalCard(ext: ext, usage: usage),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _controller.isBusy ? null : _confirmClearCache,
                  icon: const Icon(Icons.delete_sweep_rounded),
                  label: Text(
                    _controller.isBusy
                        ? 'Clearing…'
                        : 'Clear cache (${formatBytes(usage.filesBytes)})',
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Chats using space',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ext.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                if (_controller.rowsWithTitles.isEmpty)
                  _EmptyCard(ext: ext)
                else
                  ..._controller.rowsWithTitles.map(
                    (row) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ChatUsageTile(
                        ext: ext,
                        row: row,
                        busy: _controller.isBusy,
                        onClear: () => _confirmClearChat(row),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmClearChat(ChatUsageRow row) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear chat cache?'),
        content: Text(
          'This deletes cached media for "${row.title}". '
          'Messages stay safe and re-download on demand.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final cleared = await _controller.clearChatCache(row);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cleared
              ? 'Cache cleared for "${row.title}".'
              : 'Could not clear the chat cache.',
        ),
      ),
    );
  }

  Future<void> _confirmClearCache() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear cache?'),
        content: const Text(
          'This deletes downloaded media kept on this device. '
          'Your chats and cloud files stay safe and re-download on demand.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final cleared = await _controller.clearCache();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cleared ? 'Cache cleared.' : 'Could not clear the cache.',
        ),
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.ext, required this.usage});

  final ZThemeExtension ext;
  final DataUsage usage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatBytes(usage.totalBytes),
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: ext.textPrimary,
            ),
          ),
          Text(
            '${usage.fileCount} cached files on this device',
            style: TextStyle(fontSize: 13, color: ext.textSecondary),
          ),
          const SizedBox(height: 12),
          _UsageRow(
            ext: ext,
            label: 'Cached files',
            value: formatBytes(usage.filesBytes),
          ),
          _UsageRow(
            ext: ext,
            label: 'Database',
            value: formatBytes(usage.databaseBytes),
          ),
          if (usage.languagePackBytes > 0)
            _UsageRow(
              ext: ext,
              label: 'Language pack',
              value: formatBytes(usage.languagePackBytes),
            ),
          if (usage.logBytes > 0)
            _UsageRow(
              ext: ext,
              label: 'Logs',
              value: formatBytes(usage.logBytes),
            ),
        ],
      ),
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow({
    required this.ext,
    required this.label,
    required this.value,
  });

  final ZThemeExtension ext;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: ext.textSecondary),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: ext.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.ext});

  final ZThemeExtension ext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'No cached files yet.',
        textAlign: TextAlign.center,
        style: TextStyle(color: ext.textSecondary, fontSize: 14),
      ),
    );
  }
}

class _ChatUsageTile extends StatelessWidget {
  const _ChatUsageTile({
    required this.ext,
    required this.row,
    required this.busy,
    required this.onClear,
  });

  final ZThemeExtension ext;
  final ChatUsageRow row;
  final bool busy;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ext.textPrimary,
                  ),
                ),
                Text(
                  '${row.fileCount} files',
                  style: TextStyle(fontSize: 13, color: ext.textSecondary),
                ),
              ],
            ),
          ),
          Text(
            formatBytes(row.sizeBytes),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: ext.textPrimary,
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: busy ? null : onClear,
            icon: const Icon(Icons.cleaning_services_outlined),
            color: ext.textSecondary,
            tooltip: 'Clear this chat\u2019s cache',
          ),
        ],
      ),
    );
  }
}
