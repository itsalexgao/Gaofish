#!/bin/bash
# Build a branch/commit of this repo into $LAB/engines/<name>.
# Usage: lab/build.sh <git-ref> <engine-name>
# ARCH and COMP default to apple-silicon/clang (Mac Mini). On gaovyx-server (Xeon E5-4650, no AVX2):
#   LAB=~/gaofish-work ARCH=x86-64-sse41-popcnt COMP=gcc lab/build.sh <ref> <name>
set -euo pipefail
REF=$1; NAME=$2
REPO=$(cd "$(dirname "$0")/.." && pwd)
LAB=${LAB:-$HOME/Projects/gaofish-lab}
WT=$LAB/build/$NAME
mkdir -p "$LAB/engines" "$LAB/build"
rm -rf "$WT"; git -C "$REPO" worktree prune
git -C "$REPO" worktree add -f --detach "$WT" "$REF" >/dev/null
# reuse downloaded nets
cp -n "$LAB"/nets/*.nnue "$WT/src/" 2>/dev/null || true
make -C "$WT/src" -j${JOBS:-3} profile-build ARCH=${ARCH:-apple-silicon} COMP=${COMP:-clang} >"$LAB/build/$NAME.log" 2>&1
mkdir -p "$LAB/nets"; cp -n "$WT"/src/*.nnue "$LAB/nets/" 2>/dev/null || true
cp "$WT/src/stockfish" "$LAB/engines/$NAME"
echo "$NAME: $(git -C "$REPO" rev-parse --short "$REF") $("$LAB/engines/$NAME" bench 2>&1 | grep -E 'Nodes searched' )"
git -C "$REPO" worktree remove --force "$WT"
