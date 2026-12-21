#!/bin/bash
# Gaofish plan 2 on gaovyx-server (systemd user unit gaofish-plan2). Every stage logs to $LAB/plan2.log.
#  S1  bundle2 (latest upstream master + 17 unmerged green Fishtest patches) vs upstream master, STC SPRT [0,5]
#  S2  net check: bundle2 with nn-c4ea7c94357a vs bundle2 with nn-010925df405f, STC SPRT [0,5], max 8000 games
#  S3+ lab/plan2-stage3.sh (bigger SPSA on the bundle, then STC, LTC 60+0.6 and 8-thread checks)
set -uo pipefail
export LAB=$HOME/gaofish-work
REPO=$LAB/Gaofish
CONC=${CONC:-24}
B="ARCH=x86-64-sse41-popcnt COMP=gcc JOBS=8"
log() { echo "$(date '+%F %T') $*" | tee -a "$LAB/plan2.log"; }
cd "$REPO"

while systemctl --user is-active --quiet gaofish-spsa1-verify-resume; do sleep 120; done
log "spsa1 verify finished: $(grep -E 'H0 was|H1 was' $LAB/logs/spsa1-tuned_vs_sf-master-a7af0dc9_20261220-0800.resume.log | tail -1)"

git fetch -q upstream; git fetch -q origin
MASTER=$(git rev-parse --short=8 upstream/master)
BASE=sf-master-$MASTER
[ -x "$LAB/engines/$BASE" ] || env $B lab/build.sh upstream/master "$BASE" | tee -a "$LAB/plan2.log"
env $B lab/build.sh origin/try/bundle2 bundle2 | tee -a "$LAB/plan2.log"

log "S1 start: bundle2 vs $BASE"
lab/sprt.sh bundle2 "$BASE" 0 5 "$CONC" > /dev/null 2>&1
L=$(ls -t $LAB/logs/bundle2_vs_${BASE}_*.log | head -1)
log "S1 done: $(grep -E '^Elo|^Games|^LLR' "$L" | tail -3 | tr '\n' ' ') $(grep -E 'H0 was|H1 was' "$L" | tail -1)"

# S2: same code, the newest green net
NET=nn-c4ea7c94357a.nnue
[ -f "$LAB/nets/$NET" ] || curl -sfL -o "$LAB/nets/$NET" "https://tests.stockfishchess.org/api/nn/$NET"
WT=$LAB/build/bundle2-c4ea-src
rm -rf "$WT"; git worktree prune
git worktree add -f -B try/bundle2-c4ea "$WT" origin/try/bundle2 >/dev/null
sed -i "s/#define EvalFileDefaultName \"nn-010925df405f.nnue\"/#define EvalFileDefaultName \"$NET\"/" "$WT/src/evaluate.h"
git -C "$WT" commit -qam "Try: bundle2 with $NET (STC green on Fishtest 2026-12-20)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
git -C "$WT" push -q -f origin try/bundle2-c4ea || log "push try/bundle2-c4ea failed"
git worktree remove --force "$WT"
env $B lab/build.sh try/bundle2-c4ea bundle2-c4ea | tee -a "$LAB/plan2.log"
log "S2 start: bundle2-c4ea vs bundle2 (max 8000 games)"
sed 's/-rounds 100000/-rounds 4000/' lab/sprt.sh > /tmp/gf43/sprt-capped.sh
bash /tmp/gf43/sprt-capped.sh bundle2-c4ea bundle2 0 5 "$CONC" > /dev/null 2>&1
L=$(ls -t $LAB/logs/bundle2-c4ea_vs_bundle2_*.log | head -1)
log "S2 done: $(grep -E '^Elo|^Games|^LLR' "$L" | tail -3 | tr '\n' ' ') $(grep -E 'H0 was|H1 was' "$L" | tail -1)"
if grep -q "H1 was accepted" "$L"; then echo bundle2-c4ea > $LAB/plan2.best; else echo bundle2 > $LAB/plan2.best; fi
log "best so far: $(cat $LAB/plan2.best)"

while [ ! -f "$REPO/lab/plan2-stage3.sh" ]; do sleep 300; git pull -q --ff-only 2>/dev/null; done
log "S3+ start"
bash "$REPO/lab/plan2-stage3.sh"
