import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../constants/app_motion.dart';
import '../constants/app_spacing.dart';
import '../providers/savings_provider.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/glass_container.dart';
import '../widgets/glass_icon_button.dart';

/// Icon choice definition: stable string key + Material Icon

/// Public helper so other screens can render the saved icon key as an IconData.
IconData savingsIconForKey(String key) {
  switch (key) {
    case 'phone': return Icons.smartphone;
    case 'laptop': return Icons.laptop_mac;
    case 'headphones': return Icons.headphones;
    case 'beach': return Icons.beach_access;
    case 'travel': return Icons.flight_takeoff;
    case 'gift': return Icons.card_giftcard;
    case 'home': return Icons.home_outlined;
    case 'car': return Icons.directions_car;
    case 'ring': return Icons.favorite;
    case 'baby': return Icons.child_care;
    case 'education': return Icons.school;
    case 'emergency': return Icons.shield_outlined;
    // Legacy emoji fallbacks
    case '📱': return Icons.smartphone;
    case '💻': return Icons.laptop_mac;
    case '🎧': return Icons.headphones;
    case '🎯': return Icons.flag_outlined;
    default: return Icons.flag_outlined;
  }
}

class _IconChoice {
  final String key;
  final IconData icon;
  final String label;
  const _IconChoice(this.key, this.icon, this.label);
}

class SavingsSetupScreen extends StatefulWidget {
  const SavingsSetupScreen({super.key});

  @override
  State<SavingsSetupScreen> createState() => _SavingsSetupScreenState();
}

class _SavingsSetupScreenState extends State<SavingsSetupScreen> {
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _upiIdController = TextEditingController();
  int _roundupLevel = 10;
  String _selectedIconKey = 'phone';

  static final _upiIdPattern = RegExp(r'^[\w.\-]+@[\w.\-]+$');

  // Stable string keys stored in backend; icons displayed in UI
  static const List<_IconChoice> _iconChoices = [
    _IconChoice('phone', Icons.smartphone, 'Phone'),
    _IconChoice('laptop', Icons.laptop_mac, 'Laptop'),
    _IconChoice('headphones', Icons.headphones, 'Audio'),
    _IconChoice('beach', Icons.beach_access, 'Beach'),
    _IconChoice('travel', Icons.flight_takeoff, 'Travel'),
    _IconChoice('gift', Icons.card_giftcard, 'Gift'),
    _IconChoice('home', Icons.home_outlined, 'Home'),
    _IconChoice('car', Icons.directions_car, 'Car'),
    _IconChoice('ring', Icons.favorite, 'Wedding'),
    _IconChoice('baby', Icons.child_care, 'Baby'),
    _IconChoice('education', Icons.school, 'Education'),
    _IconChoice('emergency', Icons.shield_outlined, 'Emergency'),
  ];

  @override
  void initState() {
    super.initState();
    final summary = context.read<SavingsProvider>().summary;
    if (summary?.goal != null) {
      _nameController.text = summary!.goal!.name;
      _amountController.text = summary.goal!.target.toStringAsFixed(0);
      _roundupLevel = summary.goal!.roundupLevel;
      // If existing goal has a legacy emoji, keep it as-is; else use key match
      final storedIcon = summary.goal!.icon;
      final matched = _iconChoices.firstWhere(
        (c) => c.key == storedIcon,
        orElse: () => _iconChoices.first,
      );
      _selectedIconKey = matched.key;
      _upiIdController.text = summary.goal!.savingsUpiId ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _upiIdController.dispose();
    super.dispose();
  }

  Future<void> _saveGoal() async {
    final name = _nameController.text.trim();
    final amountStr = _amountController.text.trim();

    if (name.isEmpty) {
      _showError('Please enter a goal name');
      return;
    }

    final amount = double.tryParse(amountStr);
    if (amount == null || amount <= 0) {
      _showError('Please enter a valid amount');
      return;
    }

    final upiId = _upiIdController.text.trim();
    if (upiId.isNotEmpty && !_upiIdPattern.hasMatch(upiId)) {
      _showError('Please enter a valid UPI ID, e.g. yourname@oksbi');
      return;
    }

    final provider = context.read<SavingsProvider>();
    final success = await provider.createGoal(
      goalName: name,
      goalAmount: amount,
      roundupLevel: _roundupLevel,
      icon: _selectedIconKey,
      savingsUpiId: upiId.isEmpty ? null : upiId,
    );

    if (success && mounted) {
      Navigator.pop(context);
      AppSnackBar.success(context, 'Goal saved. Processing your transactions...');
    } else if (mounted) {
      _showError(provider.errorMessage ?? 'Failed to save goal');
    }
  }

  void _showError(String message) {
    AppSnackBar.error(context, message);
  }

  Future<void> _confirmDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Delete goal?',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: const Text(
          'This will delete your goal and all round-up history.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(
                    color: AppColors.error, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final success = await context.read<SavingsProvider>().deleteGoal();
      if (success && mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = context.read<SavingsProvider>().hasGoal;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGlow),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    Spacing.lg, Spacing.md, Spacing.lg, Spacing.sm),
                child: Row(
                  children: [
                    GlassIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      iconSize: 16,
                      onTap: () => Navigator.pop(context),
                    ),
                    Spacing.hMd,
                    Expanded(
                      child: Text(
                        isEditing ? 'Edit Goal' : 'Create Goal',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    if (isEditing)
                      GlassIconButton(
                        icon: Icons.delete_outline_rounded,
                        color: AppColors.error,
                        iconColor: AppColors.error,
                        onTap: _confirmDelete,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Consumer<SavingsProvider>(
                  builder: (context, provider, _) {
                    if (provider.isProcessing) {
                      return const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: AppColors.primary),
                            SizedBox(height: 16),
                            Text(
                              'Processing your transactions...',
                              style: TextStyle(color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _GoalPreviewCard(
                                  icon: savingsIconForKey(_selectedIconKey),
                                  name: _nameController.text,
                                  amount:
                                      double.tryParse(_amountController.text) ??
                                          0,
                                  roundupLevel: _roundupLevel,
                                ),
                                const SizedBox(height: 28),
                                _buildSection(
                                  'Icon',
                                  _IconPickerRow(
                                    choices: _iconChoices,
                                    selectedKey: _selectedIconKey,
                                    onSelect: (key) => setState(
                                        () => _selectedIconKey = key),
                                  ),
                                ),
                                const SizedBox(height: 28),
                                _buildSection(
                                  'Details',
                                  _DetailsCard(
                                    nameController: _nameController,
                                    amountController: _amountController,
                                    upiIdController: _upiIdController,
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    'Where round-ups get transferred when you tap '
                                    'Transfer Now. Optional — add it anytime.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                _buildSection(
                                  'Round-up to nearest',
                                  _RoundupSelector(
                                    selected: _roundupLevel,
                                    onSelect: (level) => setState(
                                        () => _roundupLevel = level),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    _levelExplainer(_roundupLevel),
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
                        ),
                        SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            child: SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: ElevatedButton(
                                onPressed:
                                    provider.isProcessing ? null : _saveGoal,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: AppColors.textOnPrimary,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Text(
                                  isEditing ? 'Save Changes' : 'Create Goal',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),
        child,
      ],
    );
  }

  String _levelExplainer(int level) {
    switch (level) {
      case 10:
        return 'Small round-ups. ₹47 → ₹50 (saves ₹3). Best for daily transactions.';
      case 50:
        return 'Medium round-ups. ₹120 → ₹150 (saves ₹30). Balanced saving.';
      case 100:
        return 'Big round-ups. ₹340 → ₹400 (saves ₹60). Aggressive saving.';
      default:
        return '';
    }
  }
}

// ==========================================================
// LIVE GOAL PREVIEW — mirrors the real goal card on the Savings
// tab so the form always shows what you're about to create.
// ==========================================================
class _GoalPreviewCard extends StatelessWidget {
  final IconData icon;
  final String name;
  final double amount;
  final int roundupLevel;

  const _GoalPreviewCard({
    required this.icon,
    required this.name,
    required this.amount,
    required this.roundupLevel,
  });

  @override
  Widget build(BuildContext context) {
    final hasName = name.trim().isNotEmpty;
    return GlassContainer(
      color: AppColors.primary,
      borderRadius: Radii.xlAll,
      blurSigma: 20,
      tintOpacityStart: 0.24,
      tintOpacityEnd: 0.08,
      borderOpacity: 0.22,
      boxShadow: AppShadows.coloredGlow(AppColors.primary, opacity: 0.10),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SAVING FOR',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(
                      hasName ? name : 'Your goal name',
                      style: TextStyle(
                        color: hasName
                            ? AppColors.textPrimary
                            : AppColors.textHint,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                '₹0',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6, left: 6),
                child: Text(
                  '/ ₹${amount > 0 ? amount.toStringAsFixed(0) : '0'}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: 0,
              minHeight: 8,
              backgroundColor: Colors.white.withOpacity(0.15),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: Colors.white70, size: 14),
              const SizedBox(width: 4),
              Text(
                'Rounding up to nearest ₹$roundupLevel',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// ICON PICKER — horizontal scroll, only the selected tile glows
// ==========================================================
class _IconPickerRow extends StatelessWidget {
  final List<_IconChoice> choices;
  final String selectedKey;
  final ValueChanged<String> onSelect;

  const _IconPickerRow({
    required this.choices,
    required this.selectedKey,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 82,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: choices.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final choice = choices[i];
          final isSelected = choice.key == selectedKey;
          final content = Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                choice.icon,
                size: 24,
                color: isSelected ? AppColors.primary : AppColors.textPrimary,
              ),
              const SizedBox(height: 6),
              Text(
                choice.label,
                style: TextStyle(
                  fontSize: 10,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          );
          return PressableScale(
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(choice.key);
            },
            // Only the selected tile gets glass — a dozen simultaneous
            // blurs in a scrolling row would be wasteful.
            child: isSelected
                ? GlassContainer(
                    color: AppColors.primary,
                    borderRadius: Radii.mdAll,
                    blurSigma: 10,
                    tintOpacityStart: 0.20,
                    tintOpacityEnd: 0.08,
                    borderOpacity: 0.4,
                    child: SizedBox(width: 68, child: content),
                  )
                : Container(
                    width: 68,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: Radii.mdAll,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: content,
                  ),
          );
        },
      ),
    );
  }
}

// ==========================================================
// DETAILS CARD — name + amount grouped in one glass panel
// ==========================================================
class _DetailsCard extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController amountController;
  final TextEditingController upiIdController;
  final ValueChanged<String> onChanged;

  const _DetailsCard({
    required this.nameController,
    required this.amountController,
    required this.upiIdController,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      color: AppColors.primary,
      borderRadius: Radii.lgAll,
      blurSigma: 12,
      tintOpacityStart: 0.08,
      tintOpacityEnd: 0.03,
      borderOpacity: 0.14,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          _InlineField(
            label: 'GOAL NAME',
            child: TextField(
              controller: nameController,
              onChanged: onChanged,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                hintText: 'e.g., iPhone 16',
                hintStyle: TextStyle(color: AppColors.textHint),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ),
          Divider(color: AppColors.divider.withOpacity(0.5), height: 1),
          _InlineField(
            label: 'TARGET AMOUNT',
            child: TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              onChanged: onChanged,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
              decoration: const InputDecoration(
                prefixText: '₹ ',
                prefixStyle: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
                hintText: '80000',
                hintStyle: TextStyle(color: AppColors.textHint),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ),
          Divider(color: AppColors.divider.withOpacity(0.5), height: 1),
          _InlineField(
            label: 'SAVINGS UPI ID',
            child: TextField(
              controller: upiIdController,
              keyboardType: TextInputType.emailAddress,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              decoration: const InputDecoration(
                hintText: 'yourname@oksbi',
                hintStyle: TextStyle(color: AppColors.textHint),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineField extends StatelessWidget {
  final String label;
  final Widget child;

  const _InlineField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 2),
          child,
        ],
      ),
    );
  }
}

// ==========================================================
// ROUND-UP SELECTOR — 3-way segmented pill
// ==========================================================
class _RoundupSelector extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelect;

  const _RoundupSelector({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [10, 50, 100].map((level) {
        final isSelected = selected == level;
        final label = Center(
          child: Text(
            '₹$level',
            style: TextStyle(
              color: isSelected ? AppColors.primary : AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        );
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: level == 100 ? 0 : 8),
            child: PressableScale(
              onTap: () {
                HapticFeedback.selectionClick();
                onSelect(level);
              },
              child: isSelected
                  ? GlassContainer(
                      color: AppColors.primary,
                      borderRadius: Radii.mdAll,
                      blurSigma: 10,
                      tintOpacityStart: 0.20,
                      tintOpacityEnd: 0.08,
                      borderOpacity: 0.4,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: label,
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: label,
                    ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
