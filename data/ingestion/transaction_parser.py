print("File is running!")
import re
from db_client import supabase

AMOUNT_PATTERN=r"₹\d+"
DATE_PATTERN=r"\d{2}-\d{2}-\d{4}"
MERCHANT_PATTERN=r"(?:to|at)\s+(\w+)"

def parse_sms(sms_text):

    SMS_AMOUNT=re.search(AMOUNT_PATTERN,sms_text)
    SMS_DATE=re.search(DATE_PATTERN,sms_text)
    SMS_MERCHANT=re.search(MERCHANT_PATTERN,sms_text)

    amount=SMS_AMOUNT.group() if SMS_AMOUNT else None
    date=SMS_DATE.group() if SMS_DATE else None
    merchant=SMS_MERCHANT.group(1) if SMS_MERCHANT else None

    return{
        "amount":amount,
        "date":date,
        "merchant":merchant
    }

if __name__=="__main__":

    sms_text="Paid ₹350 to Swiggy via UPI on 21-03-2026"
    result=parse_sms(sms_text)
    print(result)