import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../providers/subscription_provider.dart';
import '../models/subscription_model.dart';
import '../services/notification_service.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SubscriptionProvider>().fetchAll();
    });
  }

  Future<void> _sendReminders() async {
    final provider = context.read<SubscriptionProvider>();
    
    // Force fresh fetch first
    await provider.fetchAll();
    
    debugPrint('🧪 After fetch: ${provider.subscriptions.length} total, ${provider.activeSubscriptions.length} active');
    
    final count = await NotificationService.sendAllPendingReminders(
      provider.activeSubscriptions,
    );
    
    if (mounted) {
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

  Future<void> _testNotification() async {
    await NotificationService.showTestNotification();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 Test notification sent!'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text(
          'Insights',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.notifications_outlined,
                color: AppColors.textPrimary),
            color: AppColors.surface,
            onSelected: (value) async {
              if (value == 'test') {
                await _testNotification();
              } else if (value == 'reminders') {
                await _sendReminders();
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
                    Text('Check for Reminders',
                        style: TextStyle(color: AppColors.textPrimary)),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.textPrimary),
            onPressed: () => context.read<SubscriptionProvider>().fetchAll(),
          ),
        ],
      ),
      body: Consumer<SubscriptionProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          return RefreshIndicator(
            onRefresh: () => provider.fetchAll(),
            color: AppColors.primary,
            backgroundColor: AppColors.surface,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionHeader(
                    title: '🔪 Subscription Killer',
                    subtitle: 'AI-powered recurring payment manager',
                  ),
                  const SizedBox(height: 16),
                  _SavingsCard(savings: provider.savings),
                  const SizedBox(height: 16),
                  if (provider.activeSubscriptions.isEmpty &&
                      provider.cancelledSubscriptions.isEmpty)
                    _EmptyState(
                      onDetect: () => provider.detectSubscriptions(),
                      isDetecting: provider.isDetecting,
                    )
                  else
                    _SubscriptionsList(provider: provider),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₹${savings.monthlyActive.toStringAsFixed(0)}',
                style: const TextStyle(
                  color: AppColors.textOnPrimary,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 6),
                child: Text(
                  '/ month',
                  style: TextStyle(
                    color: AppColors.textOnPrimary.withOpacity(0.7),
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _Stat(label: 'Active', value: '${savings.totalActive}'),
              ),
              Expanded(
                child: _Stat(
                    label: 'Cancelled', value: '${savings.totalCancelled}'),
              ),
              Expanded(
                child: _Stat(
                  label: 'Saved/year',
                  value: '₹${savings.annualSavings.toStringAsFixed(0)}',
                ),
              ),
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

class _EmptyState extends StatelessWidget {
  final VoidCallback onDetect;
  final bool isDetecting;

  const _EmptyState({required this.onDetect, required this.isDetecting});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(Icons.refresh, color: AppColors.primary, size: 48),
          const SizedBox(height: 16),
          const Text(
            'No subscriptions yet',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Scan your transactions to detect recurring payments',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isDetecting ? null : onDetect,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: isDetecting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: AppColors.textOnPrimary,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.search),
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
                fontSize: 18,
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
                size: 16,
              ),
              label: const Text('Rescan',
                  style: TextStyle(color: AppColors.primary)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...provider.activeSubscriptions.map(
          (sub) => _SubscriptionCard(subscription: sub, provider: provider),
        ),
        if (provider.cancelledSubscriptions.isNotEmpty) ...[
          const SizedBox(height: 24),
          GestureDetector(
            onTap: provider.toggleShowCancelled,
            child: Row(
              children: [
                Text(
                  'Cancelled (${provider.cancelledSubscriptions.length})',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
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
            const SizedBox(height: 12),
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
      case 'keep': return '✅ Keep';
      case 'review': return '⚠️ Review';
      case 'cancel': return '❌ Cancel';
      default: return '🤖 Get AI verdict';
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
          'Mark this subscription as cancelled. You can restore it later.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Yes, Cancel',
              style: TextStyle(
                  color: AppColors.error, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await widget.provider.cancelSubscription(widget.subscription.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cancelled ${widget.subscription.displayName} — saving Rs.${widget.subscription.monthlyEquivalent.toStringAsFixed(0)}/month!',
            ),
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
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: sub.isCancelled
            ? Border.all(color: AppColors.error.withOpacity(0.3))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(sub.icon, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          sub.displayName,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            decoration: sub.isCancelled
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        if (sub.isCancelled) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.error.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'CANCELLED',
                              style: TextStyle(
                                color: AppColors.error,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      '₹${sub.estimatedAmount.toStringAsFixed(0)} · ${sub.intervalType} · ${sub.occurrences} payments',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '₹${sub.monthlyEquivalent.toStringAsFixed(0)}',
                style: TextStyle(
                  color: sub.isCancelled
                      ? AppColors.textSecondary
                      : AppColors.primary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (sub.aiReasoning != null && sub.aiReasoning!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _verdictColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _verdictColor.withOpacity(0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _verdictColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _verdictLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      sub.aiReasoning!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (!sub.isCancelled && sub.aiVerdict == null)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _loadingVerdict ? null : _getVerdict,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: _loadingVerdict
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.auto_awesome, size: 16),
                    label: Text(_loadingVerdict ? 'AI thinking...' : 'AI Verdict'),
                  ),
                ),
              if (sub.aiVerdict != null && !sub.isCancelled) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _loadingVerdict ? null : _getVerdict,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Recheck'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (!sub.isCancelled)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _cancelSubscription,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error.withOpacity(0.15),
                      foregroundColor: AppColors.error,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Cancel'),
                  ),
                )
              else
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        widget.provider.restoreSubscription(sub.id),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success.withOpacity(0.15),
                      foregroundColor: AppColors.success,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.restore, size: 16),
                    label: const Text('Restore'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
