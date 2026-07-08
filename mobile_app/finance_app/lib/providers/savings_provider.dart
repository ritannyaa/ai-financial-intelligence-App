import 'dart:async';

import 'package:flutter/material.dart';
import '../models/savings_model.dart';
import '../services/savings_service.dart';
import '../services/notification_service.dart';

class SavingsProvider extends ChangeNotifier {
  SavingsSummary? _summary;
  List<RoundUp> _history = [];
  bool _isLoading = false;
  bool _isProcessing = false;
  String? _errorMessage;

  SavingsSummary? get summary => _summary;
  List<RoundUp> get history => _history;
  bool get isLoading => _isLoading;
  bool get isProcessing => _isProcessing;
  String? get errorMessage => _errorMessage;
  bool get hasGoal => _summary?.hasGoal == true;

  Future<void> fetchAll() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        SavingsService.getSummary(),
        SavingsService.getHistory(limit: 30),
      ]);
      _summary = results[0] as SavingsSummary;
      _history = results[1] as List<RoundUp>;

      final total = _summary?.allTime.totalSaved;
      if (total != null) {
        // Fire-and-forget — a milestone check should never block the UI
        // or surface as a savings-load error if notifications fail.
        unawaited(NotificationService.checkSavingsMilestone(total));
      }
    } catch (e) {
      _errorMessage = e.toString();
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> createGoal({
    required String goalName,
    required double goalAmount,
    required int roundupLevel,
    String icon = '🎯',
    String? savingsUpiId,
    String savingsUpiName = 'My Savings',
  }) async {
    _isProcessing = true;
    notifyListeners();

    try {
      final success = await SavingsService.createGoal(
        goalName: goalName,
        goalAmount: goalAmount,
        roundupLevel: roundupLevel,
        icon: icon,
        savingsUpiId: savingsUpiId,
        savingsUpiName: savingsUpiName,
      );
      if (success) {
        // Process all existing transactions immediately
        await SavingsService.processAllTransactions();
        await fetchAll();
      }
      return success;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  Future<bool> updateGoal({
    String? goalName,
    double? goalAmount,
    int? roundupLevel,
    String? savingsUpiId,
    String? savingsUpiName,
  }) async {
    final success = await SavingsService.updateGoal(
      goalName: goalName,
      goalAmount: goalAmount,
      roundupLevel: roundupLevel,
      savingsUpiId: savingsUpiId,
      savingsUpiName: savingsUpiName,
    );
    if (success) await fetchAll();
    return success;
  }

  Future<double> sweepPending() async {
    final swept = await SavingsService.sweepPending();
    await fetchAll();
    return swept;
  }

  Future<bool> deleteGoal() async {
    final success = await SavingsService.deleteGoal();
    if (success) await fetchAll();
    return success;
  }

  Future<Map<String, dynamic>?> processAllTransactions() async {
    _isProcessing = true;
    notifyListeners();
    try {
      final result = await SavingsService.processAllTransactions();
      await fetchAll();
      return result;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }
}
