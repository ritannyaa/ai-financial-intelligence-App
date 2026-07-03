import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../providers/transaction_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/subscription_provider.dart';
import '../services/notification_service.dart';
import 'dashboard_screen.dart';
import 'transactions_screen.dart';
import 'budget_screen.dart';
import 'insights_screen.dart';
import 'savings_screen.dart';
import 'health_score_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
  DashboardScreen(),
  TransactionsScreen(),
  BudgetScreen(),
  SavingsScreen(),
  HealthScoreScreen(),
];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Load initial data
      context.read<TransactionProvider>().fetchTransactions();
      context.read<InsightsProvider>().fetchAllInsights();
      context.read<SubscriptionProvider>().fetchAll();
      
      // Initialize push notifications after user is logged in
      await NotificationService.initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primary.withOpacity(0.2),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.home, color: AppColors.primary),
            label: AppStrings.tabHome,
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined,
                color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.receipt_long, color: AppColors.primary),
            label: AppStrings.tabTransactions,
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined,
                color: AppColors.textSecondary),
            selectedIcon:
                Icon(Icons.account_balance_wallet, color: AppColors.primary),
            label: AppStrings.tabBudget,
          ),
          NavigationDestination(
                icon: Icon(Icons.savings_outlined, color: AppColors.textSecondary),
                selectedIcon: Icon(Icons.savings, color: AppColors.primary),
                label: 'Savings',   
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.favorite, color: AppColors.primary),
            label: AppStrings.tabHealth,
          ),
        ],
      ),
    );
  }
}
