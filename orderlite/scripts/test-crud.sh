#!/usr/bin/env bash
# Usage: bash scripts/test-crud.sh http://<EC2_PUBLIC_IP>
# Runs /health + the 4 CRUD operations and prints each response (for AWS evidence screenshots).
set -euo pipefail

BASE="${1:-http://localhost}"
J='Content-Type: application/json'

step() { printf '\n=== %s ===\n' "$1"; }

step "HEALTH  GET /health"
curl -s -w '\nHTTP %{http_code}\n' "$BASE/health"

step "CREATE  POST /orders"
CREATED=$(curl -s -X POST "$BASE/orders" -H "$J" \
  -d '{"customer_name":"Razaqi","item_name":"Kopi Robusta 1kg","quantity":3,"unit_price":120000}')
echo "$CREATED"
ID=$(echo "$CREATED" | sed -n 's/.*"id":\([0-9]*\).*/\1/p')
echo "-> id baru: $ID"

step "READ    GET /orders"
curl -s -w '\nHTTP %{http_code}\n' "$BASE/orders"

step "READ    GET /orders/$ID"
curl -s -w '\nHTTP %{http_code}\n' "$BASE/orders/$ID"

step "UPDATE  PUT /orders/$ID"
curl -s -w '\nHTTP %{http_code}\n' -X PUT "$BASE/orders/$ID" -H "$J" -d '{"status":"shipped"}'

step "DELETE  DELETE /orders/$ID"
curl -s -w 'HTTP %{http_code}\n' -X DELETE "$BASE/orders/$ID"

step "CHECK   GET /orders/$ID (harus 404)"
curl -s -w '\nHTTP %{http_code}\n' "$BASE/orders/$ID"
