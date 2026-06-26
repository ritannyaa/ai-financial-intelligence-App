import os
import sys

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
for p in [PROJECT_ROOT, DATA_INGESTION]:
    if p not in sys.path:
        sys.path.insert(0, p)

from fastapi import APIRouter, HTTPException, Query
from db_client import supabase

router = APIRouter()


@router.get("/health-score", summary="Get financial health score")
def get_health_score(
    total_spending: float = Query(..., gt=0, description="Total spending in rupees"),
    total_income: float = Query(..., gt=0, description="Total income in rupees"),
):
    try:
        from ai_models.model_training.financial_health_score import (
            calculate_health_score,
            get_improvement_tips,
        )
        from ai_models.model_training.subscription_detector import detect_subscriptions

        subs = detect_subscriptions()
        result = calculate_health_score(
            total_spending=total_spending,
            total_income=total_income,
            subscription_count=len(subs),
            anomaly_count=0,
        )
        tips = get_improvement_tips(result)

        return {
            "score": result["score"],
            "label": result["label"],
            "emoji": result["emoji"],
            "message": result["message"],
            "breakdown": result["breakdown"],
            "improvement_tips": tips,
            "subscriptions_found": len(subs),
            "input": {
                "total_spending": total_spending,
                "total_income": total_income,
                "savings": total_income - total_spending,
                "savings_percentage": round(
                    (total_income - total_spending) / total_income * 100, 1
                ),
            },
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/subscriptions", summary="Get all detected subscriptions")
def get_subscriptions():
    try:
        from ai_models.model_training.subscription_detector import get_subscription_summary

        summary = get_subscription_summary()
        return {
            "total_subscriptions": summary["total_subscriptions"],
            "by_interval": {
                "monthly": len(summary["monthly"]),
                "weekly": len(summary["weekly"]),
                "irregular": len(summary["irregular"]),
            },
            "subscriptions": summary["subscriptions"],
            "message": f"Found {summary['total_subscriptions']} potential subscriptions",
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/summary", summary="Get overall financial summary")
def get_summary():
    try:
        response = supabase.table('raw_transactions').select('*').execute()
        transactions = response.data

        sources = {}
        for t in transactions:
            src = t.get('source', 'unknown')
            sources[src] = sources.get(src, 0) + 1

        processed_count = sum(1 for t in transactions if t.get('processed'))

        return {
            "total_transactions": len(transactions),
            "processed": processed_count,
            "unprocessed": len(transactions) - processed_count,
            "sources": sources,
            "message": f"You have {len(transactions)} total transactions recorded",
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/spending-by-category", summary="Get spending breakdown by category")
def get_spending_by_category():
    try:
        from ai_models.model_training.category_classifier import predict_category

        response = supabase.table('raw_transactions').select('*').execute()
        transactions = response.data

        category_totals: dict = {}
        for t in transactions:
            merchant = t.get('raw_text', '')
            category = predict_category(merchant)
            category_totals[category] = category_totals.get(category, 0) + 1

        return {
            "category_breakdown": category_totals,
            "total_transactions": len(transactions),
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))