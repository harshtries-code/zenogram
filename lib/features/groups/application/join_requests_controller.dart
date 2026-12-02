import 'package:flutter/foundation.dart';
import 'package:zenogram/features/groups/data/group_info_repository.dart';
import 'package:zenogram/features/groups/domain/join_request.dart';

class JoinRequestsController extends ChangeNotifier {
  JoinRequestsController({
    required GroupInfoRepository repository,
    required this.chatId,
  }) : _repository = repository;

  final GroupInfoRepository _repository;
  final int chatId;

  List<JoinRequestEntry> _requests = const [];
  String _query = '';
  bool _loading = false;
  bool _busy = false;
  String? _lastError;

  List<JoinRequestEntry> get requests => _requests;
  String get query => _query;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  String? get lastError => _lastError;

  void setQuery(String query) {
    final normalized = query.trim();
    if (normalized == _query) {
      return;
    }
    _query = normalized;
    refresh();
  }

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _requests = await _repository.joinRequests(chatId: chatId, query: _query);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> process(JoinRequestEntry entry, bool approve) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.processJoinRequest(
        chatId: chatId,
        userId: entry.userId,
        approve: approve,
      );
      _requests = _requests
          .where((candidate) => candidate.userId != entry.userId)
          .toList(growable: false);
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
