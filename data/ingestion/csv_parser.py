import csv
from datetime import datetime
from db_client import supabase

from deduplicator import generate_fingerprint,is_duplicate

def clean_row(row):
    return {
        "date": row["date"].strip(),
        "description": row["description"].strip().lower(),
        "amount": float(row["amount"].strip()),
        "fingerprint": generate_fingerprint(row["description"], row["amount"], row["date"]) 
    }

def parse_csv(file_path):
    with open (file_path,'r') as file:
        reader=csv.DictReader(file)
        
        transactions = [] 
        for row in reader:
            transactions.append(clean_row(row))  
        return transactions

def display_transactions(transactions):
    print("Total number of transactions :",len(transactions))
    for i in transactions:
        print(f"| Date:{i['date']} | Merchant:{i['description']:<12}| Amount: ₹{i['amount']:<6} fingerprint: {i['fingerprint']:<3}|")

def save_transactions(transaction):
        
        fingerprint=generate_fingerprint(
            transaction['description'],
            transaction['amount'],
            transaction['date']
        )

        if is_duplicate(fingerprint):
            print("Duplicate skipped!")
            return

        supabase.table('raw_transactions').insert({
        "raw_text": transaction['description'],
        "source":"csv",
        "processed":False,
        "fingerprint":fingerprint
    }).execute()


if __name__ == "__main__" :

    file_path="data/raw/test_transactions.csv"
    transactions=parse_csv(file_path)
    display_transactions(transactions)

    try:
        for transaction in transactions:
            save_transactions(transaction)
        print("Data is saved successfully")
    except Exception as e:
        print("Data is not saved",e)