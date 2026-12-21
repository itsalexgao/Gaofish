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
