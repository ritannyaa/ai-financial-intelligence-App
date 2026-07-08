import 'package:flutter/material.dart';
class SavingsGoal {
  final String id;
  final String name;
  final String icon;
  final double target;
  final double current;
  final double remaining;
  final double progressPercent;
  final int roundupLevel;
  final String? targetDate;
  final int? estimatedMonthsToComplete;
  final String? savingsUpiId;
  final String savingsUpiName;

  const SavingsGoal({
    required this.id,
    required this.name,
    required this.icon,
    required this.target,
    required this.current,
    required this.remaining,
    required this.progressPercent,
    required this.roundupLevel,
    this.targetDate,
    this.estimatedMonthsToComplete,
    this.savingsUpiId,
    this.savingsUpiName = 'My Savings',
  });

  factory SavingsGoal.fromJson(Map<String, dynamic> json) {
    return SavingsGoal(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'My Goal',
      icon: json['icon']?.toString() ?? '🎯',
      target: (json['target'] as num?)?.toDouble() ?? 0,
      current: (json['current'] as num?)?.toDouble() ?? 0,
      remaining: (json['remaining'] as num?)?.toDouble() ?? 0,
      progressPercent: (json['progress_percent'] as num?)?.toDouble() ?? 0,
      roundupLevel: (json['roundup_level'] as num?)?.toInt() ?? 10,
      targetDate: json['target_date']?.toString(),
      estimatedMonthsToComplete: (json['estimated_months_to_complete'] as num?)?.toInt(),
      savingsUpiId: json['savings_upi_id']?.toString(),
      savingsUpiName: json['savings_upi_name']?.toString() ?? 'My Savings',
    );
  }
}

class SavingsPeriodStats {
  final double totalSaved;
  final int roundupCount;
  final double avgPerRoundup;

  const SavingsPeriodStats({
    required this.totalSaved,
    required this.roundupCount,
    this.avgPerRoundup = 0,
  });

  factory SavingsPeriodStats.fromJson(Map<String, dynamic> json) {
    return SavingsPeriodStats(
      totalSaved: (json['total_saved'] as num?)?.toDouble() ?? 0,
      roundupCount: (json['roundup_count'] as num?)?.toInt() ?? 0,
      avgPerRoundup: (json['avg_per_roundup'] as num?)?.toDouble() ?? 0,
    );
  }
}

class SavingsSummary {
  final bool hasGoal;
  final SavingsGoal? goal;
  final SavingsPeriodStats thisMonth;
  final SavingsPeriodStats allTime;
  final double pendingTransfer;
  final double alreadyTransferred;

  const SavingsSummary({
    required this.hasGoal,
    this.goal,
    this.thisMonth = const SavingsPeriodStats(totalSaved: 0, roundupCount: 0),
    this.allTime = const SavingsPeriodStats(totalSaved: 0, roundupCount: 0),
    this.pendingTransfer = 0,
    this.alreadyTransferred = 0,
  });

  factory SavingsSummary.fromJson(Map<String, dynamic> json) {
    return SavingsSummary(
      hasGoal: json['has_goal'] == true,
      goal: json['goal'] != null
          ? SavingsGoal.fromJson(json['goal'] as Map<String, dynamic>)
          : null,
      thisMonth: json['this_month'] != null
          ? SavingsPeriodStats.fromJson(json['this_month'] as Map<String, dynamic>)
          : const SavingsPeriodStats(totalSaved: 0, roundupCount: 0),
      allTime: json['all_time'] != null
          ? SavingsPeriodStats.fromJson(json['all_time'] as Map<String, dynamic>)
          : const SavingsPeriodStats(totalSaved: 0, roundupCount: 0),
      pendingTransfer: (json['pending_transfer'] as num?)?.toDouble() ?? 0,
      alreadyTransferred: (json['already_transferred'] as num?)?.toDouble() ?? 0,
    );
  }
}

class RoundUp {
  final String id;
  final double originalAmount;
  final double roundedAmount;
  final double roundupSaved;
  final String? merchant;
  final String createdAt;

  const RoundUp({
    required this.id,
    required this.originalAmount,
    required this.roundedAmount,
    required this.roundupSaved,
    this.merchant,
    required this.createdAt,
  });

  factory RoundUp.fromJson(Map<String, dynamic> json) {
    return RoundUp(
      id: json['id']?.toString() ?? '',
      originalAmount: (json['original_amount'] as num?)?.toDouble() ?? 0,
      roundedAmount: (json['rounded_amount'] as num?)?.toDouble() ?? 0,
      roundupSaved: (json['roundup_saved'] as num?)?.toDouble() ?? 0,
      merchant: json['merchant']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  String get displayMerchant {
    if (merchant == null || merchant!.isEmpty) return 'Purchase';
    return merchant![0].toUpperCase() + merchant!.substring(1);
  }

  IconData get icon {
    final m = (merchant ?? '').toLowerCase();
    if (m.contains('netflix')) return Icons.movie_outlined;
    if (m.contains('spotify')) return Icons.music_note;
    if (m.contains('hotstar')) return Icons.tv;
    if (m.contains('gym')) return Icons.fitness_center;
    if (m.contains('uber') || m.contains('ola')) return Icons.directions_car;
    if (m.contains('coffee') || m.contains('starbucks')) return Icons.local_cafe;
    if (m.contains('food') || m.contains('swiggy') || m.contains('zomato')) return Icons.restaurant;
    if (m.contains('amazon') || m.contains('flipkart')) return Icons.shopping_bag;
    return Icons.credit_card;
  }
}
