import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/savings_model.dart';

class SavingsService {
  static const String _baseUrl = 'http://localhost:8000';

  static String? get _token =>
      Supabase.instance.client.auth.currentSession?.accessToken;

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  static Future<SavingsSummary> getSummary() async {
    final response = await http.get(
      Uri.parse('$_baseUrl/savings/summary'),
      headers: _headers,
    );
    if (response.statusCode == 200) {
      return SavingsSummary.fromJson(jsonDecode(response.body));
    }
    throw Exception('Failed to get summary: ${response.body}');
  }

  static Future<bool> createGoal({
    required String goalName,
    required double goalAmount,
    required int roundupLevel,
    String icon = '🎯',
    String? targetDate,
    String? savingsUpiId,
    String savingsUpiName = 'My Savings',
  }) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/savings/goal'),
      headers: _headers,
      body: jsonEncode({
        'goal_name': goalName,
        'goal_amount': goalAmount,
        'roundup_level': roundupLevel,
        'icon': icon,
        if (targetDate != null) 'target_date': targetDate,
        'savings_upi_id': savingsUpiId,
        'savings_upi_name': savingsUpiName,
      }),
    );
    return response.statusCode == 200;
  }

  static Future<bool> updateGoal({
    String? goalName,
    double? goalAmount,
    int? roundupLevel,
    String? savingsUpiId,
    String? savingsUpiName,
  }) async {
    final response = await http.put(
      Uri.parse('$_baseUrl/savings/goal'),
      headers: _headers,
      body: jsonEncode({
        if (goalName != null) 'goal_name': goalName,
        if (goalAmount != null) 'goal_amount': goalAmount,
        if (roundupLevel != null) 'roundup_level': roundupLevel,
        if (savingsUpiId != null) 'savings_upi_id': savingsUpiId,
        if (savingsUpiName != null) 'savings_upi_name': savingsUpiName,
      }),
    );
    return response.statusCode == 200;
  }

  static Future<double> sweepPending() async {
    final response = await http.post(
      Uri.parse('$_baseUrl/savings/sweep'),
      headers: _headers,
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return (data['swept_amount'] as num?)?.toDouble() ?? 0;
    }
    throw Exception('Sweep failed: ${response.body}');
  }

  static Future<bool> deleteGoal() async {
    final response = await http.delete(
      Uri.parse('$_baseUrl/savings/goal'),
      headers: _headers,
    );
    return response.statusCode == 200;
  }

  static Future<Map<String, dynamic>> processAllTransactions() async {
    final response = await http.post(
      Uri.parse('$_baseUrl/savings/process-all'),
      headers: _headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    throw Exception('Process failed: ${response.body}');
  }

  static Future<List<RoundUp>> getHistory({int limit = 20}) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/savings/history?limit=$limit'),
      headers: _headers,
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final list = data['roundups'] as List<dynamic>;
      return list
          .map((r) => RoundUp.fromJson(r as Map<String, dynamic>))
          .toList();
    }
    throw Exception('History failed: ${response.body}');
  }
}
