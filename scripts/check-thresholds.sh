#!/usr/bin/env bash
# Compare a JMeter HTML dashboard's statistics.json against thresholds.json
# and exit non-zero if any gate is breached.
#
# Usage:
#   scripts/check-thresholds.sh report-smoke
#   scripts/check-thresholds.sh report-load thresholds.json

set -euo pipefail

REPORT_DIR="${1:?usage: $0 <report-dir> [thresholds-file]}"
THRESHOLDS_FILE="${2:-thresholds.json}"

STATS="$REPORT_DIR/statistics.json"

if [[ ! -f "$STATS" ]]; then
  echo "ERROR: $STATS not found. Did you run scripts/run.sh first?" >&2
  exit 1
fi
if [[ ! -f "$THRESHOLDS_FILE" ]]; then
  echo "ERROR: thresholds file $THRESHOLDS_FILE not found" >&2
  exit 1
fi

P95_MAX=$(jq -r '.p95_ms' "$THRESHOLDS_FILE")
P99_MAX=$(jq -r '.p99_ms' "$THRESHOLDS_FILE")
ERR_MAX=$(jq -r '.error_rate_pct' "$THRESHOLDS_FILE")
TPS_MIN=$(jq -r '.throughput_rps_min' "$THRESHOLDS_FILE")

# JMeter dashboard stores aggregate metrics under "Total".
P95=$(jq -r '.Total.pct2ResTime' "$STATS")
P99=$(jq -r '.Total.pct3ResTime' "$STATS")
ERR=$(jq -r '.Total.errorPct' "$STATS")
TPS=$(jq -r '.Total.throughput' "$STATS")

echo "Aggregate metrics for $REPORT_DIR:"
printf '  p95             %8s ms   (max %s)\n' "$P95" "$P95_MAX"
printf '  p99             %8s ms   (max %s)\n' "$P99" "$P99_MAX"
printf '  error rate      %8s %%   (max %s)\n' "$ERR" "$ERR_MAX"
printf '  throughput      %8s rps  (min %s)\n' "$TPS" "$TPS_MIN"

fail=0
awk -v a="$P95" -v b="$P95_MAX" 'BEGIN { exit !(a+0 > b+0) }' && { echo "FAIL: p95 $P95 > $P95_MAX"; fail=1; }
awk -v a="$P99" -v b="$P99_MAX" 'BEGIN { exit !(a+0 > b+0) }' && { echo "FAIL: p99 $P99 > $P99_MAX"; fail=1; }
awk -v a="$ERR" -v b="$ERR_MAX" 'BEGIN { exit !(a+0 > b+0) }' && { echo "FAIL: error rate $ERR%% > $ERR_MAX%%"; fail=1; }
awk -v a="$TPS" -v b="$TPS_MIN" 'BEGIN { exit !(a+0 < b+0) }' && { echo "FAIL: throughput $TPS rps < $TPS_MIN rps"; fail=1; }

if [[ $fail -eq 0 ]]; then
  echo "All thresholds passed."
fi
exit "$fail"
