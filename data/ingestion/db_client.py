import os
from dotenv import load_dotenv
from supabase import create_client, Client

# Robust .env detection — works regardless of where Python is run from
_PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
_ENV_PATH = os.path.join(_PROJECT_ROOT, '.env')

load_dotenv(dotenv_path=_ENV_PATH)

SUPABASE_URL: str = os.getenv('SUPABASE_URL', '')
SUPABASE_KEY: str = os.getenv('SUPABASE_KEY', '')

if not SUPABASE_URL or not SUPABASE_KEY:
    raise ValueError(
        f"SUPABASE_URL and SUPABASE_KEY must be set in .env file\n"
        f"Looking for .env at: {_ENV_PATH}\n"
        f"File exists: {os.path.exists(_ENV_PATH)}"
    )

supabase: Client = create_client(SUPABASE_URL, SUPABASE_KEY)

if __name__ == "__main__":
    try:
        response = supabase.table('raw_transactions').select('*').limit(5).execute()
        print("✅ Supabase connection successful")
        print(f"   Records found: {len(response.data)}")
    except Exception as e:
        print(f"❌ Connection failed: {e}")