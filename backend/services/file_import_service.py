"""
File Import Service — turn a user-uploaded CSV or PDF bank statement into
saved transactions.

CSV: structured parsing first (flexible column-name matching, since bank
export headers vary a lot), falling back to AI extraction if no recognizable
columns are found.

PDF: bank statement layouts vary too much for regex to be reliable, so we
extract the raw text (pdfplumber) and let the AI structure it — the same
"send it to Groq, get JSON back" pattern already used for receipt scanning.
"""

import os
import sys
import csv
import io
import re
from datetime import datetime
from typing import Dict, List, Optional

from dateutil import parser as date_parser
import pdfplumber

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
if DATA_INGESTION not in sys.path:
    sys.path.insert(0, DATA_INGESTION)

CATEGORY_MODEL_DIR = os.path.join(PROJECT_ROOT, 'ai_models', 'model_training')
if CATEGORY_MODEL_DIR not in sys.path:
    sys.path.insert(0, CATEGORY_MODEL_DIR)

from db_client import supabase
from data_cleaner import clean_merchant
from merchant_intelligence import match_merchant
from deduplicator import generate_fingerprint, is_duplicate
from category_classifier import predict_category
from backend.services.ai_service import ai_assistant

# Keeps the AI prompt within a safe token/cost budget for one request.
MAX_AI_CHARS = 12000

DATE_ALIASES = ['date', 'transaction date', 'txn date', 'value date', 'posting date']
DESC_ALIASES = ['description', 'narration', 'particulars', 'details', 'merchant', 'remarks']
DEBIT_ALIASES = ['debit', 'withdrawal', 'withdrawal amt', 'debit amount', 'debit amt']
CREDIT_ALIASES = ['credit', 'deposit', 'deposit amt', 'credit amount', 'credit amt']
AMOUNT_ALIASES = ['amount', 'amount (inr)', 'transaction amount', 'amt']


class FileImportService:
    """Parses uploaded statements into `raw_transactions` rows."""

    # ------------------------------------------------------------
    # CSV
    # ------------------------------------------------------------
    @staticmethod
    def parse_csv(content: bytes, user_id: str) -> Dict:
        try:
            text = content.decode('utf-8-sig', errors='ignore')
        except Exception:
            return {"success": False, "error": "Could not read file as text"}

        try:
            reader = csv.DictReader(io.StringIO(text))
            rows = list(reader)
            fieldnames = [f.strip().lower() for f in (reader.fieldnames or []) if f]
        except Exception as e:
            return {"success": False, "error": f"Invalid CSV: {e}"}

        if not rows:
            return {"success": False, "error": "CSV file is empty"}

        date_col = FileImportService._find_column(fieldnames, DATE_ALIASES)
        desc_col = FileImportService._find_column(fieldnames, DESC_ALIASES)
        amount_col = FileImportService._find_column(fieldnames, AMOUNT_ALIASES)
        debit_col = FileImportService._find_column(fieldnames, DEBIT_ALIASES)
        credit_col = FileImportService._find_column(fieldnames, CREDIT_ALIASES)

        parsed_rows: List[Dict] = []
        if date_col and desc_col and (amount_col or debit_col):
            for row in rows:
                normalized = {(k or '').strip().lower(): v for k, v in row.items() if k}
                txn = FileImportService._row_to_transaction(
                    normalized, date_col, desc_col, amount_col, debit_col, credit_col,
                )
                if txn:
                    parsed_rows.append(txn)

        if not parsed_rows:
            # Headers didn't match anything we recognize — let the AI read
            # the raw file instead of giving up outright.
            ai_result = FileImportService._extract_with_ai(text[:MAX_AI_CHARS], user_id)
            if not ai_result["success"]:
                return ai_result
            parsed_rows = ai_result["transactions"]

        if not parsed_rows:
            return {
                "success": False,
                "error": "No transactions could be recognized in this CSV.",
            }

        return FileImportService._save_rows(parsed_rows, user_id, source="csv")

    @staticmethod
    def _find_column(fieldnames: List[str], aliases: List[str]) -> Optional[str]:
        for alias in aliases:
            if alias in fieldnames:
                return alias
        return None

    @staticmethod
    def _row_to_transaction(
        row: Dict[str, str],
        date_col: str,
        desc_col: str,
        amount_col: Optional[str],
        debit_col: Optional[str],
        credit_col: Optional[str],
    ) -> Optional[Dict]:
        raw_date = (row.get(date_col) or '').strip()
        raw_desc = (row.get(desc_col) or '').strip()
        if not raw_date or not raw_desc:
            return None

        amount = 0.0
        if debit_col and (row.get(debit_col) or '').strip():
            amount = FileImportService._to_float(row[debit_col])
        elif amount_col and (row.get(amount_col) or '').strip():
            amount = abs(FileImportService._to_float(row[amount_col]))
        elif credit_col and (row.get(credit_col) or '').strip():
            return None  # money in, not a spend — this app tracks spending

        if amount <= 0:
            return None

        parsed_date = FileImportService._parse_date(raw_date)
        if not parsed_date:
            return None

        return {"date": parsed_date, "description": raw_desc, "amount": amount}

    @staticmethod
    def _to_float(value: str) -> float:
        cleaned = re.sub(r'[^\d.\-]', '', str(value))
        try:
            return float(cleaned) if cleaned else 0.0
        except ValueError:
            return 0.0

    @staticmethod
    def _parse_date(raw_date: str) -> Optional[str]:
        """
        Normalize a date string to YYYY-MM-DD.

        Tries a strict ISO parse first — dateutil's dayfirst=True heuristic
        silently swaps month/day on an *already* YYYY-MM-DD string (e.g.
        "2026-07-01" -> Jan 7 instead of Jul 1), which corrupts dates the AI
        extraction step already normalized. Only fall back to the flexible,
        dayfirst-aware parser for genuinely ambiguous formats like CSV
        exports ("01/07/2026").
        """
        try:
            return datetime.strptime(raw_date, '%Y-%m-%d').date().isoformat()
        except ValueError:
            pass
        try:
            return date_parser.parse(raw_date, dayfirst=True).date().isoformat()
        except Exception:
            return None

    # ------------------------------------------------------------
    # PDF
    # ------------------------------------------------------------
    @staticmethod
    def parse_pdf(content: bytes, user_id: str) -> Dict:
        try:
            text_parts = []
            with pdfplumber.open(io.BytesIO(content)) as pdf:
                for page in pdf.pages:
                    page_text = page.extract_text() or ''
                    if page_text:
                        text_parts.append(page_text)
            full_text = '\n'.join(text_parts).strip()
        except Exception as e:
            return {"success": False, "error": f"Could not read PDF: {e}"}

        if not full_text:
            return {
                "success": False,
                "error": "No readable text found in this PDF (it may be a scanned image).",
            }

        ai_result = FileImportService._extract_with_ai(full_text[:MAX_AI_CHARS], user_id)
        if not ai_result["success"]:
            return ai_result

        if not ai_result["transactions"]:
            return {"success": False, "error": "No transactions could be recognized in this PDF."}

        return FileImportService._save_rows(ai_result["transactions"], user_id, source="pdf")

    # ------------------------------------------------------------
    # SMS — a single bank/UPI alert, not a statement. Reuses the same
    # "AI reads it, JSON comes back" pipeline with a prompt tuned for a
    # one-line alert (which often has no explicit date — it's "now").
    # ------------------------------------------------------------
    @staticmethod
    def parse_sms(text: str, user_id: str) -> Dict:
        if not text or len(text.strip()) < 5:
            return {"success": False, "error": "Message is too short to parse"}

        today = datetime.now().date().isoformat()
        system_prompt = (
            'You extract a single transaction from a bank/UPI SMS alert. '
            'Return ONLY a JSON object: {"transactions": [{"date": "YYYY-MM-DD", '
            '"description": "merchant or payee", "amount": 123.45}]}. '
            f'If the message has no explicit date, use {today} (today). '
            'Only include money OUT (debited/spent/paid) — never credited, refunded, '
            'or received amounts. amount must be a positive number. '
            'If this message is not a transaction alert at all, return {"transactions": []}.'
        )
        user_prompt = f"SMS text:\n\n{text.strip()}\n\nReturn JSON only."

        ai_result = FileImportService._call_ai_for_transactions(
            system_prompt, user_prompt, user_id, max_tokens=200, default_date=today,
        )
        if not ai_result["success"]:
            return ai_result
        if not ai_result["transactions"]:
            return {"success": False, "error": "This doesn't look like a transaction alert."}

        save_result = FileImportService._save_rows(
            ai_result["transactions"], user_id, source="sms",
        )
        save_result["transaction"] = ai_result["transactions"][0]
        save_result["duplicate"] = (
            save_result["imported"] == 0 and save_result["duplicates_skipped"] > 0
        )
        return save_result

    # ------------------------------------------------------------
    # SHARED: AI extraction (always used for PDF, fallback for CSV,
    # and for SMS above — each just supplies its own prompt).
    # ------------------------------------------------------------
    @staticmethod
    def _extract_with_ai(raw_text: str, user_id: str) -> Dict:
        system_prompt = (
            'You extract transactions from bank statement text. '
            'Return ONLY a JSON object: {"transactions": [{"date": "YYYY-MM-DD", '
            '"description": "merchant or narration", "amount": 123.45}]}. '
            'Only include money OUT (debits/spends) — never salary, refunds, or deposits. '
            'amount must be a positive number. Skip lines with no clear date or amount. '
            'If nothing qualifies, return {"transactions": []}.'
        )
        user_prompt = f"Bank statement text:\n\n{raw_text}\n\nReturn JSON only."

        return FileImportService._call_ai_for_transactions(
            system_prompt, user_prompt, user_id, max_tokens=3000,
        )

    @staticmethod
    def _call_ai_for_transactions(
        system_prompt: str,
        user_prompt: str,
        user_id: str,
        max_tokens: int = 500,
        default_date: Optional[str] = None,
    ) -> Dict:
        if not ai_assistant._check_quota(user_id):
            return {
                "success": False,
                "error": "Daily AI quota exceeded. Try again tomorrow.",
            }

        result = ai_assistant._call_groq(
            system_prompt, user_prompt,
            model=ai_assistant.SMART_MODEL,
            max_tokens=max_tokens,
        )
        if not result["success"]:
            return {"success": False, "error": result.get("error", "AI extraction failed")}

        try:
            parsed = ai_assistant._parse_llm_json(result["content"])
        except Exception:
            return {"success": False, "error": "AI returned an unreadable response"}

        ai_assistant._update_quota(user_id, result["tokens"])

        cleaned: List[Dict] = []
        for t in parsed.get("transactions", []):
            desc = str(t.get("description", "")).strip()
            raw_date = str(t.get("date", "")).strip() or (default_date or "")
            try:
                amount = float(t.get("amount", 0))
            except (TypeError, ValueError):
                continue
            if not desc or not raw_date or amount <= 0:
                continue
            parsed_date = FileImportService._parse_date(raw_date) or default_date
            if not parsed_date:
                continue
            cleaned.append({"date": parsed_date, "description": desc, "amount": amount})

        return {"success": True, "transactions": cleaned, "tokens_used": result["tokens"]}

    # ------------------------------------------------------------
    # SHARED: clean, categorize, dedup, save
    # ------------------------------------------------------------
    @staticmethod
    def _save_rows(rows: List[Dict], user_id: str, source: str) -> Dict:
        saved = 0
        duplicates = 0
        failed = 0

        for row in rows:
            try:
                matched = match_merchant(row["description"]) or clean_merchant(row["description"])
                if not matched:
                    failed += 1
                    continue

                fingerprint = generate_fingerprint(matched, row["amount"], row["date"])
                if is_duplicate(fingerprint, user_id=user_id):
                    duplicates += 1
                    continue

                category = predict_category(matched)

                supabase.table('raw_transactions').insert({
                    'user_id': user_id,
                    'raw_text': matched,
                    'amount': row["amount"],
                    'category': category if category and category != 'unknown' else None,
                    'transaction_date': row["date"],
                    'source': source,
                    'processed': True,
                    'fingerprint': fingerprint,
                }).execute()
                saved += 1
            except Exception as e:
                print(f"Import row failed: {e}")
                failed += 1

        return {
            "success": True,
            "imported": saved,
            "duplicates_skipped": duplicates,
            "failed": failed,
            "total_found": len(rows),
        }
