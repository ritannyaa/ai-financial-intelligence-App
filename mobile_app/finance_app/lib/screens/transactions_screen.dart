import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../constants/app_motion.dart';
import '../constants/app_spacing.dart';
import '../constants/app_strings.dart';
import '../constants/app_text.dart';
import '../models/transaction_model.dart';
import '../providers/transaction_provider.dart';
import '../services/notification_service.dart';
import '../utils/merchant_icon.dart';
import '../widgets/animated_number.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/error_widget.dart';
import '../widgets/glass_container.dart';
import '../widgets/shimmer.dart';
import '../widgets/skeleton.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGlow),
        child: SafeArea(
          // bottom:false — the floating nav bar handles its own bottom
          // safe-area inset internally; this screen's scrollable content
          // needs the full extended height (see Spacing.navBarClearance)
          // to actually reach behind the nav bar instead of stopping
          // short of it, matching how the Home tab already behaves.
          bottom: false,
          child: Consumer<TransactionProvider>(
            builder: (context, provider, _) {
              if (provider.isLoading) {
                return const _TransactionsSkeleton();
              }
              if (provider.hasError) {
                return AppErrorWidget(
                  message: provider.errorMessage ?? AppStrings.error,
                  onRetry: () => provider.refresh(),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        Spacing.lg, Spacing.md, Spacing.lg, Spacing.sm),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(AppStrings.tabTransactions, style: AppText.h1),
                        const Spacer(),
                        AnimatedNumber(
                          value: provider.totalCount.toDouble(),
                          formatter: (v) => '${v.toStringAsFixed(0)} total',
                          style: AppText.caption,
                        ),
                        if (provider.hasData) ...[
                          Spacing.hSm,
                          _DeleteDataButton(source: provider.selectedSource),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
                    child: _FilterChipsRow(
                      selected: provider.selectedSource,
                      onSelect: (source) =>
                          provider.fetchTransactions(source: source),
                    ),
                  ),
                  Spacing.vMd,
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: provider.refresh,
                      color: AppColors.primary,
                      backgroundColor: AppColors.surface,
                      child: !provider.hasData
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                const SizedBox(height: 120),
                                Center(
                                  child: Column(
                                    children: [
                                      Icon(
                                        provider.selectedSource == 'sms'
                                            ? Icons.sms_outlined
                                            : Icons.receipt_long,
                                        size: 56,
                                        color: AppColors.textHint,
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        provider.selectedSource == 'sms'
                                            ? 'No SMS transactions yet'
                                            : AppStrings.noTransactions,
                                        style: AppText.caption,
                                      ),
                                      if (provider.selectedSource == 'sms') ...[
                                        const SizedBox(height: 20),
                                        const _GenerateSmsButton(),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : SingleChildScrollView(
                              // The scrollable area (not the card) is what
                              // extends the full Expanded height and gives
                              // bottom clearance for the nav bar — so a
                              // short list's card sizes itself to its real
                              // content (no empty stretched glass box),
                              // while a long list still naturally scrolls
                              // its card's tail end behind the nav pill.
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(Spacing.lg, 0,
                                  Spacing.lg, Spacing.navBarClearance(context)),
                              child: GlassContainer(
                                color: AppColors.primary,
                                borderRadius: Radii.lgAll,
                                blurSigma: 8,
                                tintOpacityStart: 0.06,
                                tintOpacityEnd: 0.02,
                                borderOpacity: 0.10,
                                boxShadow: AppShadows.coloredGlow(AppColors.primary, opacity: 0.08),
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: provider.transactions.length,
                                  separatorBuilder: (_, __) => Divider(
                                    height: 1,
                                    color: AppColors.divider.withOpacity(0.5),
                                    indent: 68,
                                  ),
                                  itemBuilder: (context, index) {
                                    return _TransactionRow(
                                      transaction: provider.transactions[index],
                                    );
                                  },
                                ),
                              ),
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// GENERATE SMS — demo button shown only on the SMS filter's empty
// state. Disappears once SMS transactions exist (hasData flips true
// after the batch lands); reappears if they're all deleted.
// ==========================================================
class _GenerateSmsButton extends StatefulWidget {
  const _GenerateSmsButton();

  @override
  State<_GenerateSmsButton> createState() => _GenerateSmsButtonState();
}

class _GenerateSmsButtonState extends State<_GenerateSmsButton> {
  bool _generating = false;

  Future<void> _generate() async {
    setState(() => _generating = true);
    try {
      await NotificationService.simulateSmsBatch();
      if (mounted) {
        await context.read<TransactionProvider>().refresh();
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: _generating ? null : _generate,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: _generating
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.textOnPrimary,
              ),
            )
          : const Icon(Icons.sms_outlined, size: 18),
      label: Text(_generating ? 'Generating...' : 'Generate SMS'),
    );
  }
}

// ==========================================================
// DELETE DATA — clears transactions (scoped to the active filter,
// or everything when "All" is selected), behind a confirmation dialog.
// ==========================================================
class _DeleteDataButton extends StatelessWidget {
  final String? source;

  const _DeleteDataButton({required this.source});

  String get _scopeLabel => source == null ? 'all transactions' : '${source!.toUpperCase()} transactions';

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: () => _confirmAndDelete(context),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppColors.error.withOpacity(0.12),
          borderRadius: Radii.smAll,
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.error, size: 18),
      ),
    );
  }

  Future<void> _confirmAndDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: GlassContainer(
          color: AppColors.error,
          borderRadius: Radii.xlAll,
          blurSigma: 26,
          tintOpacityStart: 0.22,
          tintOpacityEnd: 0.08,
          borderOpacity: 0.24,
          boxShadow: AppShadows.floating,
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Delete transactions?', style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text(
                'This will permanently delete $_scopeLabel. This cannot be undone.',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
                  ),
                  TextButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      Navigator.of(dialogContext).pop(true);
                    },
                    child: const Text('Delete', style: TextStyle(color: AppColors.error)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final provider = context.read<TransactionProvider>();
    final deleted = await provider.deleteTransactions(source: source);

    if (context.mounted) {
      if (deleted > 0) {
        AppSnackBar.success(
            context, 'Deleted $deleted transaction${deleted == 1 ? '' : 's'}');
      } else {
        AppSnackBar.info(context, 'Nothing to delete');
      }
    }
  }
}

// ==========================================================
// FILTER CHIPS — source picker (replaces the old bottom sheet)
// ==========================================================
class _FilterChipsRow extends StatelessWidget {
  final String? selected;
  final ValueChanged<String?> onSelect;

  const _FilterChipsRow({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChip(
            label: 'All',
            icon: Icons.all_inclusive,
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          Spacing.hSm,
          _FilterChip(
            label: 'CSV',
            icon: Icons.file_copy_outlined,
            selected: selected == 'csv',
            onTap: () => onSelect('csv'),
          ),
          Spacing.hSm,
          _FilterChip(
            label: 'PDF',
            icon: Icons.picture_as_pdf_outlined,
            selected: selected == 'pdf',
            onTap: () => onSelect('pdf'),
          ),
          Spacing.hSm,
          _FilterChip(
            label: 'SMS',
            icon: Icons.sms_outlined,
            selected: selected == 'sms',
            onTap: () => onSelect('sms'),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: selected ? AppColors.primary : AppColors.textSecondary,
        ),
        Spacing.hXs,
        Text(
          label,
          style: AppText.caption.copyWith(
            color: selected ? AppColors.primary : AppColors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );

    return PressableScale(
      onTap: onTap,
      child: selected
          ? GlassContainer(
              color: AppColors.primary,
              borderRadius: Radii.pillAll,
              blurSigma: 10,
              tintOpacityStart: 0.20,
              tintOpacityEnd: 0.06,
              borderOpacity: 0.3,
              padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md, vertical: Spacing.sm),
              child: content,
            )
          : Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md, vertical: Spacing.sm),
              decoration: BoxDecoration(
                borderRadius: Radii.pillAll,
                border: Border.all(color: AppColors.divider),
              ),
              child: content,
            ),
    );
  }
}

// ==========================================================
// TRANSACTION ROW
// ==========================================================
class _TransactionRow extends StatelessWidget {
  final TransactionModel transaction;

  const _TransactionRow({required this.transaction});

  Color get _sourceColor {
    switch (transaction.source.toLowerCase()) {
      case 'csv':
        return AppColors.info;
      case 'pdf':
        return AppColors.gold;
      case 'sms':
        return AppColors.success;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = transaction.formattedAmount;
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md, vertical: Spacing.md),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              borderRadius: Radii.mdAll,
            ),
            child: Icon(
              merchantIcon(transaction.displayName),
              color: AppColors.primary,
              size: 20,
            ),
          ),
          Spacing.hMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.displayName,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Spacing.vXs,
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _sourceColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Spacing.hXs,
                    Text(
                      '${transaction.source.toUpperCase()} · ${transaction.relativeDate}',
                      style: AppText.caption.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Spacing.hSm,
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount.isNotEmpty ? amount : '—',
                style: AppText.title.copyWith(fontSize: 15),
              ),
              if (transaction.processed) ...[
                Spacing.vXs,
                const Icon(Icons.check_circle,
                    color: AppColors.success, size: 14),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// SKELETON — shown while transactions are first loading
// ==========================================================
class _TransactionsSkeleton extends StatelessWidget {
  const _TransactionsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(
              Spacing.lg, Spacing.md, Spacing.lg, Spacing.sm),
          child: Row(
            children: [
              SkeletonBox(width: 140, height: 28),
              Spacer(),
              SkeletonBox(width: 60, height: 12),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: Spacing.lg),
          child: Row(
            children: [
              SkeletonBox(width: 56, height: 30, borderRadius: Radii.pillAll),
              Spacing.hSm,
              SkeletonBox(width: 56, height: 30, borderRadius: Radii.pillAll),
              Spacing.hSm,
              SkeletonBox(width: 56, height: 30, borderRadius: Radii.pillAll),
            ],
          ),
        ),
        Spacing.vMd,
        Expanded(
          child: Shimmer(
            child: Padding(
              padding: Spacing.pageHorizontal,
              child: SkeletonCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: List.generate(
                    7,
                    (i) => const Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: Spacing.md, vertical: Spacing.md),
                      child: Row(
                        children: [
                          SkeletonCircle(size: 44),
                          Spacing.hMd,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SkeletonBox(width: 130, height: 13),
                                Spacing.vXs,
                                SkeletonBox(width: 90, height: 11),
                              ],
                            ),
                          ),
                          Spacing.hSm,
                          SkeletonBox(width: 46, height: 14),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
