#!/usr/bin/env bash

set -euo pipefail

account_name="$1"
resource_group_name="$2"
database_name="$3"
container_name="$4"
seed_file="$5"

if ! command -v az >/dev/null 2>&1; then
  echo "Azure CLI (az) is required to seed Cosmos DB." >&2
  exit 1
fi

if [[ ! -f "$seed_file" ]]; then
  echo "Seed file not found: $seed_file" >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required to seed Cosmos DB." >&2
  exit 1
fi

endpoint="$(az cosmosdb show \
  --name "$account_name" \
  --resource-group "$resource_group_name" \
  --query documentEndpoint \
  --output tsv)"

primary_key="$(az cosmosdb keys list \
  --name "$account_name" \
  --resource-group "$resource_group_name" \
  --query primaryMasterKey \
  --output tsv)"

if [[ -z "$endpoint" || -z "$primary_key" ]]; then
  echo "Unable to retrieve Cosmos DB endpoint or primary key." >&2
  exit 1
fi

python3 - "$endpoint" "$primary_key" "$database_name" "$container_name" "$seed_file" <<'PY'
import base64
import hashlib
import hmac
import json
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone

endpoint, primary_key, database_name, container_name, seed_file = sys.argv[1:6]

with open(seed_file, encoding="utf-8") as file:
    documents = json.load(file)

if isinstance(documents, dict):
    documents = [documents]

if not isinstance(documents, list) or not documents:
    raise SystemExit("Seed file must contain a document or a non-empty list of documents.")

verb = "post"
resource_type = "docs"
resource_link = f"dbs/{database_name}/colls/{container_name}"

for document in documents:
    partition_key_value = document.get("id")
    if not partition_key_value:
        raise SystemExit("Each seed document must contain a non-empty id field.")

    x_ms_date = datetime.now(timezone.utc).strftime("%a, %d %b %Y %H:%M:%S GMT").lower()
    payload = json.dumps(document, ensure_ascii=False).encode("utf-8")

    string_to_sign = f"{verb}\n{resource_type}\n{resource_link}\n{x_ms_date}\n\n"
    signature = base64.b64encode(
        hmac.new(
            base64.b64decode(primary_key),
            string_to_sign.encode("utf-8"),
            hashlib.sha256,
        ).digest()
    ).decode("utf-8")
    authorization = urllib.parse.quote(f"type=master&ver=1.0&sig={signature}", safe="")

    request = urllib.request.Request(
        url=f"{endpoint}{resource_link}/docs",
        data=payload,
        method="POST",
        headers={
            "Authorization": authorization,
            "x-ms-date": x_ms_date,
            "x-ms-version": "2018-12-31",
            "x-ms-documentdb-is-upsert": "true",
            "x-ms-documentdb-partitionkey": json.dumps([partition_key_value]),
            "Content-Type": "application/json",
        },
    )

    try:
        with urllib.request.urlopen(request) as response:
            if response.status not in {200, 201}:
                raise SystemExit(f"Unexpected Cosmos DB response status: {response.status}")
    except urllib.error.HTTPError as error:
        error_body = error.read().decode("utf-8", errors="replace")
        raise SystemExit(f"Cosmos DB upsert failed: {error.code} {error.reason}: {error_body}")
PY

echo "Cosmos DB seed applied to container $container_name."
