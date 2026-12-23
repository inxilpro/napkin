#!/bin/bash
# Fetches the US CPI (BLS series CUUR0000SA0, monthly since 1913) into a file the app
# reads: one "YYYY-MM value" line per month.
#
#   scripts/fetch-cpi.sh mac/CPI.txt
#
# The BLS API without a key returns ten years per request and allows 25 requests a day,
# so a full fetch takes about a dozen. When any request fails the file is left as it was,
# so a build falls back to the copy committed in mac/CPI.txt.
set -euo pipefail

out="${1:?usage: fetch-cpi.sh OUT}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

this_year="$(date +%Y)"
start=1913
while [ "$start" -le "$this_year" ]; do
  end=$((start + 9))
  url="https://api.bls.gov/publicAPI/v2/timeseries/data/CUUR0000SA0?startyear=$start&endyear=$end"
  if ! curl -fsS --retry 2 --max-time 30 "$url" -o "$tmp/$start.json"; then
    echo "fetch-cpi: request for $start-$end failed; keeping $out" >&2
    exit 0
  fi
  start=$((end + 1))
done

if ! python3 - "$tmp" "$tmp/CPI.txt" <<'PY'
import glob, json, sys
rows = {}
for path in glob.glob(sys.argv[1] + "/*.json"):
    d = json.load(open(path))
    if d.get("status") != "REQUEST_SUCCEEDED":
        sys.exit("fetch-cpi: " + " ".join(d.get("message", [])))
    for x in d["Results"]["series"][0]["data"]:
        p = x["period"]
        if not p.startswith("M") or p == "M13":
            continue
        try:
            rows[(int(x["year"]), int(p[1:]))] = float(x["value"])
        except ValueError:
            pass  # "-": a month with no value
if len(rows) < 1000:
    sys.exit("fetch-cpi: only %d months" % len(rows))
with open(sys.argv[2], "w") as f:
    f.write("# CPI-U, US city average, all items (BLS CUUR0000SA0)\n")
    for (y, m) in sorted(rows):
        f.write("%d-%02d %g\n" % (y, m, rows[(y, m)]))
PY
then
  echo "fetch-cpi: could not read the responses; keeping $out" >&2
  exit 0
fi
mv "$tmp/CPI.txt" "$out"
echo "fetch-cpi: $(grep -c . "$out") lines, through $(tail -1 "$out" | cut -d' ' -f1)"
