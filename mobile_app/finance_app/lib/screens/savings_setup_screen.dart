import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../providers/savings_provider.dart';

class SavingsSetupScreen extends StatefulWidget {
  const SavingsSetupScreen({super.key});

  @override
  State<SavingsSetupScreen> createState() => _SavingsSetupScreenState();
}

class _SavingsSetupScreenState extends State<SavingsSetupScreen> {
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  int _roundupLevel = 10;
  String _selectedIcon = '📱';

  final List<String> _iconChoices = [
    '📱', '💻', '🎧', '🏖️', '✈️', '🎁',
    '🏠', '🚗', '💍', '👶', '🎓', '🛡️',
  ];

  @override
  void initState() {
    super.initState();
    final summary = context.read<SavingsProvider>().summary;
    if (summary?.goal != null) {
      _nameController.text = summary!.goal!.name;
      _amountController.text = summary.goal!.target.toStringAsFixed(0);
      _roundupLevel = summary.goal!.roundupLevel;
      _selectedIcon = summary.goal!.icon;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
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
    
    final provider = context.read<SavingsProvider>();
    final success = await provider.createGoal(
      goalName: name,
      goalAmount: amount,
      roundupLevel: _roundupLevel,
      icon: _selectedIcon,
    );
    
    if (success && mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 Goal saved! Processing your transactions...'),
          backgroundColor: AppColors.success,
        ),
      );
    } else if (mounted) {
      _showError(provider.errorMessage ?? 'Failed to save goal');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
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
                style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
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
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          isEditing ? 'Edit Goal' : 'Create Goal',
          style: const TextStyle(
            color: AppColors.textPrimary, fontWeight: FontWeight.bold,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: Consumer<SavingsProvider>(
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

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSection(
                  'Choose an Icon',
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _iconChoices.map((icon) => GestureDetector(
                      onTap: () => setState(() => _selectedIcon = icon),
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: _selectedIcon == icon
                              ? AppColors.primary.withOpacity(0.15)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedIcon == icon
                                ? AppColors.primary
                                : AppColors.border,
                            width: _selectedIcon == icon ? 2 : 1,
                          ),
                        ),
                        child: Center(
                          child: Text(icon, style: const TextStyle(fontSize: 28)),
                        ),
                      ),
                    )).toList(),
                  ),
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Goal Name',
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'e.g., Save for iPhone',
                      hintStyle: const TextStyle(color: AppColors.textHint),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Target Amount',
                  TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      prefixText: '₹ ',
                      prefixStyle: const TextStyle(
                          color: AppColors.textPrimary, fontSize: 20),
                      hintText: '80000',
                      hintStyle: const TextStyle(color: AppColors.textHint),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _buildSection(
                  'Round-up to nearest',
                  Row(
                    children: [10, 50, 100].map((level) {
                      final isSelected = _roundupLevel == level;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: level == 100 ? 0 : 8),
                          child: GestureDetector(
                            onTap: () => setState(() => _roundupLevel = level),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.border,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '₹$level',
                                  style: TextStyle(
                                    color: isSelected
                                        ? AppColors.textOnPrimary
                                        : AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.info.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline,
                          color: AppColors.info, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _levelExplainer(_roundupLevel),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: provider.isProcessing ? null : _saveGoal,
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
                        fontSize: 16, fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSection(String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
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
