"""Measure loopback checkout and verify redelivery through the Makeline handler."""
import argparse
import json
import os
from pathlib import Path
import statistics
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
BASELINE = HERE.parent / ".ecc/benchmarks/checkout.json"


def benchmark(services):
    order = services / "bestbuy-order-service"
    makeline = services / "bestbuy-makeline-service"
    with tempfile.TemporaryDirectory(prefix="retailops-replay-") as directory:
        fixture = Path(directory) / "deliveries.json"
        env = dict(os.environ, RETAILOPS_REPLAY_FIXTURE=str(fixture))
        data = subprocess.check_output(["node", str(HERE / "checkout.cjs"), str(order)],
                                       env=env, text=True, timeout=180)
        result = json.loads(data)
        copies = json.loads(fixture.read_text())
        if len(copies) != 2 or copies[0] != copies[1]:
            raise ValueError("Expected two matching deliveries after retry")
        output = subprocess.check_output(
            ["go", "test", "-mod=readonly", "-count=1", "-v", "-run", "^TestDeliveryRecovery$", "."],
            cwd=makeline, env=env, text=True, timeout=300)
        if "replay writes=1 accepted=1 status=2" not in output:
            raise ValueError("Missing Makeline replay verification")
        result["consumer"] = dict(storage="fakeRepo", writes=1, accepted=1, finalStatus=2)
        return result


def summary(result):
    for concurrency in [1, 10]:
        rows = [r for r in result["rounds"] if r["concurrency"] == concurrency]
        yield concurrency, {k: statistics.median(r[k] for r in rows)
                            for k in ["p50Us", "p95Us", "p99Us", "requestsPerSecond"]}


def display(result, baseline=None):
    prior = dict(summary(baseline)) if baseline else {}
    for concurrency, stats in summary(result):
        print(f"{concurrency} in flight: {stats['requestsPerSecond']} requests/s", end="")
        for field in ["p50Us", "p95Us", "p99Us"]:
            print(f"  {field[:-2]} {stats[field]/1000:.3f} ms", end="")
        if prior:
            delta = stats["p95Us"] / prior[concurrency]["p95Us"] - 1
            print(f"  p95 change {delta:+.1%}", end="")
        print()
    for event in result["recovery"]:
        print(f"{event['kind']}: {event['statuses']} in {event['recoveredUs']/1000:.3f} ms")
    print("Replay:", result["consumer"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--services", type=Path, default=HERE.parent.parent / "CST8915-Final")
    parser.add_argument("--save", type=Path, help="Write a new JSON run without replacing any file")
    parser.add_argument("--show", action="store_true", help="Summarize the recorded run only")
    args = parser.parse_args()
    baseline = json.loads(BASELINE.read_text()) if BASELINE.exists() else None
    if args.show:
        if not baseline:
            parser.error("No checkout baseline found")
        display(baseline)
    else:
        result = benchmark(args.services.resolve())
        if args.save:
            with args.save.open("x") as dest:
                json.dump(result, dest, indent=2)
                dest.write("\n")
        display(result, baseline)
