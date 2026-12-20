#!/usr/bin/env python3
"""Turn search constants into UCI-tunable variables (Stockfish's TUNE macro) for SPSA.

Usage: lab/make_tune.py src/search.cpp lab/spsa_params.txt
Writes the params file: name,start,min,max,c_end  (one per line) that lab/spsa.py reads.
Run it on a throwaway branch: the engine with default values plays like the original.
"""
import re, sys

# (name, exact snippet in search.cpp, snippet with the variable, start, min, max, c_end)
P = [
    ("razorMargin",  "alpha - 339 * depth",            "alpha - razorMargin * depth",            339, 150, 600, 25),
    ("futImp",       "(2790 * improving",              "(futImp * improving",                    2790, 1500, 4000, 120),
    ("futRetBeta",   "(702 * beta + 322 * eval)",      "(futRetBeta * beta + (1024 - futRetBeta) * eval)", 702, 500, 900, 25),
    ("nmpDepth",     "beta - 14 * depth - 46",         "beta - nmpDepth * depth - 46",           14, 4, 28, 2),
    ("nmpBase",      "46 * improving + 368",           "46 * improving + nmpBase",               368, 200, 550, 20),
    ("nmpEvalDiv",   "(ss->staticEval - beta) / 261",  "(ss->staticEval - beta) / nmpEvalDiv",   261, 150, 400, 15),
    ("nearNull",     "nullValue >= beta - 57",         "nullValue >= beta - nearNull",           57, 15, 110, 6),
    ("pcBase",       "beta + 242 - 66 * improving",    "beta + pcBase - pcImp * improving",      242, 150, 350, 12),
    ("pcImp",        None, None,                                                                  66, 20, 120, 6),
    ("smallPc",      "probCutBeta = beta + 404;",      "probCutBeta = beta + smallPc;",          404, 300, 550, 20),
    ("pvRed",        "r -= 532;",                      "r -= pvRed;",                            532, 200, 900, 40),
    ("ttPvRed",      "r += 958;",                      "r += ttPvRed;",                          958, 500, 1400, 50),
    ("capFutBase",   "ss->staticEval + 234 + 238 * lmrDepth", "ss->staticEval + capFutBase + capFutSlope * lmrDepth", 234, 150, 350, 12),
    ("capFutSlope",  None, None,                                                                  238, 150, 350, 12),
    ("seeMargin",    "173 * depth",                    "seeMargin * depth",                      173, 100, 250, 8),
    ("cutRed",       "4267 + 1031 * !ttData.move",     "cutRed + cutRedNoTT * !ttData.move",     4267, 3000, 5500, 200),
    ("cutRedNoTT",   None, None,                                                                  1031, 400, 1800, 80),
]

src, out = sys.argv[1], sys.argv[2]
s = open(src).read()
for name, old, new, *_ in P:
    if old is None:
        continue
    n = s.count(old)
    assert n == 1, f"{name}: snippet found {n} times: {old!r}"
    s = s.replace(old, new)

decl = "\n// SPSA tuning (lab/make_tune.py)\n"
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
