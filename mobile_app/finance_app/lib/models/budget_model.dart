class CategoryBudget {
  final String category;
  final double monthlyLimit;
  final double spent;
  final double remaining;
  final double percentageUsed;
  final double dailyIdeal;
  final double dailySafeLimit;
  final int daysLeft;
  final String status;
  final String statusEmoji;
  final String statusMessage;
  final bool isAiSuggested;

  const CategoryBudget({
    required this.category,
    required this.monthlyLimit,
    required this.spent,
    required this.remaining,
    required this.percentageUsed,
    required this.dailyIdeal,
    required this.dailySafeLimit,
    required this.daysLeft,
    required this.status,
    required this.statusEmoji,
    required this.statusMessage,
    this.isAiSuggested = false,
  });

  factory CategoryBudget.fromJson(Map<String, dynamic> json) {
    return CategoryBudget(
      category: json['category']?.toString() ?? '',
      monthlyLimit: (json['monthly_limit'] as num?)?.toDouble() ?? 0,
      spent: (json['spent'] as num?)?.toDouble() ?? 0,
      remaining: (json['remaining'] as num?)?.toDouble() ?? 0,
      percentageUsed: (json['percentage_used'] as num?)?.toDouble() ?? 0,
      dailyIdeal: (json['daily_ideal'] as num?)?.toDouble() ?? 0,
      dailySafeLimit: (json['daily_safe_limit'] as num?)?.toDouble() ?? 0,
      daysLeft: (json['days_left'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'unknown',
      statusEmoji: json['status_emoji']?.toString() ?? '',
      statusMessage: json['status_message']?.toString() ?? '',
      isAiSuggested: json['is_ai_suggested'] == true,
    );
  }
}

class BudgetStatus {
  final bool hasBudget;
  final int month;
  final int year;
  final String monthName;
  final int currentDay;
  final int daysInMonth;
  final int daysLeft;
  final List<CategoryBudget> categories;
  final CategoryBudget? total;

  const BudgetStatus({
    required this.hasBudget,
    required this.month,
    required this.year,
    required this.monthName,
    required this.currentDay,
    required this.daysInMonth,
    required this.daysLeft,
    required this.categories,
    this.total,
  });

  factory BudgetStatus.fromJson(Map<String, dynamic> json) {
    return BudgetStatus(
      hasBudget: json['has_budget'] == true,
      month: (json['month'] as num?)?.toInt() ?? 0,
      year: (json['year'] as num?)?.toInt() ?? 0,
      monthName: json['month_name']?.toString() ?? '',
      currentDay: (json['current_day'] as num?)?.toInt() ?? 0,
      daysInMonth: (json['days_in_month'] as num?)?.toInt() ?? 0,
      daysLeft: (json['days_left'] as num?)?.toInt() ?? 0,
      categories: (json['categories'] as List<dynamic>? ?? [])
          .map((e) => CategoryBudget.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: json['total'] != null && json['total'] is Map
          ? CategoryBudget.fromJson({
              ...json['total'] as Map<String, dynamic>,
              'category': 'total',
            })
          : null,
    );
  }
}

class AIBudgetSuggestion {
  final Map<String, double> categories;
  final double savings;
  final double total;
  final String reasoning;
  final int tokensUsed;

  const AIBudgetSuggestion({
    required this.categories,
    required this.savings,
    required this.total,
    required this.reasoning,
    required this.tokensUsed,
  });

  factory AIBudgetSuggestion.fromJson(Map<String, dynamic> json) {
    final budget = json['budget'] as Map<String, dynamic>;
    final cats = budget['categories'] as Map<String, dynamic>;
    return AIBudgetSuggestion(
      categories: cats.map(
        (k, v) => MapEntry(k, (v as num).toDouble()),
      ),
      savings: (budget['savings'] as num?)?.toDouble() ?? 0,
      total: (budget['total'] as num?)?.toDouble() ?? 0,
      reasoning: budget['reasoning']?.toString() ?? '',
      tokensUsed: (json['tokens_used'] as num?)?.toInt() ?? 0,
    );
  }
}
