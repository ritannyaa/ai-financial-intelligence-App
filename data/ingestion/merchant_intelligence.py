from fuzzywuzzy import fuzz,process
from data_cleaner import clean_merchant

KNOWN_MERCHANTS = [
    "swiggy", "uber", "amazon", "netflix",
    "zomato", "spotify", "flipkart", "dominos",
    "bigbazaar", "gym", "bookstore", "coffeeshop"
]

def match_merchant(raw_name):
    cleaned = clean_merchant(raw_name)
    result = process.extractOne(cleaned, KNOWN_MERCHANTS, scorer=fuzz.partial_ratio)
    if result and result[1] >= 80:
        return result[0]
    return cleaned

if __name__ == "__main__":

    test_name = ["SWIGGYBLR", "SWIGGY*PAYMENT", "UBER INDIA", "Amazon@India", "NETFLIX.COM", "ZOMATO ORDER"]
    for raw_name in test_name:
        match_merchant(raw_name)
        print(f"{raw_name} → {match_merchant(raw_name)}")