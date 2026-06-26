import os
import sys

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
for p in [PROJECT_ROOT, DATA_INGESTION]:
    if p not in sys.path:
        sys.path.insert(0, p)

from fastapi import APIRouter, HTTPException, Query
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
):
    try:
        query = supabase.table('raw_transactions').select('*')
        if source:
            query = query.eq('source', source)
        if processed is not None:
            query = query.eq('processed', processed)
        query = query.order('timestamp', desc=True).limit(limit)
        response = query.execute()
        return {
            "transactions": response.data,
            "count": len(response.data),
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/{transaction_id}", summary="Get single transaction by ID")
def get_transaction(transaction_id: str):
    try:
        response = supabase.table('raw_transactions') \
            .select('*') \
            .eq('id', transaction_id) \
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