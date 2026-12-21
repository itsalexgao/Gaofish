#!/bin/bash
# Plan 2, stages 3 to 7 (run by lab/plan2.sh after S1 and S2). Logs to $LAB/plan2.log.
#  S3  SPSA of 32 search constants on the best bundle2 build: 30,000 pairs at 5+0.05, 24 workers
#  S4  tuned constants (try/bundle2-tuned) vs upstream master, STC SPRT [0,5]
#  S5  tuned vs untuned, STC SPRT [0,5], max 12,000 games. Keep the tuned values only if H1 is accepted
#  S6  final vs upstream master at 60+0.6 (Hash 64), SPRT [0,5], max 12,000 games
#  S7  final vs upstream master with 8 threads each at 10+0.1 (Hash 64), 3 games at a time, SPRT [0,5], max 4,000 games
set -uo pipefail
export LAB=$HOME/gaofish-work
REPO=$LAB/Gaofish
CONC=${CONC:-24}
B="ARCH=x86-64-sse41-popcnt COMP=gcc JOBS=8"
log() { echo "$(date '+%F %T') $*" | tee -a "$LAB/plan2.log"; }
result() { L=$(ls -t $LAB/logs/$1_vs_$2_*.log | head -1); echo "$(grep -E '^Elo|^Games|^LLR' "$L" | tail -3 | tr '\n' ' ') $(grep -E 'H0 was|H1 was' "$L" | tail -1)"; }
accepted() { L=$(ls -t $LAB/logs/$1_vs_$2_*.log | head -1); grep -q "H1 was accepted" "$L"; }
cd "$REPO"
BEST=$(cat $LAB/plan2.best)
BEST_BRANCH=try/$BEST
BASE=sf-master-$(git rev-parse --short=8 upstream/master)

# S3: tune build
if [ ! -x "$LAB/engines/tune-spsa2" ]; then
  WT=$LAB/build/tune-spsa2-src
  rm -rf "$WT"; git worktree prune
  git worktree add -f -B tune/spsa2 "$WT" "origin/$BEST_BRANCH" >/dev/null
  python3 lab/tune2.py make "$WT/src/search.cpp" "$LAB/spsa/spsa2_params.txt"
  git -C "$WT" commit -qam "SPSA 2 tune build: 32 search constants of $BEST as UCI options (lab/tune2.py)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
  git -C "$WT" push -q -f origin tune/spsa2 || log "push tune/spsa2 failed"
  git worktree remove --force "$WT"
  env $B lab/build.sh tune/spsa2 tune-spsa2 | tee -a "$LAB/plan2.log"
fi
log "S3 start: SPSA 2 on $BEST (30000 pairs at 5+0.05)"
python3 -u lab/spsa.py --engine "$LAB/engines/tune-spsa2" --params "$LAB/spsa/spsa2_params.txt" \
  --pairs 30000 --workers "$CONC" --tc 5+0.05 --state "$LAB/spsa/spsa2.json" --lab "$LAB" > "$LAB/logs/spsa2.log" 2>&1
log "S3 done: $(tail -1 $LAB/logs/spsa2.log)"

WT=$LAB/build/bundle2-tuned-src
rm -rf "$WT"; git worktree prune
git worktree add -f -B try/bundle2-tuned "$WT" "origin/$BEST_BRANCH" >/dev/null
VALS=$(python3 lab/tune2.py apply "$LAB/spsa/spsa2.json" "$WT/src/search.cpp")
git -C "$WT" commit -qam "Try: $BEST with SPSA 2 values (30k pairs at 5+0.05 on gaovyx-server)

$VALS

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
git -C "$WT" push -q -f origin try/bundle2-tuned || log "push try/bundle2-tuned failed"
git worktree remove --force "$WT"
env $B lab/build.sh try/bundle2-tuned bundle2-tuned | tee -a "$LAB/plan2.log"

log "S4 start: bundle2-tuned vs $BASE"
lab/sprt.sh bundle2-tuned "$BASE" 0 5 "$CONC" > /dev/null 2>&1
log "S4 done: $(result bundle2-tuned $BASE)"

log "S5 start: bundle2-tuned vs $BEST (max 12000 games)"
sed 's/-rounds 100000/-rounds 6000/' lab/sprt.sh > /tmp/gf43/sprt-s5.sh
bash /tmp/gf43/sprt-s5.sh bundle2-tuned "$BEST" 0 5 "$CONC" > /dev/null 2>&1
log "S5 done: $(result bundle2-tuned $BEST)"
if accepted bundle2-tuned "$BEST"; then FINAL=bundle2-tuned; else FINAL=$BEST; fi
echo "$FINAL" > $LAB/plan2.final
log "final candidate: $FINAL"

log "S6 start: $FINAL vs $BASE at 60+0.6 (max 12000 games)"
sed -e 's/-rounds 100000/-rounds 6000/' -e 's/option.Hash=16/option.Hash=64/' lab/sprt.sh > /tmp/gf43/sprt-ltc.sh
TC=60+0.6 bash /tmp/gf43/sprt-ltc.sh "$FINAL" "$BASE" 0 5 "$CONC" > /dev/null 2>&1
log "S6 done (LTC): $(result $FINAL $BASE)"

log "S7 start: $FINAL vs $BASE with 8 threads (max 4000 games)"
sed -e 's/-rounds 100000/-rounds 2000/' -e 's/option.Hash=16 option.Threads=1/option.Hash=64 option.Threads=8/' lab/sprt.sh > /tmp/gf43/sprt-smp.sh
bash /tmp/gf43/sprt-smp.sh "$FINAL" "$BASE" 0 5 3 > /dev/null 2>&1
log "S7 done (8 threads): $(result $FINAL $BASE)"
log "plan 2 finished"
