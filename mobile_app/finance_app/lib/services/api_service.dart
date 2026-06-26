import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import '../models/transaction_model.dart';
import '../models/health_score_model.dart';

class ApiService {
  // iOS Simulator — use localhost
  // Android Emulator — use 10.0.2.2
  static const String _baseUrl = 'http://localhost:8000';
  static const Duration _timeout = Duration(seconds: 30);

  static Future<Map<String, dynamic>> _get(String endpoint) async {
    try {
      final uri = Uri.parse('$_baseUrl$endpoint');
      final response = await http.get(uri).timeout(_timeout);

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Request failed: ${response.body}',
        );
      }
    } on SocketException {
      throw ApiException(
        statusCode: 0,
        message:
            'Cannot connect to server. Make sure the backend is running on port 8000.',
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(statusCode: 0, message: 'Unexpected error: $e');
    }
  }

  static Future<List<TransactionModel>> getTransactions({
    int limit = 100,
    String? source,
  }) async {
    String endpoint = '/transactions/?limit=$limit';
    if (source != null) endpoint += '&source=$source';
    final data = await _get(endpoint);
    final List<dynamic> list = data['transactions'] ?? [];
    return list.map((t) => TransactionModel.fromJson(t)).toList();
  }

  static Future<Map<String, dynamic>> predictCategory(
      String description) async {
    final encoded = Uri.encodeComponent(description);
    return await _get('/predict/category?description=$encoded');
  }

  static Future<Map<String, dynamic>> predictSpending(
      int currentMonth) async {
    return await _get('/predict/spending?current_month=$currentMonth');
  }

  static Future<Map<String, dynamic>> checkAnomaly(double amount) async {
    return await _get('/predict/anomaly?amount=$amount');
  }

  static Future<HealthScoreModel> getHealthScore({
    required double totalSpending,
    required double totalIncome,
  }) async {
    final data = await _get(
      '/insights/health-score?total_spending=$totalSpending&total_income=$totalIncome',
    );
    return HealthScoreModel.fromJson(data);
  }

  static Future<List<dynamic>> getSubscriptions() async {
    final data = await _get('/insights/subscriptions');
    return data['subscriptions'] ?? [];
  }

  static Future<Map<String, dynamic>> getSummary() async {
    return await _get('/insights/summary');
  }

  static Future<bool> checkHealth() async {
    try {
      await _get('/health');
      return true;
    } catch (_) {
      return false;
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException({required this.statusCode, required this.message});

  @override
  String toString() => 'ApiException($statusCode): $message';
}
