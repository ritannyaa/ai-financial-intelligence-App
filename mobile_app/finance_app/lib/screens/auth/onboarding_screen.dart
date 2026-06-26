import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_strings.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _currentStep = 0;
  final _incomeController = TextEditingController();
  String? _lifestyle;
  String? _locationType;
  final List<String> _goals = [];
  bool _isLoading = false;

  final List<Map<String, String>> _lifestyles = [
    {'key': 'student', 'label': AppStrings.student, 'emoji': '🎓'},
    {'key': 'working', 'label': AppStrings.working, 'emoji': '💼'},
    {'key': 'family', 'label': AppStrings.family, 'emoji': '👨‍👩‍👧'},
    {'key': 'retired', 'label': AppStrings.retired, 'emoji': '🌴'},
  ];

  final List<Map<String, String>> _locations = [
    {'key': 'metro', 'label': AppStrings.metro, 'emoji': '🏙️'},
    {'key': 'tier2', 'label': AppStrings.tier2, 'emoji': '🌆'},
    {'key': 'town', 'label': AppStrings.town, 'emoji': '🏘️'},
    {'key': 'village', 'label': AppStrings.village, 'emoji': '🌾'},
  ];

  final List<Map<String, String>> _goalsList = [
    {'key': 'emergency', 'label': AppStrings.goalEmergency, 'emoji': '🛡️'},
    {'key': 'gadget', 'label': AppStrings.goalGadget, 'emoji': '📱'},
    {'key': 'travel', 'label': AppStrings.goalTravel, 'emoji': '✈️'},
    {'key': 'debt', 'label': AppStrings.goalDebt, 'emoji': '💸'},
    {'key': 'investment', 'label': AppStrings.goalInvestment, 'emoji': '📈'},
  ];

  @override
  void dispose() {
    _incomeController.dispose();
    super.dispose();
  }

  bool get _canContinue {
    switch (_currentStep) {
      case 0: return _incomeController.text.isNotEmpty &&
          double.tryParse(_incomeController.text) != null;
      case 1: return _lifestyle != null;
      case 2: return _locationType != null;
      case 3: return _goals.isNotEmpty;
      default: return false;
    }
  }

  Future<void> _next() async {
    if (_currentStep < 3) {
      setState(() => _currentStep++);
    } else {
      setState(() => _isLoading = true);
      final auth = context.read<AuthProvider>();
      final success = await auth.completeOnboarding(
        monthlyIncome: double.parse(_incomeController.text),
        lifestyle: _lifestyle!,
        locationType: _locationType!,
        goals: _goals,
      );
      setState(() => _isLoading = false);

      if (success && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to save profile'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Progress
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: List.generate(4, (i) {
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i < 3 ? 8 : 0),
                      decoration: BoxDecoration(
                        color: i <= _currentStep
                            ? AppColors.primary
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _buildStep(),
              ),
            ),

            // Buttons
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  if (_currentStep > 0)
                    Expanded(
                      child: CustomButton(
                        text: AppStrings.back,
                        isOutlined: true,
                        onPressed: () => setState(() => _currentStep--),
                      ),
                    ),
                  if (_currentStep > 0) const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: CustomButton(
                      text: _currentStep == 3
                          ? AppStrings.finish
                          : AppStrings.continueLabel,
                      isLoading: _isLoading,
                      onPressed: _canContinue ? _next : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_currentStep) {
      case 0: return _buildIncomeStep();
      case 1: return _buildLifestyleStep();
      case 2: return _buildLocationStep();
      case 3: return _buildGoalsStep();
      default: return Container();
    }
  }

  Widget _buildIncomeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),
        const Text(
          AppStrings.monthlyIncome,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'In Indian Rupees',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 15),
        ),
        const SizedBox(height: 40),
        CustomTextField(
          label: 'Amount',
          hint: AppStrings.monthlyIncomeHint,
          controller: _incomeController,
          keyboardType: TextInputType.number,
          prefixIcon: Icons.currency_rupee,
          onChanged: (v) => setState(() {}),
        ),
      ],
    );
  }

  Widget _buildLifestyleStep() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 32),
          const Text(
            AppStrings.lifestyle,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 32),
          ..._lifestyles.map((item) => _buildOptionCard(
                emoji: item['emoji']!,
                label: item['label']!,
                isSelected: _lifestyle == item['key'],
                onTap: () => setState(() => _lifestyle = item['key']),
              )),
        ],
      ),
    );
  }

  Widget _buildLocationStep() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 32),
          const Text(
            AppStrings.location,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 32),
          ..._locations.map((item) => _buildOptionCard(
                emoji: item['emoji']!,
                label: item['label']!,
                isSelected: _locationType == item['key'],
                onTap: () => setState(() => _locationType = item['key']),
              )),
        ],
      ),
    );
  }

  Widget _buildGoalsStep() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 32),
          const Text(
            AppStrings.goals,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Select all that apply',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 15),
          ),
          const SizedBox(height: 32),
          ..._goalsList.map((item) => _buildOptionCard(
                emoji: item['emoji']!,
                label: item['label']!,
                isSelected: _goals.contains(item['key']),
                onTap: () => setState(() {
                  if (_goals.contains(item['key'])) {
                    _goals.remove(item['key']);
                  } else {
                    _goals.add(item['key']!);
                  }
                }),
              )),
        ],
      ),
    );
  }

  Widget _buildOptionCard({
    required String emoji,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withOpacity(0.1)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
              if (isSelected)
                const Icon(Icons.check_circle, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
