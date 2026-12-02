import 'package:flutter/foundation.dart';
import 'package:zenogram/features/folders/data/chat_folder_repository.dart';
import 'package:zenogram/features/folders/data/telegram_chat_folder_repository.dart';
import 'package:zenogram/features/folders/domain/chat_folder_draft.dart';

/// Edit state for one folder editor session.
class FolderEditorController extends ChangeNotifier {
  FolderEditorController({
    required ChatFolderRepository repository,
    this.folderId,
  }) : _repository = repository;

  factory FolderEditorController.forFolder(int? folderId) {
    return FolderEditorController(
      repository: TelegramChatFolderRepository.instance(),
      folderId: folderId,
    );
  }

  final ChatFolderRepository _repository;
  final int? folderId;

  ChatFolderDraft _draft = ChatFolderDraft.blank();
  Map<String, dynamic>? _existing;
  bool _loading = false;
  bool _busy = false;
  String? _lastError;

  ChatFolderDraft get draft => _draft;
  bool get isLoading => _loading;
  bool get isBusy => _busy;
  String? get lastError => _lastError;
  bool get isEditing => folderId != null;

  Future<void> load() async {
    final id = folderId;
    if (id == null) {
      return;
    }
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _existing = await _repository.loadFolder(id);
      _draft = ChatFolderDraft.fromJson(_existing);
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void updateDraft(ChatFolderDraft draft) {
    _draft = draft;
    notifyListeners();
  }

  Future<bool> save() async {
    if (_busy) {
      return false;
    }
    final validationError = validateFolderTitle(_draft.title);
    if (validationError != null) {
      _lastError = validationError;
      notifyListeners();
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      final id = folderId;
      if (id == null) {
        await _repository.createFolder(_draft);
      } else {
        await _repository.updateFolder(
          folderId: id,
          draft: _draft,
          existing: _existing,
        );
      }
      return true;
    } catch (error) {
      _lastError = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> delete() async {
    final id = folderId;
    if (_busy || id == null) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.deleteFolder(id);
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
