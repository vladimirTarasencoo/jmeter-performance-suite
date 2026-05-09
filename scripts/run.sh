#!/usr/bin/env bash
# Run a JMeter test plan headless and generate the HTML dashboard.
#
# Usage:
#   scripts/run.sh smoke               # uses default duration / threads from JMX
#   scripts/run.sh load                # full 10-min load profile
#   scripts/run.sh load -Jduration=60  # short variant for fast local iteration
#
# Outputs (gitignored):
#   results-<plan>.jtl   — raw samples
#   report-<plan>/       — interactive HTML dashboard (open index.html)

set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <plan> [extra jmeter args...]" >&2
  echo "  plan must match a file under tests/<plan>.jmx" >&2
  exit 2
fi

PLAN="$1"
shift

JMX="tests/${PLAN}.jmx"
JTL="results-${PLAN}.jtl"
REPORT="report-${PLAN}"

if [[ ! -f "$JMX" ]]; then
  echo "ERROR: test plan not found: $JMX" >&2
  exit 1
fi

rm -f "$JTL"
rm -rf "$REPORT"

JMETER="${JMETER_HOME:+$JMETER_HOME/bin/jmeter}"
JMETER="${JMETER:-jmeter}"

echo "Running $PLAN with $JMETER"
"$JMETER" -n -t "$JMX" -l "$JTL" -e -o "$REPORT" "$@"

echo
echo "Done."
echo "  Raw results: $JTL"
echo "  Dashboard:   $REPORT/index.html"
