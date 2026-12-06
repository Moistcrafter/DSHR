#!/bin/bash
# Usage: driver.sh <car> <jobs.tsv> <outdir> <results.tsv>
CAR="$1"; JOBS="$2"; OUT="$3"; RES="$4"
BIN="$(dirname "$0")/exporter2"
: > "$RES"
: > "$RES.crashlog"
start=0
while true; do
  before=$(awk -F'\t' 'NF>=9' "$RES" 2>/dev/null | wc -l | tr -d ' ')
  "$BIN" "$CAR" "$JOBS" "$OUT" "$RES" "$start" >/tmp/exporter_$$.log 2>&1
  rc=$?
  tail -2 /tmp/exporter_$$.log
  if [ $rc -eq 0 ]; then
    echo "COMPLETE_CLEAN start=$start"
    break
  fi
  after=$(awk -F'\t' 'NF>=9' "$RES" 2>/dev/null | wc -l | tr -d ' ')
  if [ "$after" -le "$before" ]; then
    crashed=$start
  else
    crashed=$(awk -F'\t' 'NF>=9{print $1}' "$RES" | tail -1)
    crashed=$((crashed+1))
  fi
  name=$(awk -F'\t' -v s="$crashed" '$1==s{print $2}' "$JOBS")
  printf '%s\t%s\tCRASH_rc%s\n' "$crashed" "$name" "$rc" >> "$RES.crashlog"
  echo "CRASH seq=$crashed name=$name rc=$rc -> resume $((crashed+1))"
  start=$((crashed+1))
done
rm -f /tmp/exporter_$$.log
echo "results_lines=$(awk -F'\t' 'NF>=9' "$RES" | wc -l | tr -d ' ') crash_count=$(wc -l < "$RES.crashlog" | tr -d ' ')"
