#!/usr/bin/env python3
"""How deep and how sharp: compare two engines on fixed positions at fixed time.

  lab/measure.py --dev ENGINE --base ENGINE --out DIR [--pairs 4]

Runs dev and base side by side (same position at the same moment, so both see the
same machine load), one thread each, Hash 64, fresh hash per position:
  depth    the 40 Stockfish bench positions at 1s, 10s and 60s: average depth and seldepth
  wac      Win At Chess, 300 tactics, 1s each: how many best moves found
  arasan   Arasan 2026 suite, 199 hard positions, 10s each: how many found
  sts      Strategic Test Suite v6, 1188 positions, 1s each: points (max 100 a position)
Depth is only a hint: a version that prunes more reaches deeper without being smarter.
Elo from SPRT is what counts.
"""
import argparse, json, os, re, subprocess, threading, time, statistics
from concurrent.futures import ThreadPoolExecutor
import chess

ap = argparse.ArgumentParser()
ap.add_argument("--dev", required=True)
ap.add_argument("--base", required=True)
ap.add_argument("--out", required=True)
ap.add_argument("--pairs", type=int, default=4)
ap.add_argument("--suites", default="depth,wac,arasan,sts")
ap.add_argument("--lab", default=os.path.expanduser("~/gaofish-work"))
args = ap.parse_args()
os.makedirs(args.out, exist_ok=True)


class Engine:
    def __init__(self, path):
        self.p = subprocess.Popen([path], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        self.send("uci"); self.wait("uciok")
        self.send("setoption name Threads value 1"); self.send("setoption name Hash value 64")
        self.send("isready"); self.wait("readyok")

    def send(self, s): self.p.stdin.write(s + "\n")

    def wait(self, tok):
        lines = []
        while True:
            l = self.p.stdout.readline()
            if not l: raise RuntimeError("engine died")
            lines.append(l)
            if l.startswith(tok): return lines

    def go(self, fen, ms):
        self.send("ucinewgame"); self.send("isready"); self.wait("readyok")
        self.send(f"position fen {fen}"); self.send(f"go movetime {ms}")
        depth = sel = nodes = 0
        for l in self.wait("bestmove"):
            if l.startswith("info") and " depth " in l and " pv " in l:
                m = re.search(r" depth (\d+)", l); depth = int(m.group(1))
                m = re.search(r" seldepth (\d+)", l); sel = int(m.group(1)) if m else sel
                m = re.search(r" nodes (\d+)", l); nodes = int(m.group(1)) if m else nodes
        best = l.split()[1]
        return dict(depth=depth, seldepth=sel, nodes=nodes, best=best)

    def quit(self):
        try: self.send("quit"); self.p.wait(5)
        except Exception: self.p.kill()


local = threading.local()

def engines():
    if not hasattr(local, "e"):
        local.e = (Engine(args.dev), Engine(args.base))
    return local.e

def paired(fen, ms):
    d, b = engines()
    out = {}
    t1 = threading.Thread(target=lambda: out.__setitem__("dev", d.go(fen, ms)))
    t2 = threading.Thread(target=lambda: out.__setitem__("base", b.go(fen, ms)))
    t1.start(); t2.start(); t1.join(); t2.join()
    return out

def run_all(jobs):
    with ThreadPoolExecutor(args.pairs) as ex:
        return list(ex.map(lambda j: paired(*j), jobs))

def bench_fens():
    src = open(os.path.join(args.lab, "Gaofish/src/benchmark.cpp")).read()
    block = src[src.index("Defaults = {"): src.index("};", src.index("Defaults = {"))]
    fens = []
    for f in re.findall(r'"([^"]+)"', block):
        try:
            bd = chess.Board(f)
        except ValueError:
            continue
        if not bd.is_game_over() and bd.is_valid():
            fens.append(f)
    return fens[:40]

def epd(path):
    rows = []
    for line in open(path):
        line = line.strip()
        if not line: continue
        bd, ops = chess.Board.from_epd(line)
        rows.append((bd, ops, line))
    return rows

def uci_set(bd, moves):
    out = set()
    for m in moves if isinstance(moves, list) else [moves]:
        out.add(m.uci() if isinstance(m, chess.Move) else bd.parse_san(m).uci())
    return out

report = {"dev": args.dev, "base": args.base, "started": time.strftime("%F %T")}
suites = args.suites.split(",")

if "depth" in suites:
    fens = bench_fens()
    report["depth"] = {}
    for sec in (1, 10, 60):
        res = run_all([(f, sec * 1000) for f in fens])
        r = {}
        for side in ("dev", "base"):
            r[side] = dict(depth=round(statistics.mean(x[side]["depth"] for x in res), 2),
                           seldepth=round(statistics.mean(x[side]["seldepth"] for x in res), 2),
                           knps=round(statistics.mean(x[side]["nodes"] for x in res) / sec / 1000, 1))
        r["same_move"] = sum(x["dev"]["best"] == x["base"]["best"] for x in res)
        r["positions"] = len(res)
        report["depth"][f"{sec}s"] = r
        print("depth", sec, r, flush=True)

def solve_suite(name, path, ms):
    rows = epd(path)
    res = run_all([(bd.fen(), ms) for bd, ops, _ in rows])
    score = {"dev": 0, "base": 0}
    for (bd, ops, _), x in zip(rows, res):
        good = uci_set(bd, ops["bm"]) if "bm" in ops else set()
        bad = uci_set(bd, ops["am"]) if "am" in ops else set()
        for side in score:
            mv = x[side]["best"]
            if (good and mv in good) or (not good and bad and mv not in bad):
                score[side] += 1
    report[name] = dict(positions=len(rows), ms=ms, **score)
    print(name, report[name], flush=True)

if "wac" in suites:
    solve_suite("wac", os.path.join(args.lab, "suites/wac.epd"), 1000)
if "arasan" in suites:
    solve_suite("arasan", os.path.join(args.lab, "suites/arasan2026.epd"), 10000)
if "sts" in suites:
    rows = []
    for line in open(os.path.join(args.lab, "suites/sts.epd")):
        m9 = re.search(r'c9 "([^"]+)"', line); m8 = re.search(r'c8 "([^"]+)"', line)
        if m9 and m8:
            fen = " ".join(line.split()[:4]) + " 0 1"
            rows.append((fen, dict(zip(m9.group(1).split(), map(int, m8.group(1).split())))))
    res = run_all([(fen, 1000) for fen, _ in rows])
    pts = {side: sum(pm.get(x[side]["best"], 0) for (_, pm), x in zip(rows, res)) for side in ("dev", "base")}
    report["sts"] = dict(positions=len(rows), ms=1000, max=100 * len(rows), **pts)
    print("sts", report["sts"], flush=True)

report["finished"] = time.strftime("%F %T")
name = f"{os.path.basename(args.dev)}_vs_{os.path.basename(args.base)}"
json.dump(report, open(os.path.join(args.out, name + ".json"), "w"), indent=1)
print("saved", name)
os._exit(0)
