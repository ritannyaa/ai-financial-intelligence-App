import hashlib
from db_client import supabase

def generate_fingerprint(merchant,amount,date):
    text=merchant+str(amount)+date
    fingerprint=hashlib.sha512(text.encode()).hexdigest()
    return fingerprint

def is_duplicate(fingerprint):
    
    response = supabase.table('raw_transactions')\
    .select('id')\
    .eq('fingerprint', fingerprint)\
    .execute()
    if (len(response.data)>0):
        return True
    else:
        return False