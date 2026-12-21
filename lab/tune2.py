#!/usr/bin/env python3
"""SPSA 2 for Gaofish bundle2: 32 search constants.

  lab/tune2.py make  src/search.cpp params.txt   # constants -> UCI-tunable variables (TUNE)
  lab/tune2.py apply state.json src/search.cpp   # tuned values -> plain constants
Each row: name, exact snippet in bundle2's search.cpp, the snippet with the variable, start, min, max, c_end.
A row with snippet None is a second variable inside the row above it.
"""
import json, re, sys

P = [
    ("razorMargin", "alpha - 339 * depth", "alpha - razorMargin * depth", 339, 150, 600, 25),
    ("futImp", "(2790 * improving", "(futImp * improving", 2790, 1500, 4000, 120),
    ("futRetBeta", "(702 * beta + 322 * eval)", "(futRetBeta * beta + (1024 - futRetBeta) * eval)", 702, 500, 900, 25),
    ("nmpDepth", "beta - 14 * depth - 46", "beta - nmpDepth * depth - 46", 14, 4, 28, 2),
    ("nmpBase", "46 * improving + 368", "46 * improving + nmpBase", 368, 200, 550, 20),
    ("nmpEvalDiv", "(ss->staticEval - beta) / 261", "(ss->staticEval - beta) / nmpEvalDiv", 261, 150, 400, 15),
    ("nearNull", "nullValue >= beta - 57", "nullValue >= beta - nearNull", 57, 15, 110, 6),
    ("pcBase", "beta + 242 - 66 * improving", "beta + pcBase - pcImp * improving", 242, 150, 350, 12),
    ("pcImp", None, None, 66, 20, 120, 6),
    ("smallPc", "probCutBeta = beta + 404;", "probCutBeta = beta + smallPc;", 404, 300, 550, 20),
    ("pvRed", "r -= 532;", "r -= pvRed;", 532, 200, 900, 40),
    ("ttPvRed", "r += 958;", "r += ttPvRed;", 958, 500, 1400, 50),
    ("capFutBase", "ss->staticEval + 234 + 238 * lmrDepth", "ss->staticEval + capFutBase + capFutSlope * lmrDepth", 234, 150, 350, 12),
    ("capFutSlope", None, None, 238, 150, 350, 12),
    ("seeMargin", "173 * depth", "seeMargin * depth", 173, 100, 250, 8),
    ("cutRed", "(4267 + 1031 * !ttData.move)", "(cutRed + cutRedNoTT * !ttData.move)", 4267, 3000, 5500, 200),
    ("cutRedNoTT", None, None, 1031, 400, 1800, 80),
    ("lmrTtPv", "r -= 3188 + PvNode * 986 + (is_valid(ttData.value) && ttData.value > alpha) * 889",
     "r -= lmrTtPv + PvNode * lmrTtPvPv + (is_valid(ttData.value) && ttData.value > alpha) * lmrTtPvVal", 3188, 2000, 4500, 150),
    ("lmrTtPvPv", None, None, 986, 400, 1600, 60),
    ("lmrTtPvVal", None, None, 889, 300, 1500, 60),
    ("lmrBase", "r += 696;", "r += lmrBase;", 696, 200, 1200, 50),
    ("lmrMoveCount", "r -= moveCount * 70;", "r -= moveCount * lmrMoveCount;", 70, 30, 120, 5),
    ("lmrTtCap", "r += 1057;", "r += lmrTtCap;", 1057, 500, 1600, 60),
    ("lmrCutoff", "r += 257 + 1061 * ((ss + 1)->cutoffCnt > 2) + 1154 * allNode;",
     "r += lmrCutoff + lmrCutoff2 * ((ss + 1)->cutoffCnt > 2) + lmrCutoffAll * allNode;", 257, 0, 700, 30),
    ("lmrCutoff2", None, None, 1061, 500, 1600, 60),
    ("lmrCutoffAll", None, None, 1154, 500, 1800, 60),
    ("lmrTtMove", "r -= 1909;", "r -= lmrTtMove;", 1909, 1000, 2800, 90),
    ("lmrStatDiv", "ss->statScore * 429 / 4096", "ss->statScore * lmrStatDiv / 4096", 429, 250, 650, 20),
    ("seMargin", "(947 * depth + 970 * (ss->ttPv && !PvNode) * depth) / 1024",
     "(seMargin * depth + seTtPv * (ss->ttPv && !PvNode) * depth) / 1024", 947, 600, 1300, 40),
    ("seTtPv", None, None, 970, 500, 1500, 50),
    ("dblPv", "-2 + 191 * PvNode - 161 * !ttCapture", "-2 + dblPv * PvNode - dblCap * !ttCapture", 191, 80, 320, 12),
    ("dblCap", None, None, 161, 60, 280, 10),
]

def table():
    return [(n, o, w) for n, o, w, *_ in P]

if sys.argv[1] == "make":
    src, out = sys.argv[2], sys.argv[3]
    s = open(src).read()
    for name, old, new in table():
        if old is None:
            continue
        n = s.count(old)
        assert n == 1, f"{name}: snippet found {n} times: {old!r}"
        s = s.replace(old, new)
    decl = "\n// SPSA tuning (lab/tune2.py)\n"
    for name, _, _, v, lo, hi, _c in P:
        decl += f"int {name} = {v};\nTUNE(SetRange({lo}, {hi}), {name});\n"
    s = s.replace("namespace Stockfish {\n", "namespace Stockfish {\n" + decl, 1)
    if '#include "tune.h"' not in s:
        s = s.replace('#include "tt.h"\n', '#include "tt.h"\n#include "tune.h"\n', 1)
    open(src, "w").write(s)
    with open(out, "w") as f:
        for name, _, _, v, lo, hi, c in P:
            f.write(f"{name},{v},{lo},{hi},{c}\n")
    print(f"{len(P)} parameters")
elif sys.argv[1] == "apply":
    theta = {k: int(round(v)) for k, v in json.load(open(sys.argv[2]))["theta"].items()}
    src = sys.argv[3]
    s = open(src).read()
    for name, old, new in table():
        if old is None:
            continue
        assert s.count(old) == 1, name
        for pname, v in theta.items():
            new = re.sub(rf"\b{pname}\b", str(v), new)
        s = s.replace(old, new)
    open(src, "w").write(s)
    print(" ".join(f"{k}={v}" for k, v in theta.items()))
