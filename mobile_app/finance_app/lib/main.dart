import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'providers/transaction_provider.dart';
import 'providers/insights_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/subscription_provider.dart';
import 'screens/auth/splash_screen.dart';
import 'constants/app_colors.dart';

const String SUPABASE_URL = 'https://xahmyqyctdpwkejunnme.supabase.co';
const String SUPABASE_ANON_KEY = 'sb_publishable_ewkVBGzsra9PR1hravU8CQ__jNYWbnT';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await Supabase.initialize(
    url: SUPABASE_URL,
    anonKey: SUPABASE_ANON_KEY,
  );

  runApp(
    MultiProvider(
 providers: [
  ChangeNotifierProvider(create: (_) => AuthProvider()),
  ChangeNotifierProvider(create: (_) => TransactionProvider()),
  ChangeNotifierProvider(create: (_) => InsightsProvider()),
  ChangeNotifierProvider(create: (_) => BudgetProvider()),
  ChangeNotifierProvider(create: (_) => SubscriptionProvider()),
],
      child: const FinanceApp(),
    ),
  );
}

class FinanceApp extends StatelessWidget {
  const FinanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Finance Assistant',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primary,
          surface: AppColors.surface,
          error: AppColors.error,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          centerTitle: true,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
