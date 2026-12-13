"""List public CAD rates for the RetailOps worksheet. No Azure account required."""
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import urlencode
from urllib.request import urlopen
from datetime import date
import json, re

region = "swedencentral"
filters = {
    "VM": ("armSkuName eq 'Standard_B2as_v2'","b2as"),
    "Disk": ("serviceName eq 'Storage' and skuName eq 'P6 LRS'", "p6"),
    "LB": ("serviceName eq 'Load Balancer'", "standard|rule|data processed"),
    "IP": ("serviceName eq 'Virtual Network'", "ipv4|public ip|standard ip|static ip"),
    "SB": ("serviceName eq 'Service Bus'", "basic"),
    "Cosmos": ("serviceName eq 'Azure Cosmos DB'", "serverless|data stored|data storage"),
    "Events": ("serviceName eq 'Event Hubs'", "basic"),
    "Stream": ("serviceName eq 'Stream Analytics'", "streaming unit|standard|su v2"),
}
def fetch(item):
    label, (query, match) = item
    query = f"armRegionName eq '{region}' and priceType eq 'Consumption' and {query}"
    url = "https://prices.azure.com/api/retail/prices?" + urlencode(
        {"currencyCode":"'CAD'", "$filter":query})
    rows = set()
    try:
        while url:
            with urlopen(url, timeout=35) as reply:
                data = json.load(reply)
            for x in data["Items"]:
                name = " / ".join(x[k] for k in ("productName","skuName","meterName"))
                if x["currencyCode"] != "CAD" or not re.search(match,name,re.I):
                    continue
                if re.search("spot|low priority|windows|dedicated|multi-region|backup|analytical|continuous|elastic san",name,re.I):
                    continue
                rows.add(f"{label} | {name} | {x['retailPrice']} CAD / {x['unitOfMeasure']} | tier {x['tierMinimumUnits']}")
            url = data.get("NextPageLink")
    except (OSError,ValueError,KeyError) as exc:
        return [f"{label}: lookup failed ({exc})"]
    return sorted(rows) or [label+": no matching meter, check Azure calculator"]
print(date.today(),region,"CAD")
with ThreadPoolExecutor(max_workers=4) as pool:
    for group in pool.map(fetch,filters.items()):
        print(*group,sep="\n")
