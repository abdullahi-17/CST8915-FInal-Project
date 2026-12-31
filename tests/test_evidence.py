"""Check the recorded release without accessing Azure or placing an order."""

import json
import re
import unittest
from decimal import Decimal
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]


class DeploymentEvidence(unittest.TestCase):
    def test_sales_match_checkout(self):
        evidence = json.loads(
            (ROOT / "analytics/order-39425.json").read_text(), parse_float=Decimal
        )
        before, after = evidence["before"], evidence["after"]
        order = after["order"]
        self.assertEqual(before["order"]["status"], 0)
        self.assertEqual(before["sales"], [])
        self.assertEqual(order["status"], 2)
        self.assertEqual(order["orderId"], "39425")
        self.assertEqual(before["order"]["orderId"], order["orderId"])
        self.assertEqual(before["order"]["items"], order["items"])

        expected = []
        for item in order["items"]:
            price = item["price"] * 100
            expected.append((item["productId"], item["quantity"], price, price * item["quantity"]))
        sales = after["sales"]
        self.assertEqual(len({row["id"] for row in sales}), len(sales))
        for row in sales:
            self.assertEqual(row["orderId"], order["orderId"])
            self.assertEqual(row["fulfilledAt"], order["fulfilledAt"])
        self.assertCountEqual(expected, [
            (row["productId"], row["quantity"], row["unitPriceCents"], row["revenueCents"])
            for row in sales
        ])
        # The recorded container was empty before this single order.
        self.assertCountEqual(evidence["grouped"], [
            {"productId": product, "unitsSold": units, "revenueCents": revenue}
            for product, units, _, revenue in expected
        ])
        self.assertEqual(sum(row["revenueCents"] for row in sales), 269997)

    def test_release_references(self):
        readme = (ROOT / "README.md").read_text()
        for service in ("store-front", "store-admin", "order-service", "product-service", "makeline-service"):
            manifest = (ROOT / "Deployment Files" / (service + ".yaml")).read_text()
            image = re.search(r"image:\s+abdullahi17/bestbuy-" + service + r":([a-f0-9]{40})\b", manifest)
            self.assertIsNotNone(image, service)
            reference = "[" + image[1][:8] + "](https://github.com/abdullahi-17/bestbuy-" + service + "/actions/runs/"
            self.assertIn(reference, readme)

    def test_local_document_links(self):
        for doc in [ROOT / "README.md", *ROOT.glob("docs/**/*.md"),
                    ROOT / "performance/README.md", ROOT / "monitoring/README.md"]:
            for href in re.findall(r"\]\(([^)]+)\)", doc.read_text()):
                if href.startswith(("https://", "http://")):
                    continue
                path, _, anchor = href.partition("#")
                target = doc.parent / unquote(path) if path else doc
                self.assertTrue(target.exists(), f"{doc.name} links to missing {target}")
                if anchor and target.suffix == ".md":
                    headings = re.findall(r"^#+ (.+)$", target.read_text(), re.MULTILINE)
                    slugs = [re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-") for h in headings]
                    self.assertIn(anchor, slugs, f"{doc.name} links to missing section {href}")

    def test_portfolio_assets(self):
        folder = ROOT / "docs/portfolio"
        slides = (folder / "index.html").read_text()
        self.assertEqual(slides.count("<section"), 7)
        images = re.findall(r'<img [^>]*src="([^"]+)"', slides)
        self.assertGreaterEqual(len(images), 2)
        for source in images:
            self.assertTrue((folder / source).is_file(), source)
        pdf = (folder / "RetailOps.pdf").read_bytes()
        self.assertTrue(pdf.startswith(b"%PDF-") and pdf.rstrip().endswith(b"%%EOF"))
