#!/usr/bin/env bash
# End-to-end checks through the Gateway: web app served, API reachable under /api, a real analysis works.
set -euo pipefail
BASE="${1:-http://localhost:8080}"
retry() { for i in $(seq 1 30); do "$@" && return 0; sleep 2; done; return 1; }

retry curl -sf "$BASE/api/health" -o /dev/null
echo "✓ /api/health: $(curl -sf "$BASE/api/health")"

curl -sf "$BASE/" | grep -q "<title>SkillGap" && echo "✓ web app served at /"

JOB='Senior Data Engineer\nQualifications\n- Python, SQL and Snowflake\n- Kafka and Terraform experience\nWe build pipelines with Airflow.'
RES='Data engineer: Python, SQL, PostgreSQL, Airflow and dbt pipelines, Docker, GitHub Actions, Kafka streaming.'
OUT=$(curl -sf -X POST "$BASE/api/analyze" -H 'Content-Type: application/json' \
  -d "{\"job_text\": \"$JOB\", \"resume_text\": \"$RES\"}")
echo "$OUT" | python3 -c '
import json, sys
r = json.load(sys.stdin)
missing = [m["skill"] for m in r["missing"]]
assert r["family"] == "Data engineering", r["family"]
assert "Snowflake" in missing and "Terraform" in missing, missing
assert "Python" in [m["skill"] for m in r["matched"]]
fam, cov = r["family"], r["coverage"]["score"]
print(f"✓ /api/analyze: {fam}, coverage {cov}, missing {missing}")'
