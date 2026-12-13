"""Renew only the deployment credentials for the five course repositories."""
import base64
import json
import subprocess

def run(*args):
    return subprocess.check_output(args, text=True).strip()

ctx = "aks-retailops"
if run("kubectl","config","current-context") != ctx:
    raise SystemExit("Select aks-retailops first.")
cluster = json.loads(run("kubectl","config","view","--minify","--flatten","--raw",
                         "-o","json"))["clusters"][0]["cluster"]
api = {k:cluster[k] for k in ("server","certificate-authority-data")}
if input("Replace KUBE_CONFIG in five abdullahi-17 repos for "+api["server"]+"? [y/N] ") != "y":
    raise SystemExit("Cancelled.")
for name in ["store-front","store-admin","order-service","product-service","makeline-service"]:
    sa = "github-"+name
    token = json.loads(run("kubectl","--context",ctx,"-n","retailops","create","token",
                           sa,"--duration=24h","-o","json"))["status"]
    config = {"apiVersion":"v1","kind":"Config","current-context":"retailops",
              "clusters":[{"name":ctx,"cluster":api}],
              "users":[{"name":sa,"user":{"token":token["token"]}}],
              "contexts":[{"name":"retailops","context":{
                  "cluster":ctx,"user":sa,"namespace":"retailops"}}]}
    encoded = base64.b64encode(json.dumps(config).encode())
    subprocess.run(["gh","secret","set","KUBE_CONFIG","--repo","abdullahi-17/bestbuy-"+name],
                   input=encoded, check=True)
    print(name, "expires", token["expirationTimestamp"])
