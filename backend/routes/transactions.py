import os
import sys

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
for p in [PROJECT_ROOT, DATA_INGESTION]:
    if p not in sys.path:
        sys.path.insert(0, p)

from fastapi import APIRouter, HTTPException, Query, Depends
from backend.middleware.auth_middleware import get_current_user
from typing import Optional
from pydantic import BaseModel
from db_client import supabase

router = APIRouter()


class TransactionCreate(BaseModel):
    raw_text: str
    source: str = "api"


@router.get("/", summary="Get all transactions")
def get_all_transactions(
    limit: int = Query(default=100, le=500, description="Max number of transactions"),
    source: Optional[str] = Query(default=None, description="Filter by source: csv, sms, api"),
    processed: Optional[bool] = Query(default=None, description="Filter by processed status"),
    user: dict = Depends(get_current_user),
):
    try:
        query = (
            supabase.table('raw_transactions')
            .select('*')
            .eq('user_id', user["id"])
        )
        if source:
            query = query.eq('source', source)
        if processed is not None:
            query = query.eq('processed', processed)
        query = query.order('transaction_date', desc=True).limit(limit)
        response = query.execute()
        return {
            "transactions": response.data,
            "count": len(response.data),
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/{transaction_id}", summary="Get single transaction by ID")
def get_transaction(
    transaction_id: str,
    user: dict = Depends(get_current_user),
):
    try:
        response = supabase.table('raw_transactions') \
            .select('*') \
            .eq('id', transaction_id) \
            .eq('user_id', user["id"]) \
            .execute()
        if not response.data:
            raise HTTPException(status_code=404, detail="Transaction not found")
        return response.data[0]
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.post("/", summary="Create new transaction")
def create_transaction(transaction: TransactionCreate):
    try:
        response = supabase.table('raw_transactions').insert({
            "raw_text": transaction.raw_text,
            "source": transaction.source,
            "processed": False,
        }).execute()
        return {
            "message": "Transaction saved successfully",
            "data": response.data[0] if response.data else {},
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.delete("/", summary="Delete transactions for the current user")
def delete_transactions(
    source: Optional[str] = Query(
        default=None,
        description="Only delete transactions from this source (csv, pdf, sms, receipt_scan). Omit to delete all.",
    ),
    user: dict = Depends(get_current_user),
):
    try:
        query = supabase.table('raw_transactions').delete().eq('user_id', user["id"])
        if source:
            query = query.eq('source', source)
        response = query.execute()
        return {"deleted": len(response.data)}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.delete("/{transaction_id}", summary="Delete a single transaction")
def delete_transaction(
    transaction_id: str,
    user: dict = Depends(get_current_user),
):
    try:
        response = (
            supabase.table('raw_transactions')
            .delete()
            .eq('id', transaction_id)
            .eq('user_id', user["id"])
            .execute()
        )
        if not response.data:
            raise HTTPException(status_code=404, detail="Transaction not found")
        return {"deleted": 1}
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/stats/summary", summary="Get transaction statistics")
def get_stats():
    try:
        total = supabase.table('raw_transactions').select('id').execute()
        processed = supabase.table('raw_transactions') \
            .select('id').eq('processed', True).execute()
        return {
            "total_transactions": len(total.data),
            "processed": len(processed.data),
            "unprocessed": len(total.data) - len(processed.data),
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.get("/summary/monthly", summary="Get current month spending summary")
def get_monthly_summary(user: dict = Depends(get_current_user)):
    """
    Returns aggregated spending data for the current month.
    Used by the Home tab hero card.
    """
    from datetime import date
    try:
        today = date.today()
        first_of_month = today.replace(day=1).isoformat()

        # Fetch this month's transactions with amount data
        response = (
            supabase.table('raw_transactions')
            .select('id, raw_text, amount, category, transaction_date')
            .eq('user_id', user["id"])
            .gte('transaction_date', first_of_month)
            .execute()
        )
        txs = response.data or []

        # Aggregate
        total_spent = sum((t.get('amount') or 0) for t in txs)
        transaction_count = len(txs)

        # Category breakdown
        by_category: dict[str, float] = {}
        for t in txs:
            cat = (t.get('category') or 'other').lower()
            by_category[cat] = by_category.get(cat, 0) + (t.get('amount') or 0)

        # Top merchant (by total amount)
        by_merchant: dict[str, float] = {}
        for t in txs:
            m = (t.get('raw_text') or 'Unknown').strip()
            if not m:
                continue
            by_merchant[m] = by_merchant.get(m, 0) + (t.get('amount') or 0)
        top_merchant = None
        if by_merchant:
            name, amt = max(by_merchant.items(), key=lambda kv: kv[1])
            top_merchant = {
                "name": name[0].upper() + name[1:] if name else "",
                "amount": round(amt, 2),
            }

        # Daily average
        day_of_month = today.day
        daily_avg = total_spent / day_of_month if day_of_month > 0 else 0

        return {
            "month": today.month,
            "year": today.year,
            "month_name": today.strftime("%B"),
            "total_spent": round(total_spent, 2),
            "transaction_count": transaction_count,
            "daily_average": round(daily_avg, 2),
            "top_merchant": top_merchant,
            "by_category": {k: round(v, 2) for k, v in by_category.items()},
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

