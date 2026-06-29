"""
Subscription Killer Service
Auto-detects subscriptions from transactions + AI verdict
"""

import os
import sys
from datetime import datetime, timedelta
from collections import defaultdict
from typing import Dict, List, Optional

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
if DATA_INGESTION not in sys.path:
    sys.path.insert(0, DATA_INGESTION)

from db_client import supabase


class SubscriptionKiller:
    """
    Detect and analyze recurring subscription payments.
    Get AI verdict on whether to keep/review/cancel each.
    """

    MIN_OCCURRENCES = 2  # Min transactions to consider a subscription
    
    @staticmethod
    def detect_from_transactions(user_id: str) -> List[Dict]:
        """
        Analyze user's transactions to find recurring subscription patterns.
        Returns list of detected subscriptions.
        """
        try:
            # Get all user transactions
            response = supabase.table('raw_transactions')\
                .select('raw_text, amount, transaction_date')\
                .eq('user_id', user_id)\
                .execute()
            
            if not response.data:
                return []
            
            # Group by merchant
            merchant_data = defaultdict(lambda: {
                'amounts': [],
                'dates': [],
                'count': 0,
            })
            
            for tx in response.data:
                merchant = (tx.get('raw_text') or '').strip().lower()
                if not merchant:
                    continue
                
                merchant_data[merchant]['count'] += 1
                if tx.get('amount'):
                    merchant_data[merchant]['amounts'].append(float(tx['amount']))
                if tx.get('transaction_date'):
                    merchant_data[merchant]['dates'].append(tx['transaction_date'])
            
            # Filter to recurring merchants
            subscriptions = []
            for merchant, data in merchant_data.items():
                if data['count'] < SubscriptionKiller.MIN_OCCURRENCES:
                    continue
                
                # Calculate estimated amount (avg)
                amounts = data['amounts']
                estimated = sum(amounts) / len(amounts) if amounts else 0
                
                # Calculate interval
                dates = sorted(data['dates']) if data['dates'] else []
                interval_type = 'irregular'
                if len(dates) >= 2:
                    try:
                        d1 = datetime.fromisoformat(dates[0])
                        d2 = datetime.fromisoformat(dates[-1])
                        avg_days = (d2 - d1).days / (len(dates) - 1)
                        if avg_days <= 8:
                            interval_type = 'weekly'
                        elif avg_days <= 35:
                            interval_type = 'monthly'
                        elif avg_days <= 100:
                            interval_type = 'quarterly'
                        else:
                            interval_type = 'yearly'
                    except:
                        pass
                
                # Predict next payment
                next_date = None
                if dates:
                    try:
                        last_date = datetime.fromisoformat(sorted(dates)[-1])
                        if interval_type == 'monthly':
                            next_date = (last_date + timedelta(days=30)).date().isoformat()
                        elif interval_type == 'weekly':
                            next_date = (last_date + timedelta(days=7)).date().isoformat()
                    except:
                        pass
                
                subscriptions.append({
                    'merchant': merchant,
                    'estimated_amount': round(estimated, 2),
                    'occurrences': data['count'],
                    'interval_type': interval_type,
                    'first_seen': sorted(dates)[0] if dates else None,
                    'last_seen': sorted(dates)[-1] if dates else None,
                    'next_expected_date': next_date,
                })
            
            return subscriptions
        except Exception as e:
            print(f"Detection error: {e}")
            return []
    
    @staticmethod
    def save_detected_subscriptions(
        user_id: str,
        subscriptions: List[Dict]
    ) -> Dict:
        """Save or update detected subscriptions to database."""
        saved = 0
        try:
            for sub in subscriptions:
                supabase.table('subscriptions').upsert({
                    'user_id': user_id,
                    'merchant': sub['merchant'],
                    'estimated_amount': sub['estimated_amount'],
                    'occurrences': sub['occurrences'],
                    'interval_type': sub['interval_type'],
                    'first_seen': sub['first_seen'],
                    'last_seen': sub['last_seen'],
                    'next_expected_date': sub['next_expected_date'],
                    'updated_at': datetime.now().isoformat(),
                }, on_conflict='user_id,merchant').execute()
                saved += 1
            
            return {'success': True, 'saved': saved}
        except Exception as e:
            return {'success': False, 'error': str(e)}
    
    @staticmethod
    def get_user_subscriptions(user_id: str, include_cancelled: bool = False) -> List[Dict]:
        """Get all subscriptions for a user."""
        try:
            query = supabase.table('subscriptions')\
                .select('*')\
                .eq('user_id', user_id)
            
            if not include_cancelled:
                query = query.eq('is_cancelled', False)
            
            response = query.order('estimated_amount', desc=True).execute()
            return response.data
        except Exception as e:
            print(f"Get subscriptions error: {e}")
            return []
    
    @staticmethod
    def mark_cancelled(user_id: str, subscription_id: str) -> bool:
        """Mark a subscription as cancelled by the user."""
        try:
            supabase.table('subscriptions').update({
                'is_cancelled': True,
                'cancelled_at': datetime.now().isoformat(),
            }).eq('id', subscription_id)\
              .eq('user_id', user_id)\
              .execute()
            return True
        except Exception as e:
            print(f"Cancel error: {e}")
            return False
    
    @staticmethod
    def unmark_cancelled(user_id: str, subscription_id: str) -> bool:
        """Restore a cancelled subscription."""
        try:
            supabase.table('subscriptions').update({
                'is_cancelled': False,
                'cancelled_at': None,
            }).eq('id', subscription_id)\
              .eq('user_id', user_id)\
              .execute()
            return True
        except Exception as e:
            return False
    
    @staticmethod
    def calculate_savings(user_id: str) -> Dict:
        """Calculate total potential and actual savings."""
        try:
            subs = SubscriptionKiller.get_user_subscriptions(user_id, include_cancelled=True)
            
            active_total = 0
            cancelled_total = 0
            
            for sub in subs:
                monthly = sub.get('estimated_amount', 0)
                
                # Adjust for interval
                if sub.get('interval_type') == 'weekly':
                    monthly = monthly * 4
                elif sub.get('interval_type') == 'yearly':
                    monthly = monthly / 12
                elif sub.get('interval_type') == 'quarterly':
                    monthly = monthly / 3
                
                if sub.get('is_cancelled'):
                    cancelled_total += monthly
                else:
                    active_total += monthly
            
            return {
                'monthly_active': round(active_total, 2),
                'monthly_cancelled': round(cancelled_total, 2),
                'annual_active': round(active_total * 12, 2),
                'annual_savings': round(cancelled_total * 12, 2),
                'total_active': len([s for s in subs if not s.get('is_cancelled')]),
                'total_cancelled': len([s for s in subs if s.get('is_cancelled')]),
            }
        except Exception as e:
            return {
                'monthly_active': 0,
                'monthly_cancelled': 0,
                'annual_active': 0,
                'annual_savings': 0,
                'total_active': 0,
                'total_cancelled': 0,
            }
