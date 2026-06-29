import 'package:flutter/material.dart';
import '../models/subscription_model.dart';
import '../services/subscription_service.dart';

enum SubLoadState { initial, loading, loaded, error }

class SubscriptionProvider extends ChangeNotifier {
  List<SubscriptionModel> _subscriptions = [];
  SubscriptionSavings _savings = const SubscriptionSavings();
  SubLoadState _state = SubLoadState.initial;
  String? _errorMessage;
  bool _detecting = false;
  bool _showCancelled = false;

  List<SubscriptionModel> get subscriptions => _subscriptions;
  SubscriptionSavings get savings => _savings;
  SubLoadState get state => _state;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _state == SubLoadState.loading;
  bool get isDetecting => _detecting;
  bool get showCancelled => _showCancelled;

  List<SubscriptionModel> get activeSubscriptions =>
      _subscriptions.where((s) => !s.isCancelled).toList();

  List<SubscriptionModel> get cancelledSubscriptions =>
      _subscriptions.where((s) => s.isCancelled).toList();

  void toggleShowCancelled() {
    _showCancelled = !_showCancelled;
    notifyListeners();
  }

  Future<void> fetchAll() async {
    _state = SubLoadState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        SubscriptionService.listSubscriptions(includeCancelled: true),
        SubscriptionService.getSavings(),
      ]);
      _subscriptions = results[0] as List<SubscriptionModel>;
      _savings = results[1] as SubscriptionSavings;
      _state = SubLoadState.loaded;
    } catch (e) {
      _errorMessage = e.toString();
      _state = SubLoadState.error;
    }
    notifyListeners();
  }

  Future<void> detectSubscriptions() async {
    _detecting = true;
    notifyListeners();
    try {
      await SubscriptionService.detectSubscriptions();
      await fetchAll();
    } catch (e) {
      _errorMessage = e.toString();
    }
    _detecting = false;
    notifyListeners();
  }

  Future<bool> cancelSubscription(String id) async {
    final success = await SubscriptionService.cancelSubscription(id);
    if (success) await fetchAll();
    return success;
  }

  Future<bool> restoreSubscription(String id) async {
    final success = await SubscriptionService.restoreSubscription(id);
    if (success) await fetchAll();
    return success;
  }

  Future<Map<String, dynamic>?> getAIVerdict(String id) async {
    final result = await SubscriptionService.getAIVerdict(id);
    if (result != null) await fetchAll();
    return result;
  }
}
