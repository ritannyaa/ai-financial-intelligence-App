"""
Budget Routes — CRUD + AI suggestions for budgets
"""

import os
import sys
from fastapi import APIRouter, HTTPException, Depends
from pydantic import BaseModel
from typing import Dict, List, Optional

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
if DATA_INGESTION not in sys.path:
    sys.path.insert(0, DATA_INGESTION)

from db_client import supabase
from backend.middleware.auth_middleware import get_current_user
from backend.services.budget_coach import BudgetCoach
from backend.services.ai_service import ai_assistant

router = APIRouter()


# ============================================
# REQUEST MODELS
# ============================================

class SaveBudgetRequest(BaseModel):
    budgets: Dict[str, float]  # {"food": 5000, "transport": 2500, ...}
    is_ai_suggested: bool = False


class AIBudgetRequest(BaseModel):
    # User can override profile values if they want
    monthly_income: Optional[float] = None
    lifestyle: Optional[str] = None
    location_type: Optional[str] = None
    goals: Optional[List[str]] = None


# ============================================
# ENDPOINTS
# ============================================

@router.get("/status")
def get_budget_status(user: dict = Depends(get_current_user)):
    """
    Get complete budget status for current month.
    Includes per-category progress, daily safe limits, status emojis.
    """
    try:
        status = BudgetCoach.get_full_budget_status(user["id"])
        return status
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/save")
def save_budgets(
    request: SaveBudgetRequest,
    user: dict = Depends(get_current_user)
):
    """
    Save or update budgets for current month.
    """
    result = BudgetCoach.save_budgets(
        user_id=user["id"],
        budgets_data=request.budgets,
        is_ai_suggested=request.is_ai_suggested,
    )
    
    if not result["success"]:
        raise HTTPException(status_code=400, detail=result.get("error", "Save failed"))
    
    return {
        "message": f"Saved {result['saved']} category budgets",
        **result,
    }


@router.post("/ai-suggest")
def ai_suggest_budget(
    request: AIBudgetRequest,
    user: dict = Depends(get_current_user)
):
    """
    Use Groq AI to suggest personalized budget based on user profile.
    """
    # Get user profile if not provided
    monthly_income = request.monthly_income
    lifestyle = request.lifestyle
    location_type = request.location_type
    goals = request.goals
    
    if not all([monthly_income, lifestyle, location_type, goals]):
        try:
            profile_resp = supabase.table('user_profiles')\
                .select('*')\
                .eq('id', user["id"])\
                .single()\
                .execute()
            profile = profile_resp.data
            
            monthly_income = monthly_income or profile.get('monthly_income', 0)
            lifestyle = lifestyle or profile.get('lifestyle', 'working')
            location_type = location_type or profile.get('location_type', 'metro')
            goals = goals or profile.get('goals', [])
        except Exception as e:
            raise HTTPException(
                status_code=400,
                detail="Profile not found. Please complete onboarding first."
            )
    
    if not monthly_income or monthly_income <= 0:
        raise HTTPException(
            status_code=400,
            detail="Monthly income required for AI budget suggestion"
        )
    
    # Call AI
    result = ai_assistant.suggest_budget(
        user_id=user["id"],
        monthly_income=monthly_income,
        lifestyle=lifestyle,
        location_type=location_type,
        goals=goals or [],
    )
    
    if not result["success"]:
        raise HTTPException(
            status_code=400,
            detail=result.get("error", "AI suggestion failed")
        )
    
    return result


@router.delete("/{category}")
def delete_category_budget(
    category: str,
    user: dict = Depends(get_current_user)
):
    """Delete a specific category budget."""
    success = BudgetCoach.delete_budget(user["id"], category)
    if not success:
        raise HTTPException(status_code=400, detail="Failed to delete budget")
    return {"message": f"Deleted {category} budget"}
