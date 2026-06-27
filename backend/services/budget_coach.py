"""
Budget Coach Service — Calculate budget progress and daily safe limits.
"""

import os
import sys
from datetime import datetime
from typing import Dict, List, Optional
from calendar import monthrange

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
if DATA_INGESTION not in sys.path:
    sys.path.insert(0, DATA_INGESTION)

from db_client import supabase


class BudgetCoach:
    """
    Core budget tracking and coaching logic.
    Calculates daily safe limits and status per category.
    """
    
    @staticmethod
    def get_current_month_year() -> tuple:
        """Get current month and year."""
        now = datetime.now()
        return now.month, now.year
    
    @staticmethod
    def get_days_in_month(month: int, year: int) -> int:
        """Get total days in given month."""
        return monthrange(year, month)[1]
    
    @staticmethod
    def calculate_progress(
        monthly_limit: float,
        spent: float,
        current_day: int,
        days_in_month: int
    ) -> Dict:
        """
        Calculate progress, daily safe limit, and status for a category.
        """
        if monthly_limit <= 0:
            return {
                "monthly_limit": monthly_limit,
                "spent": spent,
                "remaining": 0,
                "percentage_used": 0,
                "daily_ideal": 0,
                "daily_safe_limit": 0,
                "days_left": 0,
                "status": "no_budget",
                "status_emoji": "❓",
                "status_message": "No budget set",
            }
        
        # Pace calculations
        daily_ideal = monthly_limit / days_in_month
        expected_spent_by_now = daily_ideal * current_day
        percentage_used = (spent / monthly_limit) * 100
        expected_percentage = (current_day / days_in_month) * 100
        
        # Remaining
        remaining = max(0, monthly_limit - spent)
        days_left = max(1, days_in_month - current_day)
        daily_safe_limit = remaining / days_left
        
        # Status
        if spent >= monthly_limit:
            status = "over_budget"
            status_emoji = "🔴"
            status_message = "Over budget!"
        elif percentage_used > expected_percentage * 1.2:
            status = "warning"
            status_emoji = "🟡"
            status_message = "Spending fast"
        elif percentage_used > expected_percentage * 0.9:
            status = "on_track"
            status_emoji = "🟢"
            status_message = "On track"
        elif percentage_used < expected_percentage * 0.5:
            status = "under_spending"
            status_emoji = "💚"
            status_message = "Great pace!"
        else:
            status = "good"
            status_emoji = "🟢"
            status_message = "Good pace"
        
        return {
            "monthly_limit": round(monthly_limit, 2),
            "spent": round(spent, 2),
            "remaining": round(remaining, 2),
            "percentage_used": round(percentage_used, 1),
            "expected_percentage": round(expected_percentage, 1),
            "daily_ideal": round(daily_ideal, 2),
            "daily_safe_limit": round(daily_safe_limit, 2),
            "days_left": days_left,
            "status": status,
            "status_emoji": status_emoji,
            "status_message": status_message,
        }
    
    @staticmethod
    def get_user_budgets(user_id: str, month: int, year: int) -> List[Dict]:
        """Get all budgets for a user for given month."""
        try:
            response = supabase.table('budgets').select('*')\
                .eq('user_id', user_id)\
                .eq('month', month)\
                .eq('year', year)\
                .execute()
            return response.data
        except Exception as e:
            print(f"Error fetching budgets: {e}")
            return []
    
    @staticmethod
    def get_user_spending_by_category(
        user_id: str, 
        month: int, 
        year: int
    ) -> Dict[str, float]:
        """
        Get total spending per category for current month.
        Returns: {"food": 3200, "transport": 1500, ...}
        """
        try:
            # Build date range
            start_date = f"{year}-{month:02d}-01"
            days = BudgetCoach.get_days_in_month(month, year)
            end_date = f"{year}-{month:02d}-{days:02d}"
            
            response = supabase.table('raw_transactions')\
                .select('category, amount')\
                .eq('user_id', user_id)\
                .gte('transaction_date', start_date)\
                .lte('transaction_date', end_date)\
                .execute()
            
            # Aggregate by category
            spending = {}
            for tx in response.data:
                cat = tx.get('category') or 'other'
                amount = tx.get('amount') or 0
                spending[cat] = spending.get(cat, 0) + amount
            
            return spending
        except Exception as e:
            print(f"Error fetching spending: {e}")
            return {}
    
    @staticmethod
    def get_full_budget_status(user_id: str) -> Dict:
        """
        Returns complete budget status for current month.
        """
        month, year = BudgetCoach.get_current_month_year()
        days_in_month = BudgetCoach.get_days_in_month(month, year)
        current_day = datetime.now().day
        
        budgets = BudgetCoach.get_user_budgets(user_id, month, year)
        spending = BudgetCoach.get_user_spending_by_category(user_id, month, year)
        
        if not budgets:
            return {
                "has_budget": False,
                "month": month,
                "year": year,
                "current_day": current_day,
                "days_in_month": days_in_month,
                "categories": [],
                "total": None,
                "message": "No budget set for this month",
            }
        
        # Calculate per-category progress
        categories_data = []
        total_limit = 0
        total_spent = 0
        
        for budget in budgets:
            category = budget['category']
            limit = budget['monthly_limit']
            spent = spending.get(category, 0)
            
            progress = BudgetCoach.calculate_progress(
                monthly_limit=limit,
                spent=spent,
                current_day=current_day,
                days_in_month=days_in_month,
            )
            
            categories_data.append({
                "category": category,
                "is_ai_suggested": budget.get('is_ai_suggested', False),
                **progress,
            })
            
            total_limit += limit
            total_spent += spent
        
        # Overall total progress
        total_progress = BudgetCoach.calculate_progress(
            monthly_limit=total_limit,
            spent=total_spent,
            current_day=current_day,
            days_in_month=days_in_month,
        )
        
        return {
            "has_budget": True,
            "month": month,
            "year": year,
            "month_name": datetime(year, month, 1).strftime("%B"),
            "current_day": current_day,
            "days_in_month": days_in_month,
            "days_left": days_in_month - current_day,
            "categories": categories_data,
            "total": total_progress,
        }
    
    @staticmethod
    def save_budgets(
        user_id: str,
        budgets_data: Dict[str, float],
        is_ai_suggested: bool = False,
    ) -> Dict:
        """
        Save or update budgets for current month.
        budgets_data format: {"food": 5000, "transport": 2500, ...}
        """
        month, year = BudgetCoach.get_current_month_year()
        saved_count = 0
        
        try:
            for category, limit in budgets_data.items():
                if limit <= 0:
                    continue
                
                # Upsert (insert or update)
                supabase.table('budgets').upsert({
                    'user_id': user_id,
                    'category': category.lower(),
                    'monthly_limit': float(limit),
                    'month': month,
                    'year': year,
                    'is_ai_suggested': is_ai_suggested,
                    'updated_at': datetime.now().isoformat(),
                }, on_conflict='user_id,category,month,year').execute()
                
                saved_count += 1
            
            return {
                "success": True,
                "saved": saved_count,
                "month": month,
                "year": year,
            }
        except Exception as e:
            return {
                "success": False,
                "error": str(e),
            }
    
    @staticmethod
    def delete_budget(user_id: str, category: str) -> bool:
        """Delete a specific category budget for current month."""
        month, year = BudgetCoach.get_current_month_year()
        try:
            supabase.table('budgets').delete()\
                .eq('user_id', user_id)\
                .eq('category', category.lower())\
                .eq('month', month)\
                .eq('year', year)\
                .execute()
            return True
        except Exception as e:
            print(f"Delete error: {e}")
            return False
