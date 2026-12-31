"""Reconcile closed sets of fulfillment records and export aggregate-only reports."""
import argparse
import json
import re
from collections import Counter
from datetime import date, datetime, timedelta
from decimal import Decimal
from pathlib import Path
from zoneinfo import ZoneInfo

HERE = Path(__file__).resolve().parent
TORONTO = ZoneInfo("America/Toronto")


def read(name):
    return json.loads((HERE / name).read_text(), parse_float=Decimal)


def business_day(timestamp):
    stamp = datetime.fromisoformat(timestamp.replace("Z", "+00:00"))
    if not stamp.tzinfo:
        raise ValueError("Fulfillment time requires an offset")
    return stamp.astimezone(TORONTO).date()


def reconcile(orders, sales, start, end, names=None):
    """Every included order line must match one distinct Stream Analytics row."""
    first, last = date.fromisoformat(start), date.fromisoformat(end)
    if last < first:
        raise ValueError("Invalid date range")
    daily = {(first + timedelta(days=i)).isoformat(): 0 for i in range((last-first).days + 1)}
    expected, seen, completed = {}, set(), set()
    for order in orders:
        key = order["orderId"]
        if not isinstance(key, str) or not re.fullmatch(r"[0-9]{1,30}", key) or key in seen:
            raise ValueError("Duplicate or invalid order ID")
        seen.add(key)
        if type(order["status"]) is not int or order["status"] not in (0, 1, 2):
            raise ValueError("Invalid order status")
        if order["status"] != 2:
            continue
        day = business_day(order["fulfilledAt"])
        if not first <= day <= last:
            continue
        if not order["items"]:
            raise ValueError("Empty fulfilled order")
        completed.add(key)
        for index, item in enumerate(order["items"]):
            product, quantity = item["productId"], item["quantity"]
            if any(type(n) is not int or n < 1 for n in (product, quantity)):
                raise ValueError("Invalid order line")
            price = Decimal(str(item["price"])) * 100
            if not price.is_finite() or price < 0 or price != int(price):
                raise ValueError("Price must be whole cents")
            event_id = f"{key}-{product}-{index}"
            expected[event_id] = (key, product, quantity, int(price), int(price)*quantity,
                                  order["fulfilledAt"], item)

    unique = {}
    for sale in sales:
        if not first <= business_day(sale["fulfilledAt"]) <= last:
            continue
        event_id = sale["id"]
        fields = ("orderId", "productId", "quantity", "unitPriceCents", "revenueCents", "fulfilledAt")
        values = tuple(sale[field] for field in fields)
        if (event_id not in expected or any(type(n) is not int for n in values[1:5])
                or values != expected[event_id][:6]):
            raise ValueError(f"Unexpected or mismatched sales line {event_id}")
        unique[event_id] = values
    if missing := expected.keys() - unique.keys():
        raise ValueError(f"Missing sales lines {sorted(missing)}")

    products, categories = {}, Counter()
    complete_categories = True
    for event_id, (_, product, quantity, _, cents, timestamp) in unique.items():
        item = expected[event_id][-1]
        daily[business_day(timestamp).isoformat()] += cents
        name = item.get("name") or (names or {}).get(product) or f"Product {product}"
        row = products.setdefault(product, dict(productId=product, name=name, units=0, revenueCents=0))
        row["units"] += quantity
        row["revenueCents"] += cents
        if item.get("category"):
            categories[item["category"]] += cents
        else:
            complete_categories = False

    report = dict(currency="CAD", startDate=start, endDate=end, timeZone=TORONTO.key,
                  revenueCents=sum(daily.values()), fulfilledOrders=len(completed),
                  daily=[dict(date=d, revenueCents=c) for d, c in daily.items()],
                  products=sorted(products.values(), key=lambda p: (-p["units"], -p["revenueCents"], p["productId"])))
    if complete_categories:
        report["categories"] = [dict(category=k, revenueCents=categories[k]) for k in sorted(categories)]
    return report


def reports():
    sample = read("sample-week.json")
    saved = read("order-39425.json")
    after = saved["after"]
    day = business_day(after["order"]["fulfilledAt"]).isoformat()
    week = reconcile(sample["orders"], sample["sales"], sample["startDate"], sample["endDate"])
    archive = reconcile([after["order"]], after["sales"], day, day,
                        {1: "Apple MacBook Air M4", 4: "PlayStation 5"})
    archive["updatedAt"] = saved["checkedAt"]
    return {"sample-week.json": week, "order-39425.json": archive}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="Store Admin public/reports directory")
    parser.add_argument("--check", action="store_true", help="Fail on a stale dashboard snapshot")
    args = parser.parse_args()
    if args.directory.resolve() == HERE:
        parser.error("Keep exports separate from source records")
    for filename, report in reports().items():
        path = args.directory / filename
        if args.check:
            if json.loads(path.read_text()) != report:
                raise SystemExit(f"Stale dashboard report: {filename}")
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(report, indent=2) + "\n")
        print(filename, report["fulfilledOrders"], "orders,", report["revenueCents"], "CAD cents")
