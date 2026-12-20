#!/usr/bin/env python3
"""Write tuned SPSA values into search.cpp as plain constants (no UCI options).

Usage: lab/apply_tuned.py <spsa-state.json> <path/to/src/search.cpp>
Run it on a checkout of the base commit (unmodified Stockfish), so the result
differs from base only in the tuned numbers. Uses the snippet table in make_tune.py.
"""
import json, os, re, sys

here = os.path.dirname(os.path.abspath(__file__))
text = open(os.path.join(here, "make_tune.py")).read()
table = text[text.index("P = ["):]
table = table[: table.index("\n]\n") + 3]
ns = {}
exec(table, ns)
P = ns["P"]

state = json.load(open(sys.argv[1]))
theta = {k: int(round(v)) for k, v in state["theta"].items()}
src = sys.argv[2]
s = open(src).read()
for name, old, new, *_ in P:
    if old is None:
        continue
    n = s.count(old)
    assert n == 1, f"{name}: snippet found {n} times: {old!r}"
    for pname in theta:
        new = re.sub(rf"\b{pname}\b", str(theta[pname]), new)
    s = s.replace(old, new)
open(src, "w").write(s)
print(" ".join(f"{k}={v}" for k, v in theta.items()))
