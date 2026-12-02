import 'package:flutter/foundation.dart';
import 'package:zenogram/features/groups/data/group_info_repository.dart';
import 'package:zenogram/features/groups/data/telegram_group_info_repository.dart';
import 'package:zenogram/features/groups/domain/group_info.dart';

class GroupInfoController extends ChangeNotifier {
  GroupInfoController({
    required GroupInfoRepository repository,
    required this.chatId,
  }) : _repository = repository;

  factory GroupInfoController.forChat(int chatId) {
    return GroupInfoController(
      repository: TelegramGroupInfoRepository.instance(),
      chatId: chatId,
    );
  }

  final GroupInfoRepository _repository;
  final int chatId;

  String _description = '';
  int _memberCount = 0;
  bool _isChannel = false;
  List<GroupMember> _members = const [];
  OwnGroupRights _ownRights = const OwnGroupRights.none(ownUserId: 0);
  int _slowModeDelaySeconds = 0;
  bool _supportsSlowMode = false;
  bool _loading = false;
  bool _loadingMore = false;
  bool _applyingAction = false;
  bool _hasMore = true;
  String? _lastError;

  String get description => _description;
  int get memberCount => _memberCount;
  bool get isChannel => _isChannel;
  List<GroupMember> get members => _members;
  OwnGroupRights get ownRights => _ownRights;
  int get slowModeDelaySeconds => _slowModeDelaySeconds;
  bool get supportsSlowMode => _supportsSlowMode;

  /// Slow mode needs an admin who can restrict members (or the owner).
  bool get canSetSlowMode =>
      _supportsSlowMode && (_ownRights.isOwner || _ownRights.canRestrict);

  bool get canEditDescription => _ownRights.isOwner || _ownRights.canChangeInfo;

  bool get canReviewJoinRequests =>
      !_isChannel && (_ownRights.isOwner || _ownRights.canInviteUsers);
  bool get isLoading => _loading;
  bool get isLoadingMore => _loadingMore;
  bool get isApplyingAction => _applyingAction;
  bool get hasMore => _hasMore;
  String? get lastError => _lastError;

  Future<void> refresh() async {
    _members = const [];
    _hasMore = true;
    _lastError = null;
    notifyListeners();
    await loadMore(initial: true);
    await _loadOwnRights();
  }

  Future<void> _loadOwnRights() async {
    try {
      _ownRights = await _repository.loadOwnRights(chatId: chatId);
    } catch (_) {
      _ownRights = const OwnGroupRights.none(ownUserId: 0);
    }
    notifyListeners();
  }

  /// Applies an admin [action] to [member], then reloads the member list.
  ///
  /// Throws a [StateError] with the server message on failure.
  Future<void> applyAdminAction(
    GroupMember member,
    GroupAdminAction action, {
    String customTitle = '',
  }) async {
    if (_applyingAction) {
      return;
    }
    _applyingAction = true;
    notifyListeners();
    try {
      await _repository.applyAdminAction(
        chatId: chatId,
        userId: member.userId,
        action: action,
        customTitle: customTitle,
      );
    } finally {
      _applyingAction = false;
      notifyListeners();
    }
    await refresh();
  }

  /// Sets slow mode, then reloads info. Throws server errors to the UI.
  Future<void> setSlowMode(int seconds) async {
    if (_applyingAction) {
      return;
    }
    _applyingAction = true;
    notifyListeners();
    try {
      await _repository.setSlowMode(chatId: chatId, seconds: seconds);
    } finally {
      _applyingAction = false;
      notifyListeners();
    }
    await refresh();
  }

  /// Sets the description, then reloads info. Throws server errors.
  Future<void> setDescription(String description) async {
    if (_applyingAction) {
      return;
    }
    _applyingAction = true;
    notifyListeners();
    try {
      await _repository.setDescription(
        chatId: chatId,
        description: description.trim(),
      );
    } finally {
      _applyingAction = false;
      notifyListeners();
    }
    await refresh();
  }

  Future<void> loadMore({bool initial = false}) async {
    if (_loading || _loadingMore || !_hasMore) {
      return;
    }
    if (initial) {
      _loading = true;
    } else {
      _loadingMore = true;
    }
    _lastError = null;
    notifyListeners();
    try {
      final page = await _repository.loadPage(
        chatId: chatId,
        offset: _members.length,
      );
      _description = page.description;
      _memberCount = page.memberCount;
      _isChannel = page.isChannel;
      _slowModeDelaySeconds = page.slowModeDelaySeconds;
      _supportsSlowMode = page.supportsSlowMode;
      _members = [..._members, ...page.members];
      _hasMore = page.hasMore;
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      _loadingMore = false;
      notifyListeners();
    }
  }
}
