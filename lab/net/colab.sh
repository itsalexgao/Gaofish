#!/usr/bin/env bash
# Set up and launch a Gaofish net fine-tune on a Google Colab GPU runtime.
# Run from a Colab cell after mounting Drive:
#   !curl -sL https://raw.githubusercontent.com/itsalexgao/Gaofish/master/lab/net/colab.sh | LR=1e-5 bash -s -- RUN_NAME EPOCHS EPOCH_SIZE [GIT_REF] [DATASET]
# DATASET: trial (BT6 Aug 2023-Feb 2024 + 4 search-tree files, 67 GB) or
#          full  (BT6 Jun 2023-Feb 2024 + all 17 BT6 search-tree files + two BT4 base splits, ~187 GB)
# Downloads the master net and data, fine-tunes in the background, and mirrors last.ckpt and
# .nnue snapshots to Google Drive (MyDrive/gaofish-net/RUN_NAME). Then run watch.sh in a cell
# so the runtime stays busy (Colab disconnects idle runtimes) until training is done.
set -euo pipefail
RUN=${1:-trial}; EPOCHS=${2:-4}; EPOCH_SIZE=${3:-268435456}; REF=${4:-master}; DATASET=${5:-trial}; LR=${LR:-1e-5}
WORK=/content/gfnet; DRIVE=/content/drive/MyDrive/gaofish-net/$RUN
TRAINER_SHA=5bc6f29339bf82eb67d85f920f2cd390a1d575ff   # xu-shawn/nnue-pytorch, trainer of master (nettest threats.yaml)
MASTER=nn-f12a5c2e781c
mkdir -p "$WORK" "$DRIVE"; cd "$WORK"
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader | tee "$DRIVE/gpu.txt"
echo "CPUs: $(nproc)  RAM: $(free -g | awk '/Mem/{print $2}')G  Disk free: $(df -h /content | awk 'NR==2{print $4}')" | tee -a "$DRIVE/gpu.txt"

# 1. trainer + C++ data loader
if [ ! -d trainer ]; then
  git clone -q https://github.com/xu-shawn/nnue-pytorch.git trainer
  git -C trainer checkout -q $TRAINER_SHA
fi
pip -q install psutil python-chess==0.31.4 tyro schedulefree "torchmetrics>=1.8.2" huggingface_hub hf_transfer >/dev/null
[ -f trainer/libtraining_data_loader.so ] || (cd trainer && bash scripts/compile_data_loader.sh >/dev/null 2>&1)
ls trainer/libtraining_data_loader.so

# 2. master net -> trainable .pt
CFG="--features=Full_Threats+PP_3Wide+K32H3^ --l1=1024 --l2=32 --ls-keys=piececount:queen:pawnhalf:manyoffi --ls-factors=piececount+queen:pawnhalf:manyoffi --ft-hier-factors"
[ -f $MASTER.nnue ] || curl -sL -o $MASTER.nnue https://tests.stockfishchess.org/api/nn/$MASTER.nnue
[ -f master.pt ] || (cd trainer && python serialize.py ../$MASTER.nnue ../master.pt $CFG | tail -1)

# 3. data (Hugging Face)
export HF_HUB_ENABLE_HF_TRANSFER=1 DATASET
python - <<'PY'
import os
from huggingface_hub import hf_hub_download
T="test80-{}-2tb7p{}.relabel-BT6-1024x24x32h-swa-7000000{}.binpack"
late=[("2023-08-aug",".v6.min"),("2023-09-sep",".min-v2.v6"),("2023-10-oct",".min-v2.v6"),
      ("2023-11-nov",".min-v2.v6"),("2023-12-dec",".min-v2.v6"),("2024-01-jan",".min-v2.v6"),("2024-02-feb",".min-v2.v6")]
files=[("xushawn/train-binpacks-bt6",T.format(m,s,"")) for m,s in late]
if os.environ["DATASET"]=="full":
    # BT6 labels for Jun/Jul 2023 too (split in two parts each), every BT6 search-tree file
    # (the official stage uses all 17), and two splits of the BT4 base data for diversity.
    files+=[("xushawn/train-binpacks-bt6",T.format(m,".min-v2.v6",f".part_{p}")) for m in ("2023-06-jun","2023-07-jul") for p in (0,1)]
    files+=[("xushawn/sf-searchtree-bt6",f"sf-searchtree-n200k.{i:03d}.relabel-BT6-1024x24x32h-swa-7000000.binpack") for i in range(17)]
    files+=[("vondele/from_kaggle_2_relabel","T60T70wIsRightFarseerT60T74T75T76.split_0.relabel-BT4-tf13tune.binpack"),
            ("vondele/from_kaggle_1_relabel","leela96-filt-v2.min.split_0.relabel-BT4-tf13tune.binpack")]
else:
    files+=[("xushawn/sf-searchtree-bt6",f"sf-searchtree-n200k.{i:03d}.relabel-BT6-1024x24x32h-swa-7000000.binpack") for i in range(4)]
for repo,f in files:
    print(hf_hub_download(repo,f,repo_type="dataset",local_dir="/content/gfnet/data"),flush=True)
PY
du -sh data

# 4. train in the background; mirror to Drive every 5 minutes
cat > run.sh <<RUNEOF
cd $WORK
export LR=$LR TRAINER=$WORK/trainer ACCEL=cuda THREADS=\$(nproc) WORKERS=\$(( \$(nproc) > 8 ? 8 : \$(nproc) ))
bash $WORK/finetune.sh $WORK/runs/$RUN $WORK/master.pt $EPOCHS $EPOCH_SIZE $WORK/data/*.binpack
cd trainer; for c in \$(ls $WORK/runs/$RUN/training_logs/*/checkpoints/*.ckpt); do
  python serialize.py \$c $WORK/runs/$RUN/\$(basename \$c .ckpt).nnue $CFG | tail -1; done
cp $WORK/runs/$RUN/*.nnue $DRIVE/; echo DONE > $DRIVE/DONE
RUNEOF
curl -sL -o finetune.sh https://raw.githubusercontent.com/itsalexgao/Gaofish/$REF/lab/net/finetune.sh
curl -sL -o watch.sh https://raw.githubusercontent.com/itsalexgao/Gaofish/$REF/lab/net/watch.sh
rm -f "$DRIVE/DONE"; pkill -f "while sleep 300" || true
nohup bash run.sh > "$DRIVE/train.log" 2>&1 &
nohup bash -c "while sleep 300; do rsync -a --include='*/' --include='last.ckpt' --include='*.csv' --exclude='*' $WORK/runs/ $DRIVE/runs/; done" >/dev/null 2>&1 &
echo "Training started (LR $LR, data $DATASET): log at MyDrive/gaofish-net/$RUN/train.log"
