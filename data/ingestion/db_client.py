import os 
from dotenv import load_dotenv
from supabase import create_client

load_dotenv(dotenv_path="/Users/yaheshsmac/ai-financial-intelligence-assistant/.env")

SUPABASE_URL=os.getenv('SUPABASE_URL')
SUPABASE_KEY=os.getenv('SUPABASE_KEY')

supabase=create_client(SUPABASE_URL,SUPABASE_KEY)

if __name__ == "__main__":
    try:
        response=supabase.table('raw_transactions').select('*').execute()
        print("Supabase connection successful")
        print(response.data)
    except Exception as e:
        print("Connection failed:", e)
