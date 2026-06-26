from typing import Dict, Any, List


SCORE_WEIGHTS = {
    "savings_ratio": 0.50,
    "subscription_load": 0.20,
    "anomaly_penalty": 0.15,
    "spending_consistency": 0.15,
}

HEALTH_LABELS = {
    (80, 100): {"label": "Excellent", "emoji": "🌟", "message": "Outstanding financial health! Keep it up!"},
    (60, 79):  {"label": "Good",      "emoji": "✅", "message": "Good financial habits. Small improvements possible."},
    (40, 59):  {"label": "Fair",      "emoji": "⚠️",  "message": "Room for improvement. Review your subscriptions."},
    (0,  39):  {"label": "Poor",      "emoji": "🔴", "message": "Urgent attention needed. Reduce unnecessary spending."},
}


def calculate_health_score(
    total_spending: float,
    total_income: float,
    subscription_count: int = 0,
    anomaly_count: int = 0,
    monthly_spending_list: List[float] = None,
) -> Dict[str, Any]:

    if total_income <= 0:
        return _build_score_result(0, {}, "Invalid income value")

    savings_ratio = max(0.0, (total_income - total_spending) / total_income * 100)
    savings_score = min(100.0, savings_ratio * 2)

    subscription_penalty = min(30.0, subscription_count * 5.0)
    subscription_score = max(0.0, 100.0 - subscription_penalty)

    anomaly_penalty = min(30.0, anomaly_count * 10.0)
    anomaly_score = max(0.0, 100.0 - anomaly_penalty)

    consistency_score = 70.0
    if monthly_spending_list and len(monthly_spending_list) >= 2:
        import statistics
        mean = statistics.mean(monthly_spending_list)
        stdev = statistics.stdev(monthly_spending_list)
        cv = (stdev / mean * 100) if mean > 0 else 100
        consistency_score = max(0.0, 100.0 - cv)

    final_score = (
        savings_score * SCORE_WEIGHTS["savings_ratio"] +
        subscription_score * SCORE_WEIGHTS["subscription_load"] +
        anomaly_score * SCORE_WEIGHTS["anomaly_penalty"] +
        consistency_score * SCORE_WEIGHTS["spending_consistency"]
    )
    final_score = max(0.0, min(100.0, final_score))

    breakdown = {
        "savings_score": round(savings_score, 1),
        "subscription_score": round(subscription_score, 1),
        "anomaly_score": round(anomaly_score, 1),
        "consistency_score": round(consistency_score, 1),
        "savings_ratio": round(savings_ratio, 1),
    }

    return _build_score_result(round(final_score, 1), breakdown)


def _build_score_result(score: float, breakdown: Dict, error: str = None) -> Dict[str, Any]:
    label_info = {"label": "Unknown", "emoji": "❓", "message": "Score unavailable"}

    for (low, high), info in HEALTH_LABELS.items():
        if low <= score <= high:
            label_info = info
            break

    return {
        "score": score,
        "label": label_info["label"],
        "emoji": label_info["emoji"],
        "message": label_info["message"],
        "breakdown": breakdown,
        "error": error,
    }


def get_improvement_tips(score_result: Dict[str, Any]) -> List[str]:
    tips = []
    breakdown = score_result.get("breakdown", {})

    if breakdown.get("savings_ratio", 100) < 20:
        tips.append("💡 Try to save at least 20% of your income each month")
    if breakdown.get("subscription_score", 100) < 70:
        tips.append("💡 Review your subscriptions — cancel ones you rarely use")
    if breakdown.get("anomaly_score", 100) < 80:
        tips.append("💡 You have unusual spending — review large transactions")
    if breakdown.get("consistency_score", 100) < 60:
        tips.append("💡 Try to maintain consistent monthly spending habits")
    if not tips:
        tips.append("🌟 Keep up the excellent financial habits!")

    return tips


if __name__ == "__main__":
    print("💯 Testing Financial Health Score:")
    print("-" * 50)

    test_cases = [
        {"total_spending": 8000,  "total_income": 30000, "subscription_count": 2, "anomaly_count": 0},
        {"total_spending": 22000, "total_income": 30000, "subscription_count": 5, "anomaly_count": 2},
        {"total_spending": 29000, "total_income": 30000, "subscription_count": 8, "anomaly_count": 4},
        {"total_spending": 15000, "total_income": 30000, "subscription_count": 3, "anomaly_count": 1},
    ]

    for case in test_cases:
        result = calculate_health_score(**case)
        tips = get_improvement_tips(result)
        print(f"\n  Spending: ₹{case['total_spending']:>6} | Income: ₹{case['total_income']}")
        print(f"  Score: {result['score']}/100 {result['emoji']} {result['label']}")
        print(f"  {result['message']}")
        for tip in tips:
            print(f"  {tip}")