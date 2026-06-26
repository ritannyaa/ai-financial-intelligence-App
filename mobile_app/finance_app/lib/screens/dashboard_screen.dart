import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../providers/transaction_provider.dart';
import '../providers/insights_provider.dart';
import '../widgets/loading_widget.dart';
import '../widgets/error_widget.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              context.read<TransactionProvider>().refresh();
              context.read<InsightsProvider>().fetchAllInsights();
            },
          ),
        ],
      ),
      body: Consumer2<TransactionProvider, InsightsProvider>(
        builder: (context, txProvider, insightsProvider, _) {
          if (txProvider.isLoading) return const LoadingWidget();
          if (txProvider.hasError) {
            return AppErrorWidget(
              message: txProvider.errorMessage ?? AppStrings.error,
              onRetry: () => txProvider.refresh(),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              await txProvider.refresh();
              await insightsProvider.fetchAllInsights();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome back, Yahesh! 👋',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    AppStrings.appTagline,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  _buildSummaryCards(context, txProvider, insightsProvider),
                  const SizedBox(height: 24),
                  _buildRecentTransactions(context, txProvider),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummaryCards(
    BuildContext context,
    TransactionProvider txProvider,
    InsightsProvider insightsProvider,
  ) {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _SummaryCard(
          title: AppStrings.totalTransactions,
          value: '${txProvider.totalCount}',
          icon: Icons.receipt_long,
          color: AppColors.primary,
        ),
        _SummaryCard(
          title: AppStrings.financialHealth,
          value: insightsProvider.healthScore != null
              ? '${insightsProvider.healthScore!.score.toStringAsFixed(0)}/100'
              : '--',
          icon: Icons.favorite,
          color: AppColors.success,
        ),
        _SummaryCard(
          title: AppStrings.subscriptions,
          value: '${insightsProvider.subscriptions.length}',
          icon: Icons.repeat,
          color: AppColors.warning,
        ),
        _SummaryCard(
          title: AppStrings.thisMonth,
          value: 'March',
          icon: Icons.calendar_today,
          color: AppColors.info,
        ),
      ],
    );
  }

  Widget _buildRecentTransactions(
    BuildContext context,
    TransactionProvider txProvider,
  ) {
    final recent = txProvider.transactions.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recent Transactions',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        if (recent.isEmpty)
          const Center(child: Text(AppStrings.noTransactions))
        else
          Card(
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recent.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final t = recent[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary.withOpacity(0.1),
                    child: const Icon(Icons.shopping_bag,
                        color: AppColors.primary, size: 20),
                  ),
                  title: Text(
                    t.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(t.source.toUpperCase()),
                  trailing: Text(
                    t.formattedDate,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 28),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
