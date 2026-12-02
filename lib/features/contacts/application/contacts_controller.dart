import 'package:flutter/foundation.dart';
import 'package:zenogram/features/contacts/data/contacts_repository.dart';
import 'package:zenogram/features/contacts/domain/contact_entry.dart';

class ContactsController extends ChangeNotifier {
  ContactsController({required ContactsRepository repository})
    : _repository = repository;

  final ContactsRepository _repository;

  List<ContactEntry> _entries = const [];
  String _query = '';
  bool _loading = false;
  bool _busy = false;
  String? _lastError;

  List<ContactEntry> get visibleEntries {
    if (_query.isEmpty) {
      return _entries;
    }
    final query = _query.toLowerCase();
    return _entries
        .where(
          (entry) =>
              entry.displayName.toLowerCase().contains(query) ||
              entry.phone.contains(query),
        )
        .toList(growable: false);
  }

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
    notifyListeners();
  }

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      _entries = await _repository.loadContacts();
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteContact(ContactEntry entry) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      await _repository.deleteContact(entry.userId);
      _entries = _entries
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
