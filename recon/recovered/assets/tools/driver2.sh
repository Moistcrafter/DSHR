#!/bin/bash
# Usage: driver2.sh <car> <jobs.tsv> <outdir> <results.tsv>   (resumes if results exist)
CAR="$1"; JOBS="$2"; OUT="$3"; RES="$4"
BIN="$(dirname "$0")/exporter2"
if [ -s "$RES" ]; then
  start=$(( $(awk -F'\t' 'NF>=9{print $1}' "$RES" | sort -n | tail -1) + 1 ))
  echo "RESUME at seq $start"
else
  : > "$RES"
fi
[ -f "$RES.crashlog" ] || : > "$RES.crashlog"
while true; do
  before=$(awk -F'\t' 'NF>=9' "$RES" 2>/dev/null | wc -l | tr -d ' ')
  "$BIN" "$CAR" "$JOBS" "$OUT" "$RES" "$start"
  rc=$?
  if [ $rc -eq 0 ]; then
    echo "COMPLETE_CLEAN start=$start"
    break
  fi
  after=$(awk -F'\t' 'NF>=9' "$RES" 2>/dev/null | wc -l | tr -d ' ')
  if [ "$after" -le "$before" ]; then
    crashed=$start
  else
    crashed=$(awk -F'\t' 'NF>=9{print $1}' "$RES" | sort -n | tail -1)
    crashed=$((crashed+1))
  fi
  name=$(awk -F'\t' -v s="$crashed" '$1==s{print $2}' "$JOBS")
  printf '%s\t%s\tCRASH_rc%s\n' "$crashed" "$name" "$rc" >> "$RES.crashlog"
  echo "CRASH seq=$crashed name=$name rc=$rc -> resume $((crashed+1))"
  start=$((crashed+1))
done
echo "results_lines=$(awk -F'\t' 'NF>=9' "$RES" | wc -l | tr -d ' ') crash_count=$(wc -l < "$RES.crashlog" | tr -d ' ')"
