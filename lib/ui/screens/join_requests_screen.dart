import 'package:flutter/material.dart';
import 'package:zenogram/core/errors/presentable_error.dart';
import 'package:zenogram/core/theme/app_theme.dart';
import 'package:zenogram/features/groups/application/join_requests_controller.dart';
import 'package:zenogram/features/groups/data/telegram_group_info_repository.dart';
import 'package:zenogram/features/groups/domain/join_request.dart';
import 'package:zenogram/ui/common/frosted_app_bar.dart';

class JoinRequestsScreen extends StatefulWidget {
  const JoinRequestsScreen({
    super.key,
    required this.chatId,
    required this.title,
  });

  final int chatId;
  final String title;

  @override
  State<JoinRequestsScreen> createState() => _JoinRequestsScreenState();
}

class _JoinRequestsScreenState extends State<JoinRequestsScreen> {
  late final JoinRequestsController _controller = JoinRequestsController(
    repository: TelegramGroupInfoRepository.instance(),
    chatId: widget.chatId,
  );
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.refresh();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _process(JoinRequestEntry entry, bool approve) async {
    final ok = await _controller.process(entry, approve);
    if (!mounted || ok) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          presentableError(
            _controller.lastError ?? 'Could not update the request.',
          ),
        ),
      ),
    );
  }

  String _dateLabel(int timestamp) {
    if (timestamp <= 0) {
      return '';
    }
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final time =
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    if (sameDay) {
      return time;
    }
    return '${date.day}/${date.month} $time';
  }

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<ZThemeExtension>()!;
    return Scaffold(
      backgroundColor: ext.windowBgGrey,
      appBar: const FrostedAppBar(title: Text('Join requests')),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isLoading && _controller.requests.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_controller.lastError != null && _controller.requests.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_add_disabled_rounded,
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
          return RefreshIndicator(
            onRefresh: _controller.refresh,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: _controller.requests.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _controller.setQuery,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search requests',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _controller.query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  _controller.setQuery('');
                                },
                                icon: const Icon(Icons.clear_rounded),
                                tooltip: 'Clear search',
                              ),
                        filled: true,
                        fillColor: ext.sectionBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                  );
                }
                if (_controller.requests.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text(
                        _controller.query.isEmpty
                            ? 'No pending join requests.'
                            : 'No matches.',
                        style: TextStyle(
                          color: ext.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                }
                final entry = _controller.requests[index - 1];
                final initial = entry.displayName.trim().isEmpty
                    ? '?'
                    : entry.displayName.trim()[0].toUpperCase();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: ext.sectionBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: ext.accentPrimary.withValues(
                            alpha: 0.15,
                          ),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: ext.textPrimary,
                                ),
                              ),
                              Text(
                                [
                                  if (entry.bio.isNotEmpty) entry.bio,
                                  _dateLabel(entry.dateSeconds),
                                ].where((part) => part.isNotEmpty).join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ext.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _controller.isBusy
                              ? null
                              : () => _process(entry, false),
                          icon: Icon(
                            Icons.close_rounded,
                            color: ext.accentDanger,
                          ),
                          tooltip: 'Decline',
                        ),
                        IconButton(
                          onPressed: _controller.isBusy
                              ? null
                              : () => _process(entry, true),
                          icon: Icon(
                            Icons.check_rounded,
                            color: ext.accentPrimary,
                          ),
                          tooltip: 'Approve',
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
