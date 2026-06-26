import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../providers/insights_provider.dart';
import '../widgets/loading_widget.dart';
import '../widgets/error_widget.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Insights'),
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
                message: 'Analyzing your finances...');
          }
          if (provider.hasError) {
            return AppErrorWidget(
              message: provider.errorMessage ?? AppStrings.error,
              onRetry: () => provider.fetchAllInsights(),
            );
          }

          return RefreshIndicator(
            onRefresh: () => provider.fetchAllInsights(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSubscriptionsSection(context, provider),
                  const SizedBox(height: 16),
                  _buildSummarySection(context, provider),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSubscriptionsSection(
      BuildContext context, InsightsProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Detected Subscriptions',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        if (provider.subscriptions.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.check_circle, color: AppColors.success),
              title: Text('No subscriptions detected'),
              subtitle: Text('Your spending looks clean!'),
            ),
          )
        else
          ...provider.subscriptions.map(
            (sub) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFFFF3E0),
                  child: const Icon(Icons.repeat,
                      color: AppColors.warning),
                ),
                title: Text(
                  sub['merchant']?.toString() ?? 'Unknown',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  '${sub['occurrences']} times • ${sub['interval_type'] ?? 'irregular'}',
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Subscription',
                    style: TextStyle(
                        color: AppColors.warning, fontSize: 11),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSummarySection(
      BuildContext context, InsightsProvider provider) {
    final summary = provider.summary;
    if (summary.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Data Summary',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _SummaryRow(
                  label: 'Total Transactions',
                  value: '${summary['total_transactions'] ?? 0}',
                ),
                const Divider(),
                _SummaryRow(
                  label: 'Processed',
                  value: '${summary['processed'] ?? 0}',
                ),
                const Divider(),
                _SummaryRow(
                  label: 'Pending Processing',
                  value: '${summary['unprocessed'] ?? 0}',
                ),
                if (summary['sources'] != null) ...[
                  const Divider(),
                  _SummaryRow(
                    label: 'Data Sources',
                    value: (summary['sources'] as Map)
                        .keys
                        .join(', ')
                        .toUpperCase(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: AppColors.textSecondary)),
          Text(value,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
