"""Connect two real service handlers with a synthetic in-memory broker handoff."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path(sys.argv[1] if len(sys.argv) > 1 else "../CST8915-Final").resolve()
with tempfile.TemporaryDirectory(prefix="retailops-trace-") as folder:
    path = Path(folder) / "checkout.json"
    env = dict(os.environ, RETAILOPS_TRACE_FIXTURE=str(path))
    subprocess.run(
        ["node", "--test", "--test-name-pattern=trace context links", "test/delivery.test.js"],
        cwd=root / "bestbuy-order-service", env=env, check=True,
    )
    fixture = json.loads(path.read_text())
    span = fixture["span"]
    if fixture["envelope"]["traceparent"] != f"00-{span['trace_id']}-{span['span_id']}-01":
        sys.exit("Producer span and message properties disagree")
    test = subprocess.run(
        ["go", "test", "-mod=readonly", "-count=1", "-v", "-run", "^TestDeliveryTrace$", "."],
        cwd=root / "bestbuy-makeline-service", env=env, check=True,
        stdout=subprocess.PIPE, text=True,
    )
    print(test.stdout)
    if f"trace={span['trace_id']} checkout={span['span_id']} delivery=" not in test.stdout:
        sys.exit("No linked consumer span found")
