#!/usr/bin/env bash
# Show the latest training progress of a Colab run. Usage: progress.sh RUN_NAME
L=/content/drive/MyDrive/gaofish-net/${1:-trial1}/train.log
tr '\r' '\n' < "$L" | grep -v '^\s*$' | grep -v Warning | tail -${2:-8}
nvidia-smi --query-gpu=name,utilization.gpu,memory.used --format=csv,noheader
