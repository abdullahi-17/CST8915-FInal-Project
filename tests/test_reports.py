"""Compare order prices and quantities with the report, independently of the sales rows."""
from decimal import Decimal
import unittest

from analytics.reports import read, reconcile, reports


class SalesReports(unittest.TestCase):
    def setUp(self):
        self.data = read("sample-week.json")

    def report(self):
        return reconcile(self.data["orders"], self.data["sales"],
                         self.data["startDate"], self.data["endDate"])

    def test_multiple_orders(self):
        report = self.report()
        lines = [line for order in self.data["orders"] if order["status"] == 2
                 for line in order["items"]]
        total = sum(line["price"] * line["quantity"] for line in lines)
        self.assertEqual(total, Decimal("8889.84"))
        self.assertEqual(report["revenueCents"], total * 100)
        self.assertEqual(report["fulfilledOrders"], 7)
        self.assertEqual(sum(p["units"] for p in report["products"]), 16)
        for key in ["categories", "products", "daily"]:
            self.assertEqual(sum(row["revenueCents"] for row in report[key]), total * 100)
        self.assertEqual([day["revenueCents"] for day in report["daily"]],
                         [162997, 139999, 0, 214996, 67996, 269997, 32999])
        self.assertEqual(report["products"][0]["productId"], 4)
        self.assertEqual(report["products"][1]["revenueCents"], 125996)

    def test_saved_azure_record(self):
        report = reports()["order-39425.json"]
        self.assertEqual(report["revenueCents"], 269997)
        self.assertEqual(report["startDate"], "2026-12-12")
        self.assertNotIn("categories", report)
        grouped = read("order-39425.json")["grouped"]
        self.assertCountEqual(grouped, [
            {"productId": p["productId"], "unitsSold": p["units"], "revenueCents": p["revenueCents"]}
            for p in report["products"]
        ])

    def test_replay_and_conflicting_duplicate(self):
        original = self.report()
        replay = self.data["sales"].pop()
        self.assertEqual(self.report(), original)
        self.data["sales"].insert(0, dict(replay, revenueCents=replay["revenueCents"]+1))
        with self.assertRaises(ValueError):
            self.report()

    def test_incomplete_or_unknown_rows(self):
        line = self.data["sales"].pop(1)
        with self.assertRaisesRegex(ValueError, "Missing sales"):
            self.report()
        self.data["sales"].append(line)
        self.data["sales"].append(dict(line, id="81008-1-0", orderId="81008"))
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            self.report()

    def test_toronto_midnight_and_empty_period(self):
        self.data["startDate"] = self.data["endDate"] = "2026-12-13"
        self.assertEqual(self.report()["revenueCents"], 32999)
        for row in [self.data["orders"][6], self.data["sales"][-2]]:
            row["fulfilledAt"] = "2026-12-14T05:00:00Z"
        self.assertEqual(self.report()["revenueCents"], 0)
        self.assertEqual(self.report()["fulfilledOrders"], 0)
        self.assertEqual(self.report()["products"], [])

    def test_inconsistent_price_and_missing_timezone(self):
        self.data["orders"][0]["items"][0]["price"] = Decimal("649.991")
        with self.assertRaisesRegex(ValueError, "whole cents"):
            self.report()
        self.data["orders"][0]["fulfilledAt"] = "2026-12-07T16:30:00"
        with self.assertRaisesRegex(ValueError, "offset"):
            self.report()
