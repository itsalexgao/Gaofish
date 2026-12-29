#!/bin/bash
# Depth and test-suite measurements for plan 2 (systemd user unit gaofish-measure). 8 cores, nice 5.
# Results: $LAB/measure/<dev>_vs_<base>.json, and a line in $LAB/plan2.log.
export LAB=$HOME/gaofish-work
M="python3 $LAB/Gaofish/lab/measure.py --pairs 4 --out $LAB/measure"
log() { echo "$(date '+%F %T') $*" | tee -a "$LAB/plan2.log"; }
measure() {  # dev base
  [ -f "$LAB/measure/$1_vs_$2.json" ] && return
  log "measure start: $1 vs $2"
  $M --dev "$LAB/engines/$1" --base "$LAB/engines/$2" > "$LAB/logs/measure_$1_vs_$2.log" 2>&1
  log "measure done: $1 vs $2: $(grep -E '^(depth|wac|arasan|sts)' "$LAB/logs/measure_$1_vs_$2.log" | tr '\n' ' ')"
}
cd "$LAB/Gaofish"
measure bundle1 sf-master-a7af0dc9
BASE=sf-master-$(git rev-parse --short=8 upstream/master)
until [ -x "$LAB/engines/bundle2" ] && [ -x "$LAB/engines/$BASE" ]; do sleep 120; done
measure bundle2 "$BASE"
until [ -f "$LAB/plan2.best" ]; do sleep 300; done
[ "$(cat $LAB/plan2.best)" != bundle2 ] && measure "$(cat $LAB/plan2.best)" "$BASE"
until [ -x "$LAB/engines/bundle2-tuned" ]; do sleep 600; done
measure bundle2-tuned "$BASE"
log "measurements finished"
