"""Use Prometheus's own parser to check every Grafana query without a server."""
import json
from pathlib import Path
import subprocess
import tempfile

dashboard = json.loads(Path(__file__).with_name("orders.json").read_text())
rules = []
for panel in dashboard["panels"]:
    for target in panel["targets"]:
        rules.append({"record": f"dashboard_query_{len(rules)}", "expr": target["expr"]})
if not rules:
    raise SystemExit("Missing dashboard queries")
with tempfile.TemporaryDirectory() as folder:
    path = Path(folder) / "queries.yml"
    path.write_text(json.dumps({"groups": [{"name": "dashboard", "rules": rules}]}))
    subprocess.run(["promtool", "check", "rules", str(path)], check=True)
