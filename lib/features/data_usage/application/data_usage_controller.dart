import 'package:flutter/foundation.dart';
import 'package:zenogram/features/chats/data/telegram_chat_repository.dart';
import 'package:zenogram/features/chats/domain/chat_summary.dart';
import 'package:zenogram/features/data_usage/data/data_usage_repository.dart';
import 'package:zenogram/features/data_usage/data/telegram_data_usage_repository.dart';
import 'package:zenogram/features/data_usage/domain/data_usage.dart';

/// A per-chat usage row with a resolved display title.
@immutable
class ChatUsageRow {
  const ChatUsageRow({
    required this.chatId,
    required this.title,
    required this.sizeBytes,
    required this.fileCount,
  });

  final int chatId;
  final String title;
  final int sizeBytes;
  final int fileCount;
}

class DataUsageController extends ChangeNotifier {
  DataUsageController._({required DataUsageRepository repository})
    : _repository = repository;

  factory DataUsageController.instance() {
    return _instance ??= DataUsageController._(
      repository: TelegramDataUsageRepository.instance(),
    );
  }

  static DataUsageController? _instance;

  final DataUsageRepository _repository;

  DataUsage? _usage;
  bool _loading = false;
  bool _busy = false;
  String? _lastError;

  DataUsage? get usage => _usage;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  String? get lastError => _lastError;

  List<ChatUsageRow> get rowsWithTitles {
    final usage = _usage;
    if (usage == null) {
      return const [];
    }
    final chats = TelegramChatRepository.instance().currentChats;
    return [
      for (final entry in usage.byChat)
        ChatUsageRow(
          chatId: entry.chatId,
          title: _titleFor(entry.chatId, chats),
          sizeBytes: entry.sizeBytes,
          fileCount: entry.fileCount,
        ),
    ];
  }

  String _titleFor(int chatId, List<ChatSummary> chats) {
    for (final chat in chats) {
      if (chat.chatId == chatId) {
        return chat.title;
      }
    }
    return 'Chat $chatId';
  }

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _usage = await _repository.loadUsage();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> clearCache() async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.clearCache();
      _usage = await _repository.loadUsage();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> clearChatCache(ChatUsageRow row) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.clearChatCache(row.chatId);
      _usage = await _repository.loadUsage();
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
