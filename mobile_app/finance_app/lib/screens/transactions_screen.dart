import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../providers/transaction_provider.dart';
import '../models/transaction_model.dart';
import '../widgets/loading_widget.dart';
import '../widgets/error_widget.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.tabTransactions),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFilterSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                context.read<TransactionProvider>().refresh(),
          ),
        ],
      ),
      body: Consumer<TransactionProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const LoadingWidget(message: 'Loading transactions...');
          }
          if (provider.hasError) {
            return AppErrorWidget(
              message: provider.errorMessage ?? AppStrings.error,
              onRetry: () => provider.refresh(),
            );
          }
          if (!provider.hasData) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long,
                      size: 64, color: AppColors.textHint),
                  SizedBox(height: 16),
                  Text(
                    AppStrings.noTransactions,
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 16),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: provider.refresh,
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: provider.transactions.length,
              itemBuilder: (context, index) {
                return _TransactionCard(
                    transaction: provider.transactions[index]);
              },
            ),
          );
        },
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Filter by Source',
              style:
                  TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.all_inclusive,
                color: AppColors.primary),
            title: const Text('All Sources'),
            onTap: () {
              context.read<TransactionProvider>().fetchTransactions();
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            leading:
                const Icon(Icons.file_copy, color: AppColors.info),
            title: const Text('CSV Import'),
            onTap: () {
              context
                  .read<TransactionProvider>()
                  .fetchTransactions(source: 'csv');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            leading:
                const Icon(Icons.sms, color: AppColors.success),
            title: const Text('SMS'),
            onTap: () {
              context
                  .read<TransactionProvider>()
                  .fetchTransactions(source: 'sms');
              Navigator.pop(ctx);
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _TransactionCard extends StatelessWidget {
  final TransactionModel transaction;

  const _TransactionCard({required this.transaction});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withOpacity(0.1),
          child: Text(
            transaction.displayName.isNotEmpty
                ? transaction.displayName[0].toUpperCase()
                : '?',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ),
        title: Text(
          transaction.displayName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Row(
          children: [
            Icon(
              Icons.circle,
              size: 8,
              color: transaction.source == 'csv'
                  ? AppColors.info
                  : AppColors.success,
            ),
            const SizedBox(width: 4),
            Text(
              transaction.source.toUpperCase(),
              style: const TextStyle(
                  fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              transaction.formattedDate,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            if (transaction.processed)
              const Icon(Icons.check_circle,
                  color: AppColors.success, size: 16),
          ],
        ),
      ),
    );
  }
}
