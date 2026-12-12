import json
import subprocess

regions = [
    "northcentralus",
    "westus",
    "swedencentral",
    "francecentral",
    "mexicocentral"
]


def azure_command(arguments):
    result = subprocess.run(
        ["az"] + arguments + ["--output", "json"],
        capture_output=True,
        text=True,
        check=True
    )
    return json.loads(result.stdout)


for region in regions:
    print(f"\n===== {region} =====")

    try:
        usage = azure_command([
            "vm", "list-usage",
            "--location", region
        ])

        quotas = {
            item["name"]["value"].lower():
            int(item["limit"]) - int(item["currentValue"])
            for item in usage
        }

        regional = quotas.get("cores", 0)

        print(f"Regional vCPUs available: {regional}")

        skus = azure_command([
            "vm", "list-skus",
            "--location", region,
            "--resource-type", "virtualMachines",
            "--all"
        ])

        found = False

        for sku in skus:
            if sku.get("restrictions"):
                continue

            name = sku["name"]
            family = sku.get("family", "").lower()

            if not name.startswith(("Standard_D", "Standard_E")):
                continue

            capabilities = {
                item["name"]: item["value"]
                for item in sku.get("capabilities", [])
            }

            cpu = int(capabilities.get("vCPUs", 0))
            memory = float(capabilities.get("MemoryGB", 0))
            architecture = capabilities.get("CpuArchitectureType")

            if cpu not in [2, 4]:
                continue

            if architecture == "Arm64":
                continue

            available = min(quotas.get(family, 0), regional)

            if available >= cpu:
                found = True
                nodes = available // cpu

                print(
                    f"{name} | "
                    f"{cpu} vCPU | "
                    f"{memory} GB | "
                    f"Quota for {nodes} node(s)"
                )

        if not found:
            print("No matching VM sizes with available quota.")

    except subprocess.CalledProcessError as error:
        print(error.stderr)