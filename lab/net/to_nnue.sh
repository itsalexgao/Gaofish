#!/usr/bin/env bash
# Convert a trainer checkpoint (.ckpt or .pt) to .nnue. Usage: to_nnue.sh TRAINER_DIR IN.ckpt OUT.nnue
set -euo pipefail
cd "$1"
python serialize.py "$2" "$3" --features='Full_Threats+PP_3Wide+K32H3^' --l1=1024 --l2=32 \
  --ls-keys=piececount:queen:pawnhalf:manyoffi --ls-factors=piececount+queen:pawnhalf:manyoffi --ft-hier-factors
