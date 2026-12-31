"""Verify recorded benchmark arithmetic without running a timing-sensitive CI job."""
import json
import unittest

from performance.run import BASELINE, summary


class CheckoutEvidence(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.runs = {
            name: json.loads((BASELINE.parent / f"{name}.json").read_text())
            for name in ("pilot", "checkout", "repeat")
        }

    def test_workload_and_latency(self):
        self.assertEqual(len({run["sourceHash"] for run in self.runs.values()}), 1)
        for name, run in self.runs.items():
            with self.subTest(run=name):
                self.assertEqual(run["totalCents"], 269997)
                self.assertEqual(run["warmupRequests"], 40)
                self.assertEqual([r["concurrency"] for r in run["rounds"]], [1, 10, 10, 1, 1, 10])
                for row in run["rounds"]:
                    samples = sorted(row["latencyUs"])
                    self.assertEqual(len(samples), 100)
                    self.assertGreater(samples[0], 0)
                    self.assertEqual(row["requests"], len(samples))
                    self.assertEqual(row["status201"], len(samples))
                    self.assertEqual(row["bytesPerResponse"], 64)
                    for p in (50, 95, 99):
                        self.assertEqual(row[f"p{p}Us"], samples[p - 1])
                    self.assertEqual(row["requestsPerSecond"], round(100_000_000 / row["wallUs"]))
                for concurrency, stats in summary(run):
                    p95s = sorted(r["p95Us"] for r in run["rounds"] if r["concurrency"] == concurrency)
                    self.assertEqual(stats["p95Us"], p95s[1])

    def test_faults_and_replay(self):
        for name, run in self.runs.items():
            with self.subTest(run=name):
                self.assertEqual([f["kind"] for f in run["recovery"]], ["catalogue-unavailable", "lost-ack"])
                for fault, count in zip(run["recovery"], (1, 2)):
                    self.assertEqual(fault["statuses"], [503, 201])
                    self.assertEqual(fault["deliveries"], count)
                    self.assertEqual(fault["distinctBodies"], 1)
                    self.assertGreater(fault["failureUs"], 0)
                    self.assertLessEqual(fault["failureUs"], fault["restoredUs"])
                    self.assertLess(fault["restoredUs"], fault["recoveredUs"])
                if name != "pilot":
                    self.assertEqual(run["consumer"], {"storage": "fakeRepo", "writes": 1,
                                                       "accepted": 1, "finalStatus": 2})
