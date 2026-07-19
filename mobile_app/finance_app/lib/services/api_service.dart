import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/transaction_model.dart';
import '../models/health_score_model.dart';
import '../models/monthly_summary_model.dart';

class ApiService {
  // iOS Simulator — use localhost
  // Android Emulator — use 10.0.2.2
  static const String _baseUrl = 'http://localhost:8000';
  static const Duration _timeout = Duration(seconds: 30);

  static String? get _token =>
      Supabase.instance.client.auth.currentSession?.accessToken;

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  static Future<Map<String, dynamic>> _get(String endpoint) async {
    try {
      final uri = Uri.parse('$_baseUrl$endpoint');
      final response = await http.get(uri, headers: _headers).timeout(_timeout);

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Request failed: ${response.body}',
        );
      }
    } on SocketException {
      throw const ApiException(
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

  /// The backend derives real spending/income from the user's own data
  /// by default. [totalSpending]/[totalIncome] are only for overriding
  /// that (e.g. a future "what-if" simulator) — omit them normally.
  static Future<HealthScoreModel> getHealthScore({
    double? totalSpending,
    double? totalIncome,
  }) async {
    final params = <String>[];
    if (totalSpending != null) params.add('total_spending=$totalSpending');
    if (totalIncome != null) params.add('total_income=$totalIncome');
    final query = params.isEmpty ? '' : '?${params.join('&')}';

    final data = await _get('/insights/health-score$query');
    return HealthScoreModel.fromJson(data);
  }

  static Future<List<dynamic>> getSubscriptions() async {
    final data = await _get('/insights/subscriptions');
    return data['subscriptions'] ?? [];
  }

  static Future<Map<String, dynamic>> getSummary() async {
    return await _get('/insights/summary');
  }

  static Future<MonthlySummaryModel> getMonthlySummary() async {
    final data = await _get('/transactions/summary/monthly');
    return MonthlySummaryModel.fromJson(data);
  }

  static Future<bool> checkHealth() async {
    try {
      await _get('/health');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Uploads a bank statement file (CSV or PDF) for bulk transaction import.
  static Future<Map<String, dynamic>> _importFile({
    required List<int> bytes,
    required String filename,
    required String endpoint,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl$endpoint');
      final request = http.MultipartRequest('POST', uri);
      if (_token != null) {
        request.headers['Authorization'] = 'Bearer $_token';
      }
      request.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );

      final streamed =
          await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }

      String detail = response.body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['detail'] != null) {
          detail = decoded['detail'].toString();
        }
      } catch (_) {
        // Body wasn't JSON — fall back to the raw text above.
      }
      throw ApiException(statusCode: response.statusCode, message: detail);
    } on SocketException {
      throw const ApiException(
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

  static Future<Map<String, dynamic>> importCsv(
          List<int> bytes, String filename) =>
      _importFile(bytes: bytes, filename: filename, endpoint: '/imports/csv');

  static Future<Map<String, dynamic>> importPdf(
          List<int> bytes, String filename) =>
      _importFile(bytes: bytes, filename: filename, endpoint: '/imports/pdf');

  /// Deletes transactions for the current user. Pass [source] to only
  /// delete transactions from that source (csv/pdf/sms/receipt_scan);
  /// omit it to delete everything.
  static Future<int> deleteTransactions({String? source}) async {
    try {
      var endpoint = '/transactions/';
      if (source != null) endpoint += '?source=$source';
      final uri = Uri.parse('$_baseUrl$endpoint');
      final response =
          await http.delete(uri, headers: _headers).timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['deleted'] as int? ?? 0;
      }

      String detail = response.body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['detail'] != null) {
          detail = decoded['detail'].toString();
        }
      } catch (_) {}
      throw ApiException(statusCode: response.statusCode, message: detail);
    } on SocketException {
      throw const ApiException(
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

  /// Permanently deletes the current user's account and every row of
  /// their data on the backend (transactions, budgets, subscriptions,
  /// savings goals, etc.), then the Supabase Auth user itself. Cannot
  /// be undone — the caller is responsible for confirming with the
  /// user and signing them out locally afterward.
  static Future<void> deleteAccount() async {
    try {
      final uri = Uri.parse('$_baseUrl/auth/account');
      final response =
          await http.delete(uri, headers: _headers).timeout(_timeout);

      if (response.statusCode == 200) return;

      String detail = response.body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['detail'] != null) {
          detail = decoded['detail'].toString();
        }
      } catch (_) {}
      throw ApiException(statusCode: response.statusCode, message: detail);
    } on SocketException {
      throw const ApiException(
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

  /// Parses a single bank/UPI SMS alert (e.g. from a notification) into a
  /// transaction — same idea as CSV/PDF import, just for one message.
  static Future<Map<String, dynamic>> importSms(String text) async {
    try {
      final uri = Uri.parse('$_baseUrl/imports/sms');
      final response = await http
          .post(uri, headers: _headers, body: jsonEncode({'text': text}))
          .timeout(_timeout);

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }

      String detail = response.body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['detail'] != null) {
          detail = decoded['detail'].toString();
        }
      } catch (_) {
        // Body wasn't JSON — fall back to the raw text above.
      }
      throw ApiException(statusCode: response.statusCode, message: detail);
    } on SocketException {
      throw const ApiException(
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
}

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException({required this.statusCode, required this.message});

  @override
  String toString() => 'ApiException($statusCode): $message';
}
