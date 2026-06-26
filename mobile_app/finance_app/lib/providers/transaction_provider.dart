import 'package:flutter/material.dart';
import '../models/transaction_model.dart';
import '../services/api_service.dart';

enum TransactionLoadState { initial, loading, loaded, error }

class TransactionProvider extends ChangeNotifier {
  List<TransactionModel> _transactions = [];
  TransactionLoadState _state = TransactionLoadState.initial;
  String? _errorMessage;
  String? _selectedSource;

  List<TransactionModel> get transactions => _transactions;
  TransactionLoadState get state => _state;
  String? get errorMessage => _errorMessage;
  String? get selectedSource => _selectedSource;
  bool get isLoading => _state == TransactionLoadState.loading;
  bool get hasError => _state == TransactionLoadState.error;
  bool get hasData => _transactions.isNotEmpty;
  int get totalCount => _transactions.length;

  Future<void> fetchTransactions({String? source}) async {
    _state = TransactionLoadState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _transactions = await ApiService.getTransactions(source: source);
      _selectedSource = source;
      _state = TransactionLoadState.loaded;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _state = TransactionLoadState.error;
    } catch (e) {
      _errorMessage = 'Failed to load transactions: $e';
      _state = TransactionLoadState.error;
    }

    notifyListeners();
  }

  Future<void> refresh() async {
    await fetchTransactions(source: _selectedSource);
  }

  void clearError() {
    _errorMessage = null;
    _state = TransactionLoadState.initial;
    notifyListeners();
  }
}
