"""
Round-Up Savings Routes
"""

import os
import sys
from fastapi import APIRouter, HTTPException, Depends
from pydantic import BaseModel
from typing import Optional

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

from backend.middleware.auth_middleware import get_current_user
from backend.services.roundup_service import RoundUpService

router = APIRouter()


# ============================================
# REQUEST MODELS
# ============================================

class CreateGoalRequest(BaseModel):
    goal_name: str
    goal_amount: float
    roundup_level: int = 10  # 10, 50, or 100
    target_date: Optional[str] = None
    icon: str = '🎯'
    savings_upi_id: Optional[str] = None
    savings_upi_name: str = 'My Savings'


class UpdateGoalRequest(BaseModel):
    goal_name: Optional[str] = None
    goal_amount: Optional[float] = None
    roundup_level: Optional[int] = None
    savings_upi_id: Optional[str] = None
    savings_upi_name: Optional[str] = None


class RecordRoundupRequest(BaseModel):
    amount: float
    merchant: Optional[str] = None
    transaction_id: Optional[str] = None


# ============================================
# ENDPOINTS
# ============================================

@router.get("/summary")
def get_summary(user: dict = Depends(get_current_user)):
    """Get complete savings summary with goal and stats."""
    return RoundUpService.get_summary(user["id"])


@router.post("/goal")
def create_goal(
    request: CreateGoalRequest,
    user: dict = Depends(get_current_user)
):
    """Create or replace savings goal."""
    if request.goal_amount <= 0:
        raise HTTPException(status_code=400, detail="Goal amount must be positive")
    
    if request.roundup_level not in [10, 50, 100]:
        raise HTTPException(
            status_code=400, 
            detail="Roundup level must be 10, 50, or 100"
        )
    
    result = RoundUpService.create_goal(
        user_id=user["id"],
        goal_name=request.goal_name,
        goal_amount=request.goal_amount,
        roundup_level=request.roundup_level,
        target_date=request.target_date,
        icon=request.icon,
        savings_upi_id=request.savings_upi_id,
        savings_upi_name=request.savings_upi_name,
    )
    
    if not result["success"]:
        raise HTTPException(status_code=400, detail=result.get("error"))
    
    return result


@router.put("/goal")
def update_goal(
    request: UpdateGoalRequest,
    user: dict = Depends(get_current_user)
):
    """Update goal settings."""
    success = RoundUpService.update_goal_settings(
        user_id=user["id"],
        goal_name=request.goal_name,
        goal_amount=request.goal_amount,
        roundup_level=request.roundup_level,
        savings_upi_id=request.savings_upi_id,
        savings_upi_name=request.savings_upi_name,
    )
    
    if not success:
        raise HTTPException(status_code=400, detail="Failed to update goal")
    
    return {"message": "Goal updated", "success": True}


@router.delete("/goal")
def delete_goal(user: dict = Depends(get_current_user)):
    """Delete active goal (and all round-ups)."""
    success = RoundUpService.delete_goal(user["id"])
    if not success:
        raise HTTPException(status_code=400, detail="Failed to delete")
    return {"message": "Goal deleted"}


@router.post("/roundup")
def record_roundup(
    request: RecordRoundupRequest,
    user: dict = Depends(get_current_user)
):
    """Record a manual round-up for a transaction."""
    if request.amount <= 0:
        raise HTTPException(status_code=400, detail="Amount must be positive")
    
    result = RoundUpService.record_roundup(
        user_id=user["id"],
        amount=request.amount,
        merchant=request.merchant,
        transaction_id=request.transaction_id,
    )
    
    if not result["success"]:
        raise HTTPException(status_code=400, detail=result.get("error"))
    
    return result


@router.post("/sweep")
def sweep_pending(user: dict = Depends(get_current_user)):
    """Confirm a real UPI transfer happened — moves the sweep cutoff to now."""
    result = RoundUpService.sweep_pending(user["id"])

    if not result["success"]:
        raise HTTPException(status_code=400, detail=result.get("error"))

    return result


@router.post("/process-all")
def process_all_transactions(user: dict = Depends(get_current_user)):
    """
    Process ALL user transactions and generate round-ups.
    Useful for initial setup or when user creates a new goal.
    """
    result = RoundUpService.process_all_transactions(user["id"])
    
    if not result["success"]:
        raise HTTPException(status_code=400, detail=result.get("error"))
    
    return result


@router.get("/history")
def get_history(
    limit: int = 20,
    user: dict = Depends(get_current_user)
):
    """Get recent round-up history."""
    roundups = RoundUpService.get_recent_roundups(user["id"], limit=limit)
    return {"roundups": roundups, "count": len(roundups)}


@router.get("/calculate/{amount}")
def calculate_roundup(
    amount: float,
    level: int = 10,
    user: dict = Depends(get_current_user)
):
    """Preview what a round-up would be for a given amount and level."""
    if level not in [10, 50, 100]:
        raise HTTPException(status_code=400, detail="Level must be 10, 50, or 100")
    
    return RoundUpService.calculate_roundup(amount, level)
