import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../providers/budget_provider.dart';
import '../providers/subscription_provider.dart';
import '../models/budget_model.dart';
import '../models/subscription_model.dart';
import '../services/notification_service.dart';
import 'budget_setup_screen.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<BudgetProvider>().fetchStatus();
      context.read<SubscriptionProvider>().fetchAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text(
          'Budget & Subscriptions',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.textPrimary),
            onPressed: () {
              context.read<BudgetProvider>().fetchStatus();
              context.read<SubscriptionProvider>().fetchAll();
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ============ BUDGET SECTION ============
            Consumer<BudgetProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: CircularProgressIndicator(color: AppColors.primary),
                    ),
                  );
                }

                if (!provider.hasBudget) {
                  return _BudgetEmptyState();
                }

                return _BudgetSection(status: provider.status!);
              },
            ),
            
            const SizedBox(height: 32),
            
            // ============ DIVIDER ============
            Container(
              height: 1,
              color: AppColors.divider,
            ),
            
            const SizedBox(height: 32),
            
            // ============ SUBSCRIPTIONS SECTION ============
            _SectionHeader(
              title: 'Subscription Killer',
              subtitle: 'AI-powered recurring payment manager',
            ),
            const SizedBox(height: 16),
            
            Consumer<SubscriptionProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: CircularProgressIndicator(color: AppColors.primary),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SavingsCard(savings: provider.savings),
                    const SizedBox(height: 16),
                    if (provider.activeSubscriptions.isEmpty &&
                        provider.cancelledSubscriptions.isEmpty)
                      _SubscriptionEmptyState(
                        onDetect: () => provider.detectSubscriptions(),
                        isDetecting: provider.isDetecting,
                      )
                    else
                      _SubscriptionsList(provider: provider),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ============ BUDGET WIDGETS ============

class _BudgetEmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.auto_awesome,
                color: Colors.white, size: 40),
          ),
          const SizedBox(height: 16),
          const Text(
            'Set Your Monthly Budget',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'AI will suggest a personalized budget based on your profile',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BudgetSetupScreen()),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Generate AI Budget',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetSection extends StatelessWidget {
  final BudgetStatus status;

  const _BudgetSection({required this.status});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${status.monthName} ${status.year}',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BudgetSetupScreen()),
              ),
              icon: const Icon(Icons.edit, size: 16, color: AppColors.primary),
              label: const Text('Edit',
                  style: TextStyle(color: AppColors.primary)),
            ),
          ],
        ),
        Text(
          'Day ${status.currentDay} of ${status.daysInMonth} • ${status.daysLeft} days left',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        if (status.total != null) _TotalBudgetCard(total: status.total!),
        const SizedBox(height: 16),
        const Text(
          'Categories',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ...status.categories.map((cat) => _CategoryBudgetCard(category: cat)),
      ],
    );
  }
}

class _TotalBudgetCard extends StatelessWidget {
  IconData _statusIcon(String status) {
    switch (status) {
      case 'over_budget': return Icons.warning_amber_rounded;
      case 'warning': return Icons.trending_up;
      case 'on_track': return Icons.check_circle_outline;
      case 'under_spending': return Icons.eco;
      case 'good': return Icons.check_circle_outline;
      default: return Icons.help_outline;
    }
  }

  final CategoryBudget total;

  const _TotalBudgetCard({required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'TOTAL BUDGET',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₹${total.spent.toStringAsFixed(0)}',
                style: const TextStyle(
                  color: AppColors.textOnPrimary,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  ' / ₹${total.monthlyLimit.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: AppColors.textOnPrimary.withOpacity(0.7),
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (total.percentageUsed / 100).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: Colors.white.withOpacity(0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(_statusIcon(total.status), size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    total.statusMessage,
                    style: const TextStyle(
                      color: AppColors.textOnPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Text(
                'Safe: ₹${total.dailySafeLimit.toStringAsFixed(0)}/day',
                style: const TextStyle(
                  color: AppColors.textOnPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryBudgetCard extends StatelessWidget {
  final CategoryBudget category;

  const _CategoryBudgetCard({required this.category});

  IconData get _icon {
    switch (category.category.toLowerCase()) {
      case 'food': return Icons.restaurant;
      case 'transport': return Icons.directions_car;
      case 'shopping': return Icons.shopping_bag;
      case 'entertainment': return Icons.movie_outlined;
      case 'health': return Icons.medical_services;
      case 'education': return Icons.school;
      case 'other': return Icons.inventory_2;
      default: return Icons.savings;
    }
  }

  Color get _progressColor {
    if (category.status == 'over_budget') return AppColors.error;
    if (category.status == 'warning') return AppColors.warning;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final categoryName = category.category[0].toUpperCase() +
        category.category.substring(1);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_icon, size: 20, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  categoryName,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '₹${category.spent.toStringAsFixed(0)}/${category.monthlyLimit.toStringAsFixed(0)}',
                style: TextStyle(
                  color: _progressColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (category.percentageUsed / 100).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppColors.elevated,
              valueColor: AlwaysStoppedAnimation<Color>(_progressColor),
            ),
          ),
        ],
      ),
    );
  }
}

// ============ SUBSCRIPTION WIDGETS ============

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Builder(
          builder: (context) => PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppColors.textPrimary),
            color: AppColors.surface,
            onSelected: (value) async {
              if (value == 'test') {
                await NotificationService.showTestNotification();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Test notification sent'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              } else if (value == 'reminders') {
                final provider = context.read<SubscriptionProvider>();
                await provider.fetchAll();
                final count = await NotificationService.sendAllPendingReminders(
                  provider.activeSubscriptions,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(count > 0
                          ? '📩 Sent $count reminders'
                          : 'No subscriptions due in next 7 days'),
                      backgroundColor: AppColors.primary,
                    ),
                  );
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'test',
                child: Row(
                  children: [
                    Icon(Icons.notifications_active,
                        color: AppColors.primary, size: 18),
                    SizedBox(width: 12),
                    Text('Test Notification',
                        style: TextStyle(color: AppColors.textPrimary)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'reminders',
                child: Row(
                  children: [
                    Icon(Icons.schedule,
                        color: AppColors.warning, size: 18),
                    SizedBox(width: 12),
                    Text('Send Reminders',
                        style: TextStyle(color: AppColors.textPrimary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SavingsCard extends StatelessWidget {
  final SubscriptionSavings savings;

  const _SavingsCard({required this.savings});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MONTHLY SUBSCRIPTIONS',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '₹${savings.monthlyActive.toStringAsFixed(0)}',
            style: const TextStyle(
              color: AppColors.textOnPrimary,
              fontSize: 36,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _Stat(label: 'Active', value: '${savings.totalActive}')),
              Expanded(child: _Stat(label: 'Cancelled', value: '${savings.totalCancelled}')),
              Expanded(child: _Stat(label: 'Saved/year', value: '₹${savings.annualSavings.toStringAsFixed(0)}')),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textOnPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: AppColors.textOnPrimary.withOpacity(0.7),
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _SubscriptionEmptyState extends StatelessWidget {
  final VoidCallback onDetect;
  final bool isDetecting;

  const _SubscriptionEmptyState({required this.onDetect, required this.isDetecting});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(Icons.refresh, color: AppColors.primary, size: 40),
          const SizedBox(height: 12),
          const Text(
            'No subscriptions detected',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Scan your transactions to find recurring payments',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isDetecting ? null : onDetect,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: isDetecting
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: AppColors.textOnPrimary, strokeWidth: 2))
                  : const Icon(Icons.search, size: 18),
              label: Text(isDetecting ? 'Scanning...' : 'Detect Subscriptions'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionsList extends StatelessWidget {
  final SubscriptionProvider provider;

  const _SubscriptionsList({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Active Subscriptions',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton.icon(
              onPressed: provider.isDetecting
                  ? null
                  : () => provider.detectSubscriptions(),
              icon: Icon(
                provider.isDetecting ? Icons.hourglass_empty : Icons.refresh,
                color: AppColors.primary,
                size: 14,
              ),
              label: const Text('Rescan',
                  style: TextStyle(color: AppColors.primary, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...provider.activeSubscriptions.map(
          (sub) => _SubscriptionCard(subscription: sub, provider: provider),
        ),
        if (provider.cancelledSubscriptions.isNotEmpty) ...[
          const SizedBox(height: 16),
          GestureDetector(
            onTap: provider.toggleShowCancelled,
            child: Row(
              children: [
                Text(
                  'Cancelled (${provider.cancelledSubscriptions.length})',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  provider.showCancelled
                      ? Icons.expand_less
                      : Icons.expand_more,
                  color: AppColors.textPrimary,
                ),
              ],
            ),
          ),
          if (provider.showCancelled) ...[
            const SizedBox(height: 8),
            ...provider.cancelledSubscriptions.map(
              (sub) =>
                  _SubscriptionCard(subscription: sub, provider: provider),
            ),
          ],
        ],
      ],
    );
  }
}

class _SubscriptionCard extends StatefulWidget {
  final SubscriptionModel subscription;
  final SubscriptionProvider provider;

  const _SubscriptionCard({
    required this.subscription,
    required this.provider,
  });

  @override
  State<_SubscriptionCard> createState() => _SubscriptionCardState();
}

class _SubscriptionCardState extends State<_SubscriptionCard> {
  bool _loadingVerdict = false;

  Color get _verdictColor {
    switch (widget.subscription.aiVerdict) {
      case 'keep': return AppColors.success;
      case 'review': return AppColors.warning;
      case 'cancel': return AppColors.error;
      default: return AppColors.textSecondary;
    }
  }

  String get _verdictLabel {
    switch (widget.subscription.aiVerdict) {
      case 'keep': return 'Keep';
      case 'review': return 'Review';
      case 'cancel': return 'Cancel';
      default: return 'AI Verdict';
    }
  }

  Future<void> _getVerdict() async {
    setState(() => _loadingVerdict = true);
    await widget.provider.getAIVerdict(widget.subscription.id);
    if (mounted) setState(() => _loadingVerdict = false);
  }

  Future<void> _cancelSubscription() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Cancel ${widget.subscription.displayName}?',
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: const Text(
          'Mark as cancelled. You can restore it later.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Cancel',
                style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await widget.provider.cancelSubscription(widget.subscription.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cancelled ${widget.subscription.displayName}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = widget.subscription;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: sub.isCancelled
            ? Border.all(color: AppColors.error.withOpacity(0.3))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(sub.icon, size: 24, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sub.displayName,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        decoration: sub.isCancelled ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    Text(
                      '₹${sub.estimatedAmount.toStringAsFixed(0)} · ${sub.intervalType}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '₹${sub.monthlyEquivalent.toStringAsFixed(0)}/mo',
                style: TextStyle(
                  color: sub.isCancelled ? AppColors.textSecondary : AppColors.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (sub.aiReasoning != null && sub.aiReasoning!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _verdictColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: _verdictColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _verdictLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      sub.aiReasoning!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (!sub.isCancelled && sub.aiVerdict == null)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _loadingVerdict ? null : _getVerdict,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: _loadingVerdict
                        ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2))
                        : const Icon(Icons.auto_awesome, size: 14),
                    label: Text(_loadingVerdict ? 'Thinking...' : 'AI Verdict',
                        style: const TextStyle(fontSize: 12)),
                  ),
                ),
              if (sub.aiVerdict != null && !sub.isCancelled) const SizedBox(width: 0),
              if (!sub.isCancelled)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _cancelSubscription,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error.withOpacity(0.15),
                      foregroundColor: AppColors.error,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.cancel_outlined, size: 14),
                    label: const Text('Cancel', style: TextStyle(fontSize: 12)),
                  ),
                )
              else
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => widget.provider.restoreSubscription(sub.id),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success.withOpacity(0.15),
                      foregroundColor: AppColors.success,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.restore, size: 14),
                    label: const Text('Restore', style: TextStyle(fontSize: 12)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
