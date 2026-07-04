import 'package:flutter/material.dart';
class SubscriptionModel {
  final String id;
  final String merchant;
  final double estimatedAmount;
  final int occurrences;
  final String intervalType;
  final String? firstSeen;
  final String? lastSeen;
  final String? nextExpectedDate;
  final String? aiVerdict;
  final String? aiReasoning;
  final bool isCancelled;
  final String? cancelledAt;

  const SubscriptionModel({
    required this.id,
    required this.merchant,
    required this.estimatedAmount,
    required this.occurrences,
    required this.intervalType,
    this.firstSeen,
    this.lastSeen,
    this.nextExpectedDate,
    this.aiVerdict,
    this.aiReasoning,
    this.isCancelled = false,
    this.cancelledAt,
  });

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionModel(
      id: json['id']?.toString() ?? '',
      merchant: json['merchant']?.toString() ?? '',
      estimatedAmount: (json['estimated_amount'] as num?)?.toDouble() ?? 0,
      occurrences: (json['occurrences'] as num?)?.toInt() ?? 0,
      intervalType: json['interval_type']?.toString() ?? 'irregular',
      firstSeen: json['first_seen']?.toString(),
      lastSeen: json['last_seen']?.toString(),
      nextExpectedDate: json['next_expected_date']?.toString(),
      aiVerdict: json['ai_verdict']?.toString(),
      aiReasoning: json['ai_reasoning']?.toString(),
      isCancelled: json['is_cancelled'] == true,
      cancelledAt: json['cancelled_at']?.toString(),
    );
  }

  String get displayName =>
      merchant.isEmpty ? 'Unknown' : merchant[0].toUpperCase() + merchant.substring(1);

  IconData get icon {
    final m = merchant.toLowerCase();
    if (m.contains('netflix')) return Icons.movie_outlined;
    if (m.contains('spotify')) return Icons.music_note;
    if (m.contains('hotstar') || m.contains('prime')) return Icons.tv;
    if (m.contains('youtube')) return Icons.smart_display;
    if (m.contains('gym')) return Icons.fitness_center;
    if (m.contains('uber') || m.contains('ola')) return Icons.directions_car;
    if (m.contains('swiggy') || m.contains('zomato')) return Icons.restaurant;
    if (m.contains('amazon')) return Icons.local_shipping;
    if (m.contains('flipkart')) return Icons.shopping_bag;
    return Icons.autorenew;
  }

  double get monthlyEquivalent {
    switch (intervalType) {
      case 'weekly': return estimatedAmount * 4;
      case 'quarterly': return estimatedAmount / 3;
      case 'yearly': return estimatedAmount / 12;
      default: return estimatedAmount;
    }
  }
}

class SubscriptionSavings {
  final double monthlyActive;
  final double monthlyCancelled;
  final double annualActive;
  final double annualSavings;
  final int totalActive;
  final int totalCancelled;

  const SubscriptionSavings({
    this.monthlyActive = 0,
    this.monthlyCancelled = 0,
    this.annualActive = 0,
    this.annualSavings = 0,
    this.totalActive = 0,
    this.totalCancelled = 0,
  });

  factory SubscriptionSavings.fromJson(Map<String, dynamic> json) {
    return SubscriptionSavings(
      monthlyActive: (json['monthly_active'] as num?)?.toDouble() ?? 0,
      monthlyCancelled: (json['monthly_cancelled'] as num?)?.toDouble() ?? 0,
      annualActive: (json['annual_active'] as num?)?.toDouble() ?? 0,
      annualSavings: (json['annual_savings'] as num?)?.toDouble() ?? 0,
      totalActive: (json['total_active'] as num?)?.toInt() ?? 0,
      totalCancelled: (json['total_cancelled'] as num?)?.toInt() ?? 0,
    );
  }
}
