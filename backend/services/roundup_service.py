"""
Round-Up Savings Service (FIXED)
Automatically rounds transactions to nearest 10/50/100 and saves the difference.
"""

import os
import sys
from datetime import datetime, date
from typing import Dict, List, Optional
from math import ceil

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
if DATA_INGESTION not in sys.path:
    sys.path.insert(0, DATA_INGESTION)

from db_client import supabase


class RoundUpService:
    """
    Handles round-up savings math and goal tracking.
    """
    
    VALID_LEVELS = [10, 50, 100]
    
    @staticmethod
    def calculate_roundup(amount: float, level: int = 10) -> Dict:
        """Round up amount to nearest level."""
        if level not in RoundUpService.VALID_LEVELS:
            level = 10
        rounded = ceil(amount / level) * level
        roundup_saved = rounded - amount
        return {
            'original_amount': round(amount, 2),
            'rounded_amount': round(float(rounded), 2),
            'roundup_saved': round(roundup_saved, 2),
            'level': level,
        }
    
    @staticmethod
    def get_or_create_goal(user_id: str) -> Optional[Dict]:
        """Get user's active savings goal."""
        try:
            response = supabase.table('savings_goals')\
                .select('*')\
                .eq('user_id', user_id)\
                .eq('is_active', True)\
                .maybe_single()\
                .execute()
            return response.data
        except Exception as e:
            print(f"Get goal error: {e}")
            return None
    
    @staticmethod
    def create_goal(
        user_id: str,
        goal_name: str,
        goal_amount: float,
        roundup_level: int = 10,
        target_date: Optional[str] = None,
        icon: str = '🎯',
        savings_upi_id: Optional[str] = None,
        savings_upi_name: str = 'My Savings',
    ) -> Dict:
        """Create or replace savings goal (UPSERT)."""
        try:
            # Delete any existing goal first (due to unique constraint)
            supabase.table('savings_goals')\
                .delete()\
                .eq('user_id', user_id)\
                .execute()

            # Insert new goal
            response = supabase.table('savings_goals').insert({
                'user_id': user_id,
                'goal_name': goal_name,
                'goal_amount': goal_amount,
                'current_amount': 0,
                'roundup_level': roundup_level,
                'is_active': True,
                'target_date': target_date,
                'icon': icon,
                'savings_upi_id': savings_upi_id,
                'savings_upi_name': savings_upi_name,
            }).execute()

            return {'success': True, 'goal': response.data[0]}
        except Exception as e:
            return {'success': False, 'error': str(e)}
    
    @staticmethod
    def update_goal_settings(
        user_id: str,
        roundup_level: Optional[int] = None,
        goal_amount: Optional[float] = None,
        goal_name: Optional[str] = None,
        savings_upi_id: Optional[str] = None,
        savings_upi_name: Optional[str] = None,
    ) -> bool:
        """Update settings for the active goal."""
        try:
            updates = {'updated_at': datetime.now().isoformat()}
            if roundup_level and roundup_level in RoundUpService.VALID_LEVELS:
                updates['roundup_level'] = roundup_level
            if goal_amount:
                updates['goal_amount'] = goal_amount
            if goal_name:
                updates['goal_name'] = goal_name
            if savings_upi_id is not None:
                updates['savings_upi_id'] = savings_upi_id
            if savings_upi_name is not None:
                updates['savings_upi_name'] = savings_upi_name

            supabase.table('savings_goals')\
                .update(updates)\
                .eq('user_id', user_id)\
                .eq('is_active', True)\
                .execute()
            return True
        except Exception as e:
            print(f"Update settings error: {e}")
            return False
    
    @staticmethod
    def record_roundup(
        user_id: str,
        amount: float,
        merchant: Optional[str] = None,
        transaction_id: Optional[str] = None,
    ) -> Dict:
        """Record a round-up for a transaction."""
        goal = RoundUpService.get_or_create_goal(user_id)
        if not goal:
            return {'success': False, 'error': 'No active goal'}
        
        roundup = RoundUpService.calculate_roundup(amount, goal['roundup_level'])
        
        if roundup['roundup_saved'] == 0:
            return {'success': True, 'saved': 0, 'message': 'Amount already at level'}
        
        try:
            supabase.table('roundups').insert({
                'user_id': user_id,
                'goal_id': goal['id'],
                'transaction_id': transaction_id,
                'original_amount': roundup['original_amount'],
                'rounded_amount': roundup['rounded_amount'],
                'roundup_saved': roundup['roundup_saved'],
                'merchant': merchant,
            }).execute()
            
            new_current = goal['current_amount'] + roundup['roundup_saved']
            supabase.table('savings_goals')\
                .update({
                    'current_amount': new_current,
                    'updated_at': datetime.now().isoformat(),
                })\
                .eq('id', goal['id'])\
                .execute()
            
            return {
                'success': True,
                'saved': roundup['roundup_saved'],
                'new_total': round(new_current, 2),
                'goal_amount': goal['goal_amount'],
                'progress_percent': round((new_current / goal['goal_amount']) * 100, 1),
            }
        except Exception as e:
            return {'success': False, 'error': str(e)}
    
    @staticmethod
    def process_all_transactions(user_id: str) -> Dict:
        """Process all user transactions and generate round-ups."""
        goal = RoundUpService.get_or_create_goal(user_id)
        if not goal:
            return {'success': False, 'error': 'No active goal'}
        
        try:
            tx_response = supabase.table('raw_transactions')\
                .select('id, amount, raw_text')\
                .eq('user_id', user_id)\
                .gt('amount', 0)\
                .execute()
            
            transactions = tx_response.data or []
            
            existing_response = supabase.table('roundups')\
                .select('transaction_id')\
                .eq('user_id', user_id)\
                .execute()
            
            processed_ids = {
                r['transaction_id'] for r in (existing_response.data or [])
                if r.get('transaction_id')
            }
            
            total_saved = 0
            count = 0
            
            for tx in transactions:
                if tx['id'] in processed_ids:
                    continue
                result = RoundUpService.record_roundup(
                    user_id=user_id,
                    amount=tx['amount'],
                    merchant=tx.get('raw_text'),
                    transaction_id=tx['id'],
                )
                if result.get('success') and result.get('saved', 0) > 0:
                    total_saved += result['saved']
                    count += 1
            
            return {
                'success': True,
                'transactions_processed': count,
                'total_saved': round(total_saved, 2),
            }
        except Exception as e:
            return {'success': False, 'error': str(e)}
    
    @staticmethod
    def _pending_transfer(user_id: str, goal: Dict, roundups: List[Dict]) -> float:
        """Sum of roundup_saved recorded since the last confirmed UPI sweep."""
        last_swept_at = goal.get('last_swept_at')
        if not last_swept_at:
            return sum(r['roundup_saved'] for r in roundups)
        return sum(
            r['roundup_saved'] for r in roundups
            if (r.get('created_at') or '') > last_swept_at
        )

    @staticmethod
    def get_summary(user_id: str) -> Dict:
        """Get complete savings summary."""
        goal = RoundUpService.get_or_create_goal(user_id)

        if not goal:
            return {'has_goal': False, 'message': 'No active savings goal'}

        try:
            first_day = date.today().replace(day=1).isoformat()

            month_response = supabase.table('roundups')\
                .select('roundup_saved')\
                .eq('user_id', user_id)\
                .gte('created_at', first_day)\
                .execute()

            month_total = sum(r['roundup_saved'] for r in (month_response.data or []))
            month_count = len(month_response.data or [])

            all_response = supabase.table('roundups')\
                .select('roundup_saved, created_at', count='exact')\
                .eq('user_id', user_id)\
                .execute()

            all_roundups = all_response.data or []
            all_time_total = sum(r['roundup_saved'] for r in all_roundups)
            all_time_count = len(all_roundups)

            pending_transfer = RoundUpService._pending_transfer(user_id, goal, all_roundups)
            already_transferred = all_time_total - pending_transfer

            progress = (goal['current_amount'] / goal['goal_amount'] * 100) if goal['goal_amount'] > 0 else 0
            remaining = goal['goal_amount'] - goal['current_amount']

            estimated_months = None
            if month_total > 0 and remaining > 0:
                estimated_months = ceil(remaining / month_total)

            return {
                'has_goal': True,
                'goal': {
                    'id': goal['id'],
                    'name': goal['goal_name'],
                    'icon': goal.get('icon', '🎯'),
                    'target': goal['goal_amount'],
                    'current': round(goal['current_amount'], 2),
                    'remaining': round(remaining, 2),
                    'progress_percent': round(progress, 1),
                    'roundup_level': goal['roundup_level'],
                    'target_date': goal.get('target_date'),
                    'estimated_months_to_complete': estimated_months,
                    'savings_upi_id': goal.get('savings_upi_id'),
                    'savings_upi_name': goal.get('savings_upi_name') or 'My Savings',
                },
                'this_month': {
                    'total_saved': round(month_total, 2),
                    'roundup_count': month_count,
                    'avg_per_roundup': round(month_total / month_count, 2) if month_count > 0 else 0,
                },
                'all_time': {
                    'total_saved': round(all_time_total, 2),
                    'roundup_count': all_time_count,
                },
                'pending_transfer': round(pending_transfer, 2),
                'already_transferred': round(already_transferred, 2),
            }
        except Exception as e:
            return {'has_goal': True, 'error': str(e)}

    @staticmethod
    def sweep_pending(user_id: str) -> Dict:
        """Confirm a real UPI transfer happened — moves the sweep cutoff to now."""
        goal = RoundUpService.get_or_create_goal(user_id)
        if not goal:
            return {'success': False, 'error': 'No active goal'}

        try:
            all_response = supabase.table('roundups')\
                .select('roundup_saved, created_at')\
                .eq('user_id', user_id)\
                .execute()
            pending = RoundUpService._pending_transfer(user_id, goal, all_response.data or [])

            if pending <= 0:
                return {'success': True, 'swept_amount': 0}

            supabase.table('savings_goals')\
                .update({'last_swept_at': datetime.now().isoformat()})\
                .eq('id', goal['id'])\
                .execute()

            return {'success': True, 'swept_amount': round(pending, 2)}
        except Exception as e:
            return {'success': False, 'error': str(e)}
    
    @staticmethod
    def get_recent_roundups(user_id: str, limit: int = 20) -> List[Dict]:
        """Get recent round-up history."""
        try:
            response = supabase.table('roundups')\
                .select('*')\
                .eq('user_id', user_id)\
                .order('created_at', desc=True)\
                .limit(limit)\
                .execute()
            return response.data or []
        except Exception as e:
            print(f"Get roundups error: {e}")
            return []
    
    @staticmethod
    def delete_goal(user_id: str) -> bool:
        """Delete the active goal."""
        try:
            supabase.table('savings_goals')\
                .delete()\
                .eq('user_id', user_id)\
                .execute()
            return True
        except Exception as e:
            return False
