"""
Auth Service — Verify JWT tokens from Supabase
Used to get user_id from Authorization header on every request.
"""

import os
import sys
from typing import Optional

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

DATA_INGESTION = os.path.join(PROJECT_ROOT, 'data', 'ingestion')
if DATA_INGESTION not in sys.path:
    sys.path.insert(0, DATA_INGESTION)

from db_client import supabase


def verify_token(token: str) -> Optional[dict]:
    """
    Verify a JWT token from Supabase and return user info.
    Returns None if invalid.
    """
    if not token:
        return None
    
    # Remove "Bearer " prefix if present
    if token.startswith("Bearer "):
        token = token[7:]
    
    try:
        # Supabase verifies the token and returns user
        user_response = supabase.auth.get_user(token)
        
        if user_response and user_response.user:
            return {
                "id": user_response.user.id,
                "email": user_response.user.email,
                "phone": user_response.user.phone,
                "created_at": str(user_response.user.created_at),
            }
        return None
    except Exception as e:
        print(f"Token verification failed: {e}")
        return None


def get_user_profile(user_id: str) -> Optional[dict]:
    """
    Get user profile from user_profiles table.
    """
    try:
        response = supabase.table('user_profiles').select('*').eq('id', user_id).single().execute()
        return response.data
    except Exception as e:
        print(f"Failed to get profile: {e}")
        return None


def update_user_profile(user_id: str, updates: dict) -> Optional[dict]:
    """
    Update user profile fields.
    """
    try:
        updates['updated_at'] = 'now()'
        response = supabase.table('user_profiles').update(updates).eq('id', user_id).execute()
        return response.data[0] if response.data else None
    except Exception as e:
        print(f"Failed to update profile: {e}")
        return None


if __name__ == "__main__":
    print("🔐 Auth Service Test")
    print("=" * 50)
    
    # This test requires a real JWT token from Supabase
    # For now, just verify import works
    print("✅ Auth service loaded successfully!")
    print(f"   Project root: {PROJECT_ROOT}")
    print(f"   Supabase client: {supabase}")
