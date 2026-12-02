import 'package:flutter/material.dart';
import 'package:zenogram/features/auth/application/auth_controller.dart';
import 'package:zenogram/features/business/data/business_repository.dart';
import 'package:zenogram/features/business/domain/business_models.dart';

enum BusinessStatus {
  bootstrapping,
  signedOut,
  loading,
  ready,
  unavailable,
  error,
}

class BusinessController extends ChangeNotifier {
  BusinessController({
    required AuthController authController,
    required BusinessRepository repository,
  }) : _authController = authController,
       _repository = repository;

  factory BusinessController.instance() {
    return _instance ??= BusinessController(
      authController: AuthController.instance(),
      repository: TelegramBusinessRepository.instance(),
    );
  }

  static BusinessController? _instance;

  final AuthController _authController;
  final BusinessRepository _repository;

  BusinessStatus _status = BusinessStatus.bootstrapping;
  List<BusinessFeatureItem> _features = const [];
  List<BusinessChatLinkSummary> _chatLinks = const [];
  BusinessConnectedBotSummary? _connectedBot;
  String? _errorMessage;
  bool _busy = false;

  BusinessStatus get status => _status;
  List<BusinessFeatureItem> get features => _features;
  List<BusinessChatLinkSummary> get chatLinks => _chatLinks;
  BusinessConnectedBotSummary? get connectedBot => _connectedBot;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _busy;

  Future<void> refresh() async {
    switch (_authController.stage) {
      case ZenogramAuthStage.configurationMissing:
      case ZenogramAuthStage.unsupportedPlatform:
        _status = BusinessStatus.unavailable;
        _errorMessage = 'Business surfaces are not available on this build.';
        notifyListeners();
        return;
      case ZenogramAuthStage.bootstrapping:
        _status = BusinessStatus.bootstrapping;
        notifyListeners();
        return;
      case ZenogramAuthStage.loggedOut:
      case ZenogramAuthStage.awaitingPhoneNumber:
      case ZenogramAuthStage.awaitingCode:
      case ZenogramAuthStage.awaitingPassword:
        _status = BusinessStatus.signedOut;
        _features = const [];
        _chatLinks = const [];
        _connectedBot = null;
        _errorMessage = null;
        notifyListeners();
        return;
      case ZenogramAuthStage.authenticated:
        _status = BusinessStatus.loading;
        _errorMessage = null;
        notifyListeners();
        try {
          final overview = await _repository.loadOverview();
          _features = overview.features;
          _chatLinks = overview.chatLinks;
          _connectedBot = overview.connectedBot;
          _status = BusinessStatus.ready;
        } catch (error) {
          final message = error.toString();
          _errorMessage = message;
          _status =
              message.contains('BUSINESS') ||
                  message.contains('business') ||
                  message.contains('PREMIUM')
              ? BusinessStatus.unavailable
              : BusinessStatus.error;
        }
        notifyListeners();
        return;
    }
  }

  Future<void> createChatLink({
    required String title,
    required String draftText,
  }) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.createChatLink(title: title, draftText: draftText);
      await refresh();
    } catch (error) {
      _errorMessage = error.toString();
      notifyListeners();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> deleteChatLink(String link) async {
    if (_busy) {
      return;
    }
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.deleteChatLink(link);
      await refresh();
    } catch (error) {
      _errorMessage = error.toString();
      notifyListeners();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
