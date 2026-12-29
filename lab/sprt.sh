#!/bin/bash
# SPRT a dev engine against a base engine, Fishtest-style.
# Usage: lab/sprt.sh <dev-engine> <base-engine> [elo0] [elo1] [concurrency]
# Engines are names in $LAB/engines. Bounds are normalized Elo (nElo), like Fishtest.
set -euo pipefail
DEV=$1; BASE=$2; E0=${3:-0}; E1=${4:-5}; CONC=${5:-6}
LAB=${LAB:-$HOME/Projects/gaofish-lab}
TC=${TC:-10+0.1}
TAG="${DEV}_vs_${BASE}_$(date +%Y%m%d-%H%M)"
cd "$LAB"
./fastchess/fastchess \
  -engine cmd=engines/$DEV name=$DEV \
  -engine cmd=engines/$BASE name=$BASE \
  -each tc=$TC timemargin=100 option.Hash=16 option.Threads=1 \
  -openings file=books/UHO_Lichess_4852_v1.epd format=epd order=random \
  -repeat -games 2 -rounds 100000 \
  -sprt elo0=$E0 elo1=$E1 alpha=0.05 beta=0.05 model=normalized \
  -draw movenumber=34 movecount=8 score=20 \
  -resign movecount=3 score=600 twosided=true \
  -concurrency $CONC -recover -ratinginterval 50 \
  -pgnout file=pgn/$TAG.pgn \
  -log file=logs/$TAG.fclog level=warn \
  2>&1 | tee logs/$TAG.log
