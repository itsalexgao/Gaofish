#!/usr/bin/env bash
# Keep a Colab cell busy until a run finishes, printing progress every 10 minutes.
# Colab disconnects runtimes with no running cell, which would kill the background training.
# Usage (in a cell): !bash watch.sh RUN_NAME
D=/content/drive/MyDrive/gaofish-net/${1:-full1}
until [ -f "$D/DONE" ]; do
  date '+%H:%M UTC'
  tr '\r' '\n' < "$D/train.log" | grep -a -E 'Epoch .*\]' | tail -1 | cut -c1-150
  nvidia-smi --query-gpu=utilization.gpu,memory.used --format=csv,noheader
  pgrep -f 'train.py' >/dev/null || pgrep -f serialize.py >/dev/null || { echo "trainer not running"; tail -5 "$D/train.log"; break; }
  sleep 600
done
ls -la "$D"
