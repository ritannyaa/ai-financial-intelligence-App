"""
Receipt Parser Service v2 — Uses Groq Vision API
No ML Kit needed! Groq Llama Vision reads image directly.
"""

import os
import sys
import json
import base64
import re
import requests
from datetime import date
from typing import Dict, Optional

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

from backend.services.ai_service import ai_assistant

# Groq Vision model (free tier)
GROQ_VISION_MODEL = "meta-llama/llama-4-scout-17b-16e-instruct"


class ReceiptParser:
    """
    Parse receipts using Groq Vision AI — image in, structured data out!
    """

    @staticmethod
    def parse_receipt_image(base64_image: str, user_id: str) -> Dict:
        """
        Send image directly to Groq Vision. AI extracts everything.
        """
        if not base64_image or len(base64_image) < 100:
            return {'success': False, 'error': 'Invalid image data'}

        try:
            headers = {
                "Authorization": f"Bearer {os.getenv("GROQ_API_KEY")}",
                "Content-Type": "application/json",
            }
            
            prompt = """Analyze this receipt image and extract data.
Return ONLY valid JSON, no markdown, no explanation.
Format:
{
  "merchant": "Business name",
  "amount": 347.50,
  "date": "2026-07-02",
  "items_count": 3,
  "confidence": "high|medium|low"
}

Rules:
- merchant: Business name from receipt header
- amount: TOTAL amount (float, no currency symbol)  
- date: Purchase date in YYYY-MM-DD format
- items_count: Approximate number of items
- confidence: high if clear, low if unclear

If unreadable, return: {"success": false, "error": "reason"}"""

            payload = {
                "model": GROQ_VISION_MODEL,
                "messages": [
                    {
                        "role": "user",
                        "content": [
                            {"type": "text", "text": prompt},
                            {
                                "type": "image_url",
                                "image_url": {
                                    "url": f"data:image/jpeg;base64,{base64_image}"
                                }
                            }
                        ]
                    }
                ],
                "max_tokens": 300,
                "temperature": 0.1,
            }
            
            response = requests.post(
                "https://api.groq.com/openai/v1/chat/completions",
                headers=headers,
                json=payload,
                timeout=30,
            )
            
            if response.status_code != 200:
                return {
                    'success': False,
                    'error': f'AI API error: {response.status_code}',
                }
            
            result = response.json()
            content = result['choices'][0]['message']['content'].strip()
            tokens = result.get('usage', {}).get('total_tokens', 0)
            
            # Clean up markdown
            if content.startswith("```"):
                content = content.split("```")[1]
                if content.startswith("json"):
                    content = content[4:]
            content = content.strip()

            parsed = json.loads(content)
            
            # Track tokens
            ai_assistant._update_quota(user_id, tokens)
            
            if parsed.get('success') is False:
                return parsed
            
            merchant = parsed.get('merchant', 'Unknown Merchant')
            amount = float(parsed.get('amount', 0))
            parsed_date = parsed.get('date', date.today().isoformat())
            
            # Validate date
            try:
                from datetime import datetime
                datetime.strptime(parsed_date, '%Y-%m-%d')
            except (ValueError, TypeError):
                parsed_date = date.today().isoformat()
            
            if amount <= 0:
                return {'success': False, 'error': 'Could not extract amount'}
            
            return {
                'success': True,
                'merchant': merchant.strip(),
                'amount': round(amount, 2),
                'date': parsed_date,
                'items_count': int(parsed.get('items_count', 1)),
                'confidence': parsed.get('confidence', 'medium'),
                'tokens_used': tokens,
            }
        except json.JSONDecodeError:
            return {'success': False, 'error': 'AI returned invalid JSON'}
        except Exception as e:
            return {'success': False, 'error': f'Parse error: {str(e)}'}

    @staticmethod
    def parse_receipt_text(raw_text: str, user_id: str) -> Dict:
        """
        Legacy text-only parser (fallback if user provides text).
        """
        if not raw_text or len(raw_text.strip()) < 5:
            return {'success': False, 'error': 'Text too short'}

        if len(raw_text) > 2000:
            raw_text = raw_text[:2000]

        system_prompt = """You are a receipt parser. Extract data from OCR text.
Return ONLY valid JSON:
{
  "merchant": "Business name",
  "amount": 347.50,
  "date": "2026-07-02",
  "items_count": 3,
  "confidence": "high|medium|low"
}"""

        user_prompt = f"Parse this receipt:\n\n{raw_text}\n\nReturn JSON only."

        result = ai_assistant._call_groq(system_prompt, user_prompt, max_tokens=300)
        if not result["success"]:
            return {'success': False, 'error': result.get('error', 'AI failed')}

        content = result["content"].strip()
        if content.startswith("```"):
            content = content.split("```")[1]
            if content.startswith("json"):
                content = content[4:]
        content = content.strip()

        try:
            parsed = json.loads(content)
            ai_assistant._update_quota(user_id, result["tokens"])
            
            if parsed.get('success') is False:
                return parsed
            
            amount = float(parsed.get('amount', 0))
            if amount <= 0:
                return {'success': False, 'error': 'Invalid amount'}
            
            return {
                'success': True,
                'merchant': parsed.get('merchant', 'Unknown').strip(),
                'amount': round(amount, 2),
                'date': parsed.get('date', date.today().isoformat()),
                'items_count': int(parsed.get('items_count', 1)),
                'confidence': parsed.get('confidence', 'medium'),
                'tokens_used': result["tokens"],
            }
        except Exception as e:
            return {'success': False, 'error': str(e)}
