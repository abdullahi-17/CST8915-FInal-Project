"""Create the namespace's read-only image pull Secret without writing a token to disk."""
import base64
import getpass
import json
import subprocess

if subprocess.check_output(["kubectl","config","current-context"],text=True).strip() != "aks-retailops":
    raise SystemExit("Select aks-retailops first.")
user = input("Docker Hub username [abdullahi17]: ").strip() or "abdullahi17"
token = getpass.getpass("Read-only Docker Hub token: ")
if not token:
    raise SystemExit("Missing token.")
auth = base64.b64encode(f"{user}:{token}".encode()).decode()
config = {"auths": {"https://index.docker.io/v1/": {"auth": auth}}}
secret = {"apiVersion":"v1","kind":"Secret","type":"kubernetes.io/dockerconfigjson",
          "metadata":{"name":"dockerhub-secret","namespace":"retailops"},
          "stringData":{".dockerconfigjson":json.dumps(config)}}
subprocess.run(["kubectl","--context","aks-retailops","create","-f","-"],
               input=json.dumps(secret),text=True,check=True)
