#!/bin/bash
# Quick match of a candidate net against the master net on gaovyx-server: same Stockfish binary,
# only EvalFile differs. Runs at nice 5 with 16 games at once so plan 2 keeps its cores.
# Usage: lab/net/match.sh CANDIDATE.nnue [GAMES] [TC]
# Reports Elo and an SPRT LLR on Fishtest's STC bounds (nElo 0..2) as it goes.
set -euo pipefail
NET=$(readlink -f "$1"); GAMES=${2:-1000}; TC=${3:-10+0.1}
LAB=${LAB:-$HOME/gaofish-work}
ENGINE=${ENGINE:-sf-master-a7af0dc9}
TAG="net_$(basename "$NET" .nnue)_vs_master_$(date +%Y%m%d-%H%M)"
cd "$LAB"
nice -n 5 ./fastchess/fastchess \
  -engine cmd=engines/$ENGINE name=candidate option.EvalFile="$NET" \
  -engine cmd=engines/$ENGINE name=master \
  -each tc=$TC timemargin=100 option.Hash=16 option.Threads=1 \
  -openings file=books/UHO_Lichess_4852_v1.epd format=epd order=random \
  -repeat -games 2 -rounds $(( GAMES / 2 )) \
  -sprt elo0=0 elo1=2 alpha=0.05 beta=0.05 model=normalized \
  -draw movenumber=34 movecount=8 score=20 \
  -resign movecount=3 score=600 twosided=true \
  -concurrency ${CONC:-16} -recover -ratinginterval 50 \
  -pgnout file=pgn/$TAG.pgn \
  -log file=logs/$TAG.fclog level=warn \
  2>&1 | tee logs/$TAG.log
