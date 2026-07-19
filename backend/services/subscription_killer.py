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
    MAX_AMOUNT_VARIATION = 0.15  # Charges must stay within 15% of the average

    # When merchant_intelligence.match_merchant() can't recognize a payee
    # (a person's name, an unlisted company), it falls back to the raw
    # cleaned text — which still starts with the payment rail (UPI/NEFT/
    # IMPS/RTGS). That's a sign the "merchant" is actually an unresolved
    # peer transfer, not an identified subscription service, even if it
    # recurs at a fixed amount (rent, a round-up transfer, a SIP).
    TRANSFER_RAIL_PREFIXES = {'upi', 'neft', 'imps', 'rtgs'}

    # A fixed amount on a regular cadence isn't enough on its own — a
    # landlord, a relative, or a local shop paid via saved UPI contact
    # can recur just as predictably as a real subscription. Require the
    # merchant to actually look like a subscription/membership service
    # before surfacing it, matching what users recognize as "subscriptions"
    # (streaming, music, telecom/DTH, cloud storage, fitness, memberships).
    KNOWN_SUBSCRIPTION_KEYWORDS = {
        # Streaming / OTT
        'netflix', 'prime video', 'amazon prime', 'primevideo', 'hotstar',
        'disney', 'sonyliv', 'zee5', 'voot', 'jiocinema', 'jio cinema',
        'altbalaji', 'mxplayer', 'lionsgate', 'apple tv', 'hbo', 'sunnxt',
        'aha video', 'hoichoi',
        # Music
        'spotify', 'apple music', 'gaana', 'wynk', 'jiosaavn', 'saavn',
        'youtube music', 'youtube premium', 'tidal', 'soundcloud',
        # Telecom / Internet / DTH
        'jio', 'airtel', 'vodafone', 'vi ', 'bsnl', 'tatasky', 'tata play',
        'dish tv', 'd2h', 'act fibernet', 'hathway', 'excitel',
        # Cloud storage / software / productivity
        'icloud', 'google one', 'google drive', 'google play', 'dropbox',
        'microsoft 365', 'office 365', 'onedrive', 'adobe', 'canva',
        'notion', 'github', 'chatgpt', 'openai', 'claude.ai', 'anthropic',
        # Reading / audiobooks
        'kindle', 'audible', 'scribd', 'times prime',
        # Fitness / memberships
        'cult.fit', 'cultfit', 'gold\'s gym', 'goldsgym', 'fitness',
        # Shopping / delivery memberships
        'amazon prime', 'flipkart plus', 'flipkart vip', 'swiggy one',
        'zomato gold', 'zomato pro', 'blinkit',
    }

    @staticmethod
    def detect_from_transactions(user_id: str) -> List[Dict]:
        """
        Analyze user's transactions to find recurring subscription patterns.
        Returns list of detected subscriptions.

        A subscription isn't just "the same merchant more than once" — a
        grocery store or a coffee shop you visit repeatedly would match that
        just as easily as Netflix. What actually distinguishes a
        subscription is a near-fixed charge amount billed at a regular
        cadence, so both of those are required before something is
        surfaced as a subscription.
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
                if merchant.split(' ', 1)[0] in SubscriptionKiller.TRANSFER_RAIL_PREFIXES:
                    continue

                merchant_data[merchant]['count'] += 1
                if tx.get('amount'):
                    merchant_data[merchant]['amounts'].append(float(tx['amount']))
                if tx.get('transaction_date'):
                    merchant_data[merchant]['dates'].append(tx['transaction_date'])

            # Filter to recurring merchants
            subscriptions = []
            for merchant, data in merchant_data.items():
                is_known_service = any(
                    kw in merchant
                    for kw in SubscriptionKiller.KNOWN_SUBSCRIPTION_KEYWORDS
                )
                if not is_known_service:
                    continue

                amounts = data['amounts']
                if not amounts:
                    continue
                estimated = sum(amounts) / len(amounts)
                if estimated <= 0:
                    continue

                dates = sorted(data['dates']) if data['dates'] else []

                # A single charge to a *recognized* subscription service
                # (Netflix, Spotify, Jio...) is still worth surfacing —
                # unlike an unidentified merchant, we don't need a second
                # occurrence to know what it is. There's just no billing
                # history yet to confirm the cadence, so default to
                # monthly (the common case) rather than skipping it.
                if data['count'] < SubscriptionKiller.MIN_OCCURRENCES:
                    last_date = dates[-1] if dates else None
                    next_date = None
                    if last_date:
                        try:
                            next_date = (
                                datetime.fromisoformat(last_date) + timedelta(days=30)
                            ).date().isoformat()
                        except (ValueError, TypeError):
                            pass
                    subscriptions.append({
                        'merchant': merchant,
                        'estimated_amount': round(estimated, 2),
                        'occurrences': data['count'],
                        'interval_type': 'monthly',
                        'first_seen': dates[0] if dates else None,
                        'last_seen': last_date,
                        'next_expected_date': next_date,
                    })
                    continue

                # Subscriptions charge a fixed (or near-fixed) fee each time.
                # If the amount swings around a lot, this is more likely
                # ad-hoc repeat spending (groceries, cabs, eating out) than
                # a subscription — skip it.
                amount_variation = (max(amounts) - min(amounts)) / estimated
                if amount_variation > SubscriptionKiller.MAX_AMOUNT_VARIATION:
                    continue

                if len(dates) < 2:
                    continue

                try:
                    parsed_dates = [datetime.fromisoformat(d) for d in dates]
                except (ValueError, TypeError):
                    continue

                gaps = [
                    (parsed_dates[i + 1] - parsed_dates[i]).days
                    for i in range(len(parsed_dates) - 1)
                ]
                avg_days = sum(gaps) / len(gaps)

                # Billing cycles land close to the average gap. A wide
                # spread between gaps means the merchant is showing up at
                # random, not on a subscription cadence — skip it.
                if len(gaps) > 1:
                    gap_spread = max(gaps) - min(gaps)
                    if gap_spread > max(avg_days * 0.4, 5):
                        continue

                if avg_days <= 8:
                    interval_type = 'weekly'
                elif avg_days <= 35:
                    interval_type = 'monthly'
                elif avg_days <= 100:
                    interval_type = 'quarterly'
                else:
                    interval_type = 'yearly'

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
        """
        Save or update detected subscriptions to database.

        Also prunes stale rows: `upsert` only ever adds/updates merchants
        that are still detected, so a merchant that no longer qualifies
        (e.g. one saved under an older, looser detection rule, like a
        UPI peer transfer that used to slip through) would otherwise sit
        in the table forever. Cancelled subscriptions are left alone —
        they're kept as savings history, not live detections.
        """
        saved = 0
        try:
            detected_merchants = {sub['merchant'] for sub in subscriptions}

            existing = supabase.table('subscriptions')\
                .select('id, merchant')\
                .eq('user_id', user_id)\
                .eq('is_cancelled', False)\
                .execute()
            stale_ids = [
                row['id'] for row in (existing.data or [])
                if row['merchant'] not in detected_merchants
            ]
            if stale_ids:
                supabase.table('subscriptions').delete()\
                    .in_('id', stale_ids)\
                    .execute()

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

            return {'success': True, 'saved': saved, 'pruned': len(stale_ids)}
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
