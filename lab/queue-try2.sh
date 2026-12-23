#!/bin/bash
# Try 2 on gaovyx-server: wait for the bundle1 SPRT, then SPSA-tune 17 search constants
# (tune/spsa1, 10k pairs at 5+0.05), then put the tuned values into a7af0dc9 as constants
# (branch try/spsa1-tuned) and SPRT it against unmodified master at 10+0.1.
# Run as a systemd user unit (gaofish-try2). Every step is safe to rerun: SPSA resumes from its state file.
set -euo pipefail
export LAB=$HOME/gaofish-work
REPO=$LAB/Gaofish
CONC=${CONC:-24}
log() { echo "$(date '+%F %T') $*"; }

while systemctl --user is-active --quiet gaofish-sprt-bundle1; do sleep 120; done
log "bundle1 SPRT finished"

[ -x "$LAB/engines/tune-spsa1" ] || { cd "$REPO"; ARCH=x86-64-sse41-popcnt COMP=gcc JOBS=8 lab/build.sh origin/tune/spsa1 tune-spsa1; }
cd "$REPO"
cp "$REPO/lab/spsa_params.txt" "$LAB/spsa/spsa1_params.txt"   # params live on master, not on tune/spsa1
log "SPSA start"
python3 -u lab/spsa.py --engine "$LAB/engines/tune-spsa1" --params "$LAB/spsa/spsa1_params.txt" \
  --pairs 10000 --workers "$CONC" --tc 5+0.05 --state "$LAB/spsa/spsa1.json" --lab "$LAB"
log "SPSA done"

# tuned constants on top of the base commit
WT=$LAB/build/spsa1-tuned-src
rm -rf "$WT"; git worktree prune
git fetch -q origin
git worktree add -f -B try/spsa1-tuned "$WT" a7af0dc9 >/dev/null
VALS=$(python3 lab/apply_tuned.py "$LAB/spsa/spsa1.json" "$WT/src/search.cpp")
git -C "$WT" commit -qam "Try: SPSA-tuned search constants (spsa1, 10k pairs at 5+0.05 on gaovyx-server)

$VALS

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
git -C "$WT" push -q -f origin try/spsa1-tuned || log "push of try/spsa1-tuned failed (will need a manual push)"
git worktree remove --force "$WT"
ARCH=x86-64-sse41-popcnt COMP=gcc JOBS=8 lab/build.sh try/spsa1-tuned spsa1-tuned
log "verify SPRT start"
lab/sprt.sh spsa1-tuned sf-master-a7af0dc9 0 5 "$CONC"
log "all done"
