import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../providers/insights_provider.dart';
import '../widgets/loading_widget.dart';
import '../widgets/error_widget.dart';

class HealthScoreScreen extends StatelessWidget {
  const HealthScoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.financialHealth),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                context.read<InsightsProvider>().fetchAllInsights(),
          ),
        ],
      ),
      body: Consumer<InsightsProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const LoadingWidget(
                message: 'Calculating health score...');
          }
          if (provider.hasError) {
            return AppErrorWidget(
              message: provider.errorMessage ?? AppStrings.error,
              onRetry: () => provider.fetchAllInsights(),
            );
          }
          if (provider.healthScore == null) {
            return const Center(child: Text(AppStrings.noData));
          }

          final health = provider.healthScore!;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const SizedBox(height: 16),
                _ScoreCircle(
                    score: health.score, emoji: health.emoji),
                const SizedBox(height: 16),
                Text(
                  health.label,
                  style:
                      Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: _getScoreColor(health.score),
                          ),
                ),
                const SizedBox(height: 8),
                Text(
                  health.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 16),
                ),
                const SizedBox(height: 24),
                _BreakdownCard(breakdown: health.breakdown),
                const SizedBox(height: 16),
                _TipsCard(tips: health.improvementTips),
                const SizedBox(height: 16),
                _SubscriptionSummaryCard(
                    count: health.subscriptionsFound),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 80) return AppColors.success;
    if (score >= 60) return AppColors.primary;
    if (score >= 40) return AppColors.warning;
    return AppColors.error;
  }
}

class _ScoreCircle extends StatelessWidget {
  final double score;
  final String emoji;

  const _ScoreCircle({required this.score, required this.emoji});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      height: 180,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary, width: 8),
        color: AppColors.primary.withOpacity(0.05),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 32)),
          Text(
            score.toStringAsFixed(0),
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
          const Text('/100',
              style: TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  final Map<String, dynamic> breakdown;

  const _BreakdownCard({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Score Breakdown',
              style: TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            ...breakdown.entries.map((entry) {
              final value = (entry.value as num).toDouble();
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _formatKey(entry.key),
                          style: const TextStyle(
                              color: AppColors.textSecondary),
                        ),
                        Text(
                          '${value.toStringAsFixed(1)}%',
                          style: const TextStyle(
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (value / 100).clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          value >= 70
                              ? AppColors.success
                              : value >= 40
                                  ? AppColors.warning
                                  : AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  String _formatKey(String key) {
    return key
        .replaceAll('_', ' ')
        .split(' ')
        .map((w) =>
            w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
        .join(' ');
  }
}

class _TipsCard extends StatelessWidget {
  final List<String> tips;

  const _TipsCard({required this.tips});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Improvement Tips',
              style: TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            ...tips.map(
              (tip) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(tip,
                    style: const TextStyle(fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubscriptionSummaryCard extends StatelessWidget {
  final int count;

  const _SubscriptionSummaryCard({required this.count});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading:
            const Icon(Icons.repeat, color: AppColors.warning),
        title: const Text(
          'Active Subscriptions',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        trailing: Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.warning.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count found',
            style: const TextStyle(
              color: AppColors.warning,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
