#!/usr/bin/env bash
# Fine-tune Stockfish's master net (Full_Threats+PP_3Wide+K32H3^, L1 1024) with the
# hyperparameters of the official "BT6 fine-tune" stage (vondele/nettest threats.yaml),
# resuming from the master net converted to .pt.
#
# Usage: finetune.sh OUTDIR MODEL.pt EPOCHS EPOCH_SIZE DATA1.binpack [DATA2.binpack ...]
# Env: ACCEL (cuda|cpu), BATCH (65536), LR (1e-5), THREADS, WORKERS, EXTRA (more flags)
set -euo pipefail
OUT=$(readlink -m "$1"); MODEL=$(readlink -f "$2"); EPOCHS=$3; EPOCH_SIZE=$4; shift 4
DATA=(); for d in "$@"; do DATA+=("$(readlink -f "$d")"); done
TRAINER=${TRAINER:-$(cd "$(dirname "$0")" && pwd)/trainer}
BATCH=${BATCH:-65536}
LR=${LR:-1e-5}
ACCEL=${ACCEL:-cuda}
THREADS=${THREADS:-4}
WORKERS=${WORKERS:-4}
STEPS=$(( EPOCHS * EPOCH_SIZE / BATCH ))
mkdir -p "$OUT"
cd "$TRAINER"
python train.py "${DATA[@]}" \
  --resume-from-model "$MODEL" \
  --default-root-dir "$OUT" \
  --accelerator "$ACCEL" $( [ "$ACCEL" = cuda ] && echo "--gpus 0," ) \
  --threads "$THREADS" --num-workers "$WORKERS" \
  --max-epochs "$EPOCHS" --epoch-size "$EPOCH_SIZE" --validation-size 0 \
  --network-save-period 1 --save-last-network True \
  --batch-size "$BATCH" --lr "$LR" \
  --one-cycle-steps "$STEPS" --lambda-schedule-steps "$STEPS" \
  --optimizer-name adamw --lr-schedule wsd --wsd-decay-pct 0.45 \
  --one-cycle-warmup-pct 0.05 --one-cycle-final-div 1e3 \
  --features 'Full_Threats+PP_3Wide+K32H3^' --l1 1024 --l2 32 \
  --ls-keys 'piececount:queen:pawnhalf:manyoffi' --ls-factors 'piececount+queen:pawnhalf:manyoffi' \
  --ft-hier-factors \
  --factorized-weight-decay 4.0e-5 --dense-weight-decay 0.02 \
  --ft-weight-decay 0.02 --virtual-ft-weight-decay 0.02 \
  --random-fen-skipping 3 --early-fen-skipping 18 --soft-early-fen-skipping 32 \
  --pc-y0 -0.20 --pc-y1 0.45 --pc-y2 1.0 --pc-y3 0.95 --pc-y4 0.75 \
  --ply-x1 0.00 --ply-y1 0.025 --ply-x2 22.0 --ply-y2 0.05 --ply-x3 25.5 --ply-y3 0.20 --ply-x4 29.5 --ply-y4 0.80 \
  --pow-exp 2.4340402395048404 --qp-asymmetry 0.22866886710086187 \
  --in-scaling 295.6539508488627 --in-offset 285.2706341467852 \
  --out-scaling 379.98724077106635 --out-offset 289.1258344152218 \
  --lambda-cycle-jitter --jitter-lambda-sample 0.0035 --jitter-lambda-batch 0.0070 --jitter-decay-lambda-batch 0.999 \
  --start-lambda 1.0 --end-lambda 1.0 --lambda-cycle-warmup-pct 0.25 --lambda-cycle-delta -0.3 \
  --ft-bucket-lr-mult 0.25 --threat-lr-mult 0.32 --hier-virtual-lr-mult 0.15 \
  --tree-sample-accept 0.12 --decided-score 1000 --decided-accept 0.3 \
  ${EXTRA:-}
