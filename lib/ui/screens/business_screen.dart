import 'package:flutter/material.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';
import 'package:zenogram/ui/common/glass_sheet.dart';
import 'package:flutter/services.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/business/application/business_controller.dart';
import 'package:zenogram/features/business/domain/business_models.dart';

class BusinessScreen extends StatefulWidget {
  const BusinessScreen({super.key});

  @override
  State<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends State<BusinessScreen> {
  final BusinessController _controller = BusinessController.instance();

  @override
  void initState() {
    super.initState();
    _controller.refresh();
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
            title: const Text('Business'),
            actions: [
              IconButton(
                onPressed: _controller.isBusy ? null : _openCreateLinkDialog,
                icon: const Icon(Icons.add_link_rounded),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _controller.refresh,
            child: switch (_controller.status) {
              BusinessStatus.loading || BusinessStatus.bootstrapping =>
                const Center(child: CircularProgressIndicator()),
              BusinessStatus.signedOut => _BusinessStateView(
                ext: ext,
                title: 'Sign in to manage business features',
                message:
                    'Business surfaces are tied to the active Telegram account.',
              ),
              BusinessStatus.unavailable => _BusinessStateView(
                ext: ext,
                title: 'Business unavailable',
                message: _controller.errorMessage == null
                    ? 'The current account does not expose Telegram Business features.'
                    : presentableError(_controller.errorMessage!),
              ),
              BusinessStatus.error => _BusinessStateView(
                ext: ext,
                title: 'Business load failed',
                message: _controller.errorMessage == null
                    ? 'An unknown error occurred.'
                    : presentableError(_controller.errorMessage!),
              ),
              BusinessStatus.ready => ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _SectionCard(
                    ext: ext,
                    title: 'Available Features',
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _controller.features
                          .map(
                            (feature) =>
                                _FeaturePill(ext: ext, feature: feature),
                          )
                          .toList(growable: false),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    ext: ext,
                    title: 'Connected Bot',
                    child: _controller.connectedBot == null
                        ? Text(
                            'No business bot is connected to this account.',
                            style: TextStyle(color: ext.textSecondary),
                          )
                        : _ConnectedBotCard(
                            ext: ext,
                            summary: _controller.connectedBot!,
                          ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    ext: ext,
                    title: 'Business Chat Links',
                    actionLabel: 'Create',
                    onAction: _controller.isBusy ? null : _openCreateLinkDialog,
                    child: _controller.chatLinks.isEmpty
                        ? Text(
                            'No business chat links created yet.',
                            style: TextStyle(color: ext.textSecondary),
                          )
                        : Column(
                            children: _controller.chatLinks
                                .map(
                                  (link) => _ChatLinkTile(
                                    ext: ext,
                                    link: link,
                                    onCopy: () => _copy(link.link),
                                    onDelete: () => _confirmDelete(link),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                  ),
                  if (_controller.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      presentableError(_controller.errorMessage!),
                      style: TextStyle(color: ext.accentDanger),
                    ),
                  ],
                ],
              ),
            },
          ),
        );
      },
    );
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Copied to clipboard')));
  }

  Future<void> _openCreateLinkDialog() async {
    final titleController = TextEditingController();
    final draftController = TextEditingController();
    try {
      await _runCreateLinkDialog(titleController, draftController);
    } finally {
      titleController.dispose();
      draftController.dispose();
    }
  }

  Future<void> _runCreateLinkDialog(
    TextEditingController titleController,
    TextEditingController draftController,
  ) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create business chat link'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: draftController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Draft message'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (confirmed == true &&
        titleController.text.trim().isNotEmpty &&
        draftController.text.trim().isNotEmpty) {
      await _controller.createChatLink(
        title: titleController.text,
        draftText: draftController.text,
      );
    }
  }

  Future<void> _confirmDelete(BusinessChatLinkSummary link) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete business link'),
        content: Text('Delete "${link.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _controller.deleteChatLink(link.link);
    }
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.ext,
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final ZThemeExtension ext;
  final String title;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ext.sectionBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: ext.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              if (actionLabel != null)
                TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.ext, required this.feature});

  final ZThemeExtension ext;
  final BusinessFeatureItem feature;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: ext.windowBgGrey,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        feature.title,
        style: TextStyle(color: ext.textSecondary, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ConnectedBotCard extends StatelessWidget {
  const _ConnectedBotCard({required this.ext, required this.summary});

  final ZThemeExtension ext;
  final BusinessConnectedBotSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ext.windowBgGrey,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bot user ID ${summary.botUserId}',
            style: TextStyle(
              color: ext.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            summary.recipientsLabel,
            style: TextStyle(color: ext.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            summary.canReply
                ? 'Bot replies are enabled.'
                : 'Bot replies are disabled.',
            style: TextStyle(color: ext.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _ChatLinkTile extends StatelessWidget {
  const _ChatLinkTile({
    required this.ext,
    required this.link,
    required this.onCopy,
    required this.onDelete,
  });

  final ZThemeExtension ext;
  final BusinessChatLinkSummary link;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ext.windowBgGrey,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    link.title,
                    style: TextStyle(
                      color: ext.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy_rounded),
                ),
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
            Text(
              link.link,
              style: TextStyle(color: ext.accentPrimary, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Text(
              link.draftText,
              style: TextStyle(color: ext.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Text(
              '${link.viewCount} views',
              style: TextStyle(color: ext.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessStateView extends StatelessWidget {
  const _BusinessStateView({
    required this.ext,
    required this.title,
    required this.message,
  });

  final ZThemeExtension ext;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: ext.sectionBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.business_center_rounded,
                  color: ext.accentPrimary,
                  size: 36,
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: TextStyle(
                    color: ext.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ext.textSecondary, height: 1.35),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
