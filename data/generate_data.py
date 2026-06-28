"""
Generate realistic D2C wellness brand sample data.
Simulates a hair + health care subscription company (similar to Traya Health).
"""
import random
import csv
import os
from datetime import date, timedelta

random.seed(42)

OUT = os.path.dirname(__file__)

# ── Config ────────────────────────────────────────────────────────────────────
START_DATE = date(2023, 1, 1)
END_DATE   = date(2024, 6, 30)
N_CUSTOMERS = 2500

PRODUCTS = [
    ("P001", "Hair Growth Kit",       "Hair Care",   1799),
    ("P002", "Scalp Care Serum",      "Hair Care",    899),
    ("P003", "Anti-Hairfall Shampoo", "Hair Care",    499),
    ("P004", "Biotin Supplements",    "Supplements",  699),
    ("P005", "Multivitamin Pack",     "Supplements",  599),
    ("P006", "Protein Powder",        "Nutrition",   1299),
    ("P007", "Detox Tea",             "Wellness",     349),
    ("P008", "Sleep Support Capsules","Wellness",     799),
]

CHANNELS = ["organic_search", "paid_social", "google_ads", "referral", "direct", "influencer"]
CHANNEL_WEIGHTS = [0.28, 0.25, 0.20, 0.12, 0.10, 0.05]

CITIES = ["Mumbai", "Delhi", "Bengaluru", "Hyderabad", "Pune", "Chennai",
          "Kolkata", "Ahmedabad", "Jaipur", "Lucknow"]

PLANS = ["basic", "pro", "premium"]
PLAN_WEIGHTS = [0.55, 0.30, 0.15]

FUNNEL_EVENTS = ["page_view", "product_view", "add_to_cart", "checkout_started", "purchase"]
# Drop-off rates at each stage
FUNNEL_DROP = [0.0, 0.35, 0.45, 0.30, 0.25]

# ── Helpers ───────────────────────────────────────────────────────────────────
def rand_date(start, end):
    return start + timedelta(days=random.randint(0, (end - start).days))

def weighted_choice(options, weights):
    return random.choices(options, weights=weights, k=1)[0]

# ── Generate customers ────────────────────────────────────────────────────────
customers = []
for cid in range(1, N_CUSTOMERS + 1):
    signup = rand_date(START_DATE, END_DATE - timedelta(days=30))
    customers.append({
        "customer_id":    f"C{cid:04d}",
        "signup_date":    signup.isoformat(),
        "channel":        weighted_choice(CHANNELS, CHANNEL_WEIGHTS),
        "city":           random.choice(CITIES),
        "plan":           weighted_choice(PLANS, PLAN_WEIGHTS),
        "age_group":      random.choice(["18-24", "25-34", "35-44", "45+"]),
        "gender":         random.choice(["M", "F", "F", "F"]),  # skewed female for hair care
    })

# ── Generate orders ───────────────────────────────────────────────────────────
orders = []
oid = 1
for c in customers:
    signup = date.fromisoformat(c["signup_date"])
    # How many orders does this customer place?
    if c["plan"] == "premium":
        n_orders = random.choices([3,4,5,6,7,8], weights=[5,10,20,25,25,15])[0]
    elif c["plan"] == "pro":
        n_orders = random.choices([1,2,3,4,5], weights=[15,25,30,20,10])[0]
    else:
        n_orders = random.choices([1,2,3], weights=[50,35,15])[0]

    order_date = signup + timedelta(days=random.randint(1, 7))
    for _ in range(n_orders):
        if order_date > END_DATE:
            break
        # Pick 1-3 products per order
        n_items = random.choices([1,2,3], weights=[60,30,10])[0]
        chosen = random.sample(PRODUCTS, min(n_items, len(PRODUCTS)))
        for pid, pname, cat, price in chosen:
            discount = random.choice([0, 0, 0, 50, 100, 150]) if random.random() < 0.3 else 0
            final_price = max(price - discount, int(price * 0.7))
            orders.append({
                "order_id":    f"O{oid:06d}",
                "customer_id": c["customer_id"],
                "order_date":  order_date.isoformat(),
                "product_id":  pid,
                "product_name":pname,
                "category":    cat,
                "quantity":    random.choices([1,2], weights=[85,15])[0],
                "unit_price":  price,
                "discount":    discount,
                "final_amount":final_price,
                "status":      random.choices(
                    ["delivered", "delivered", "delivered", "cancelled", "returned"],
                    weights=[80, 80, 80, 8, 4])[0],
            })
            oid += 1
        # Next order: 25-40 days later (subscription cycle)
        order_date += timedelta(days=random.randint(22, 45))

# ── Generate funnel events ────────────────────────────────────────────────────
events = []
evid = 1
for c in customers:
    signup = date.fromisoformat(c["signup_date"])
    # Each customer generates 2-8 funnel sessions
    n_sessions = random.randint(2, 8)
    for _ in range(n_sessions):
        session_date = rand_date(signup, min(signup + timedelta(days=90), END_DATE))
        reached = True
        for stage, drop_rate in zip(FUNNEL_EVENTS, FUNNEL_DROP):
            if not reached:
                break
            events.append({
                "event_id":    f"E{evid:07d}",
                "customer_id": c["customer_id"],
                "event_date":  session_date.isoformat(),
                "event_type":  stage,
                "product_id":  random.choice(PRODUCTS)[0],
                "session_id":  f"S{evid:07d}",
            })
            evid += 1
            if stage != "purchase" and random.random() < drop_rate:
                reached = False

# ── Write CSVs ────────────────────────────────────────────────────────────────
def write_csv(name, rows, fieldnames):
    path = os.path.join(OUT, name)
    with open(path, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fieldnames)
        w.writeheader()
        w.writerows(rows)
    print(f"  ✓ {name}: {len(rows):,} rows")

print("Generating data...")
write_csv("customers.csv", customers,
    ["customer_id","signup_date","channel","city","plan","age_group","gender"])

write_csv("orders.csv", orders,
    ["order_id","customer_id","order_date","product_id","product_name",
     "category","quantity","unit_price","discount","final_amount","status"])

write_csv("events.csv", events,
    ["event_id","customer_id","event_date","event_type","product_id","session_id"])

product_rows = [{"product_id":p[0],"product_name":p[1],"category":p[2],"price":p[3]} for p in PRODUCTS]
write_csv("products.csv", product_rows,
    ["product_id","product_name","category","price"])

print("Done!")
