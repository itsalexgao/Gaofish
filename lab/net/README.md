# Gaofish net lab

Goal: a net that beats Stockfish's master net (nn-f12a5c2e781c, Full_Threats+PP_3Wide+K32H3^, L1 1024, 192 layer stacks).

Path: fine-tune the master net itself with the official trainer revision that made it
(xu-shawn/nnue-pytorch @ 5bc6f293, per vondele/nettest threats.yaml), using the settings of the
recipe's last stage ("BT6 fine-tune": AdamW, lr 1e-5, batch 65536, WSD schedule, BT6 out-scaling/offset).
The one change being tested is the data mix: the official stage still trains mostly on BT4-relabeled
data and only has BT6 labels for Dec 2023, Jan 2024 and the search-tree set; here the fine-tune data
is BT6-relabeled across more months (Aug 2023 to Feb 2024) plus the BT6 search-tree positions.

- `finetune.sh`  the training command (all stage flags), resumes from master.pt
- `colab.sh`     one-shot setup and launch on a Colab GPU; mirrors checkpoints to Drive
- `to_nnue.sh`   checkpoint -> .nnue
- `match.sh`     quick fastchess match vs master on gaovyx-server (nice 5, 16 games at once)

Checked: master .nnue -> .pt -> .nnue round-trips byte-identical; a CPU fine-tune of 8 steps
serializes and loads in Gaofish.
- `watch.sh`     keeps a Colab cell busy (so the runtime isn't dropped as idle) until a run writes DONE

## Runs

- **trial1** (Dec 20, 2026): data `trial`, LR 1e-5, 4 x 268M = 1.07B positions, A100 40GB, ~37 min, ~6 compute units.
  Net nn-91552fc88995. Quick match vs master at 10+0.1 (gaovyx-server, match.sh, 1000 games): 48.7%, Elo -9.0 +/- 12.0
  (W245 L271 D484, LLR -0.29 on [0,2]). The loop works; this short BT6-only fine-tune is slightly worse than master.
- **full1** (Dec 20, 2026): data `full` (~168 GB), peak LR 5e-6 (half the official stage, since it starts from
  an already fine-tuned net and trial1 drifted slightly below master), official length 10 x 1.07B = 10.7B positions,
  same WSD schedule. Launch: `curl -sL .../lab/net/colab.sh | LR=5e-6 bash -s -- full1 10 1073741824 <ref> full`,
  then `!bash /content/gfnet/watch.sh full1` in its own cell.
  Ran Dec 21, about 11:30 AM to 4:20 PM, on a Colab A100. Final net (epoch 9, step 163840) is **nn-b6f71bb64494**
  (also in the smilinghclee74 Drive under gaofish-net/full1, and on the iMac at /Volumes/Extreme/Gaofish Colab/nets/).
  It loads in Stockfish 10aa82cd. SPRT vs master's own net nn-f12a5c2e781c on gaovyx-server started Dec 22, 7:48 PM:
  same 10aa82cd binary, 10+0.1, nElo [0, 2], 16 games at once, nice 5, max 80,000 games
  (`ENGINE=sf-master-10aa82cd lab/net/match.sh nets/nn-b6f71bb64494.nnue 80000`, unit gaofish-net-full1).
  **Result: failed.** H0 accepted after 12,604 games (6h50m): 48.98%, Elo -7.1 +/- 3.3 (nElo -13.1 +/- 6.1),
  W3137 L3393 D6074, pentanomial [99, 1594, 3132, 1418, 59], LLR -2.95. Like trial1 (-9 Elo), fine-tuning master
  further on the BT6-heavy mix made it slightly worse, so the official recipe's stopping point already looks well tuned.

