import re 
def clean_merchant(merchant_name):       # it will remove the @,1  ,S-s,etc...
    text=re.sub(r'[^a-z0-9\s]'," ",merchant_name.lower()).strip()
    merchant_name=re.sub(r'\s+', ' ', text)
    return merchant_name

if __name__ == "__main__":
    test_merchants = [
        "SWIGGY*PAYMENT",
        "SWIGGYBLR",
        "Amazon@India",
        "UBER   INDIA",
        "Zomato#ORDER"
    ]
    for merchant in test_merchants:
        print(f"{merchant} → {clean_merchant(merchant)}")