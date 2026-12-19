"""Generate the raw retail CSVs used as dbt seeds.

Deterministic (fixed RNG seed), deliberately dirty so staging has something to
clean, and deliberately shaped (seasonality, a long customer tail, calibrated
stock) so a broken model cannot look fine against flat random data.

Usage:
    uv run python scripts/generate_seed_data.py
"""

from __future__ import annotations

import csv
import random
from datetime import date, datetime, timedelta
from pathlib import Path

SEED = 20241219
START_DATE = date(2024, 1, 1)
END_DATE = date(2024, 12, 31)
N_CUSTOMERS = 2500
N_ORDERS = 15000
GUEST_CHECKOUT_RATE = 0.08
RETURN_RATE = 0.03
SEEDS_DIR = Path(__file__).resolve().parents[1] / "seeds"

rng = random.Random(SEED)


# Hand-laid data tables: the grid reads as a table, and the formatter would
# explode it to one element per line. Kept unformatted until the marker below.
# fmt: off

# store_id, name, region, city, country, store_type, opened_date
STORES = [
    ("ST001", "Amsterdam Centraal", "North", "Amsterdam", "NL", "flagship", "2015-03-01"),
    ("ST002", "Rotterdam Blaak", "North", "Rotterdam", "NL", "standard", "2016-09-15"),
    ("ST003", "Utrecht Hoog Catharijne", "North", "Utrecht", "NL", "standard", "2017-05-20"),
    ("ST004", "Eindhoven Centrum", "South", "Eindhoven", "NL", "standard", "2018-11-02"),
    ("ST005", "Antwerpen Meir", "South", "Antwerp", "BE", "flagship", "2016-04-11"),
    ("ST006", "Brussel Toison d'Or", "South", "Brussels", "BE", "standard", "2019-02-28"),
    ("ST007", "Gent Korenmarkt", "South", "Ghent", "BE", "compact", "2020-07-07"),
    ("ST008", "Koln Schildergasse", "East", "Cologne", "DE", "flagship", "2014-08-19"),
    ("ST009", "Dusseldorf Ko", "East", "Dusseldorf", "DE", "standard", "2017-10-05"),
    ("ST010", "Hamburg Monckebergstrasse", "East", "Hamburg", "DE", "standard", "2019-06-14"),
    ("ST011", "Paris Rivoli", "West", "Paris", "FR", "flagship", "2013-12-01"),
    ("ST012", "Lyon Part-Dieu", "West", "Lyon", "FR", "compact", "2021-03-22"),
]

# category, subcategory, brands, cost floor, cost ceiling, markup
CATEGORY_TREE = [
    ("Electronics", "Audio", ["Nova", "Akustik", "Pulse"], 18.0, 140.0, 1.75),
    ("Electronics", "Wearables", ["Nova", "Kinetic"], 35.0, 210.0, 1.85),
    ("Home & Kitchen", "Cookware", ["Hearth", "Copperline"], 9.0, 95.0, 2.10),
    ("Home & Kitchen", "Small Appliances", ["Hearth", "Volt"], 22.0, 160.0, 1.90),
    ("Apparel", "Outerwear", ["Northbound", "Fieldcraft"], 28.0, 180.0, 2.40),
    ("Apparel", "Footwear", ["Northbound", "Stride"], 20.0, 120.0, 2.30),
    ("Grocery", "Coffee & Tea", ["Daybreak", "Roastery No.4"], 3.0, 22.0, 1.65),
    ("Grocery", "Snacks", ["Daybreak", "Fieldcraft"], 1.0, 9.0, 1.55),
]

PRODUCT_NOUNS = {
    "Audio": ["Earbuds", "Headphones", "Speaker", "Soundbar"],
    "Wearables": ["Fitness Band", "Smartwatch", "Sleep Tracker"],
    "Cookware": ["Frying Pan", "Saucepan", "Dutch Oven", "Knife Set"],
    "Small Appliances": ["Kettle", "Toaster", "Blender", "Coffee Machine"],
    "Outerwear": ["Rain Jacket", "Parka", "Fleece", "Windbreaker"],
    "Footwear": ["Trail Runner", "Walking Boot", "Sneaker"],
    "Coffee & Tea": ["Espresso Beans", "Filter Coffee", "Green Tea", "Chai Blend"],
    "Snacks": ["Oat Bar", "Mixed Nuts", "Dark Chocolate", "Rice Crackers"],
}

FIRST_NAMES = [
    "Sanne", "Daan", "Emma", "Lucas", "Lotte", "Sem", "Fenna", "Bram", "Julia", "Finn",
    "Noor", "Milan", "Sara", "Thijs", "Lieke", "Jasper", "Maud", "Ruben", "Isa", "Koen",
    "Camille", "Hugo", "Lea", "Louis", "Chloe", "Anton", "Greta", "Felix", "Mila", "Jonas",
]
LAST_NAMES = [
    "de Vries", "Jansen", "Bakker", "Visser", "Smit", "Meijer", "Mulder", "Bos", "Peeters",
    "Maes", "Willems", "Claes", "Schmidt", "Mueller", "Fischer", "Weber", "Martin", "Bernard",
    "Dubois", "Moreau",
]
LOYALTY_TIERS = ["bronze", "silver", "gold", "platinum"]
CHANNELS = ["in_store", "online", "click_and_collect"]
PAYMENT_METHODS = ["card", "cash", "ideal", "paypal", "gift_card"]
# fmt: on


def write_csv(name: str, header: list[str], rows: list[list]) -> None:
    path = SEEDS_DIR / f"{name}.csv"
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)
    print(f"  {path.relative_to(SEEDS_DIR.parent)}: {len(rows)} rows")


def money(value: float) -> str:
    return f"{value:.2f}"


def build_stores() -> list[list]:
    return [list(store) for store in STORES]


def build_products() -> tuple[list[list], dict[str, dict]]:
    rows: list[list] = []
    catalog: dict[str, dict] = {}
    counter = 0
    for category, subcategory, brands, cost_lo, cost_hi, markup in CATEGORY_TREE:
        for noun in PRODUCT_NOUNS[subcategory]:
            for brand in brands:
                counter += 1
                product_id = f"P{counter:04d}"
                unit_cost = round(rng.uniform(cost_lo, cost_hi), 2)
                list_price = round(unit_cost * markup, 2)
                # Inconsistent on purpose: staging normalises it.
                raw_category = category.upper() if counter % 7 == 0 else category
                rows.append(
                    [
                        product_id,
                        f"{brand} {noun}",
                        raw_category,
                        subcategory,
                        brand,
                        money(unit_cost),
                        money(list_price),
                        "true" if counter % 23 != 0 else "false",
                    ]
                )
                catalog[product_id] = {
                    "list_price": list_price,
                    "unit_cost": unit_cost,
                    "category": category,
                }
    return rows, catalog


def build_customers() -> list[list]:
    rows: list[list] = []
    for index in range(1, N_CUSTOMERS + 1):
        customer_id = f"C{index:05d}"
        first = rng.choice(FIRST_NAMES)
        last = rng.choice(LAST_NAMES)
        local_part = f"{first}.{last}".lower().replace(" ", "")
        email = f"{local_part}{index}@example.com"
        if index % 3 == 0:
            email = email.upper()
        if index % 11 == 0:
            email = f"  {email} "
        signup = START_DATE - timedelta(days=rng.randint(0, 1400))
        birth = date(rng.randint(1955, 2004), rng.randint(1, 12), rng.randint(1, 28))
        store = rng.choice(STORES)
        rows.append(
            [
                customer_id,
                first,
                last,
                email,
                signup.isoformat(),
                rng.choices(LOYALTY_TIERS, weights=[50, 28, 16, 6])[0],
                birth.isoformat(),
                store[3],
                store[4],
            ]
        )
    return rows


def seasonality(day: date) -> float:
    """Weekend uplift plus a December peak and a January trough."""
    factor = 1.45 if day.weekday() >= 5 else 1.0
    # fmt: off
    monthly = {1: 0.75, 2: 0.8, 3: 0.95, 4: 1.0, 5: 1.05, 6: 1.0,
               7: 1.1, 8: 1.05, 9: 0.95, 10: 1.0, 11: 1.25, 12: 1.6}
    # fmt: on
    return factor * monthly[day.month]


def build_sales(catalog: dict[str, dict]) -> tuple[list[list], list[list]]:
    product_ids = list(catalog)
    customer_ids = [f"C{index:05d}" for index in range(1, N_CUSTOMERS + 1)]

    # Heavy-tailed, so dim_customer's recency segments mean something.
    propensity = [rng.paretovariate(1.4) for _ in customer_ids]

    total_days = (END_DATE - START_DATE).days + 1
    days = [START_DATE + timedelta(days=offset) for offset in range(total_days)]
    order_days = rng.choices(days, weights=[seasonality(day) for day in days], k=N_ORDERS)
    order_days.sort()
    order_customers = rng.choices(customer_ids, weights=propensity, k=N_ORDERS)

    orders: list[list] = []
    lines: list[list] = []
    line_counter = 0

    for index, day in enumerate(order_days, start=1):
        order_id = f"O{index:06d}"
        store = rng.choice(STORES)
        customer_id = "" if rng.random() < GUEST_CHECKOUT_RATE else order_customers[index - 1]
        order_ts = datetime(
            day.year,
            day.month,
            day.day,
            rng.randint(8, 21),
            rng.randint(0, 59),
            rng.randint(0, 59),
        )
        status = rng.choices(["completed", "cancelled", "pending"], weights=[94, 4, 2])[0]
        orders.append(
            [
                order_id,
                store[0],
                customer_id,
                order_ts.strftime("%Y-%m-%d %H:%M:%S"),
                rng.choices(CHANNELS, weights=[60, 30, 10])[0],
                rng.choice(PAYMENT_METHODS),
                status,
                "EUR",
            ]
        )

        for _ in range(rng.choices([1, 2, 3, 4, 5], weights=[42, 28, 16, 9, 5])[0]):
            line_counter += 1
            product_id = rng.choice(product_ids)
            list_price = catalog[product_id]["list_price"]
            quantity = rng.choices([1, 2, 3, 4], weights=[64, 22, 9, 5])[0]
            discount_rate = rng.choices([0.0, 0.05, 0.10, 0.20], weights=[70, 14, 11, 5])[0]
            gross = round(list_price * quantity, 2)
            discount = round(gross * discount_rate, 2)
            net = round(gross - discount, 2)
            tax = round(net * 0.21, 2)
            returned = status == "completed" and rng.random() < RETURN_RATE
            lines.append(
                [
                    f"OL{line_counter:07d}",
                    order_id,
                    product_id,
                    quantity,
                    money(list_price),
                    money(discount),
                    money(tax),
                    "true" if returned else "false",
                ]
            )

    return orders, lines


def build_inventory(product_ids: list[str], orders: list[list], lines: list[list]) -> list[list]:
    """Weekly on-hand snapshots for the last 8 Mondays, sized as days of cover
    against each product's actual sell-through in each store."""
    store_by_order = {order[0]: order[1] for order in orders}
    units_sold: dict[tuple[str, str], int] = {}
    for line in lines:
        key = (store_by_order[line[1]], line[2])
        units_sold[key] = units_sold.get(key, 0) + int(line[3])

    last_monday = END_DATE - timedelta(days=END_DATE.weekday())
    snapshot_dates = [last_monday - timedelta(weeks=offset) for offset in range(7, -1, -1)]

    rows: list[list] = []
    for snapshot_date in snapshot_dates:
        for store in STORES:
            for product_id in product_ids:
                daily_demand = max(0.05, units_sold.get((store[0], product_id), 0) / 365.0)
                cover_days = max(0.0, rng.gauss(30.0, 14.0))
                on_hand = max(0, round(daily_demand * cover_days))
                reorder_point = max(1, round(daily_demand * 10))
                rows.append(
                    [snapshot_date.isoformat(), store[0], product_id, on_hand, reorder_point]
                )
    return rows


def main() -> None:
    print(f"Generating seeds into {SEEDS_DIR} (rng seed {SEED})")

    write_csv(
        "erp_stores",
        ["store_id", "store_name", "region", "city", "country_code", "store_type", "opened_date"],
        build_stores(),
    )

    product_rows, catalog = build_products()
    write_csv(
        "erp_products",
        [
            "product_id",
            "product_name",
            "category",
            "subcategory",
            "brand",
            "unit_cost_amount",
            "list_price_amount",
            "is_active",
        ],
        product_rows,
    )

    write_csv(
        "crm_customers",
        [
            "customer_id",
            "first_name",
            "last_name",
            "email",
            "signup_date",
            "loyalty_tier",
            "birth_date",
            "city",
            "country_code",
        ],
        build_customers(),
    )

    orders, lines = build_sales(catalog)
    write_csv(
        "pos_sales",
        [
            "order_id",
            "store_id",
            "customer_id",
            "order_ts",
            "channel",
            "payment_method",
            "order_status",
            "currency_code",
        ],
        orders,
    )
    write_csv(
        "pos_sales_lines",
        [
            "order_line_id",
            "order_id",
            "product_id",
            "quantity",
            "unit_price_amount",
            "discount_amount",
            "tax_amount",
            "is_returned",
        ],
        lines,
    )

    write_csv(
        "erp_inventory_snapshots",
        ["snapshot_date", "store_id", "product_id", "quantity_on_hand", "reorder_point"],
        build_inventory(list(catalog), orders, lines),
    )

    print("Done. Load them with: uv run dbt seed")


if __name__ == "__main__":
    main()
