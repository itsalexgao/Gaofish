#!/usr/bin/env python3
"""Fishtest-style SPSA for Gaofish, run with fastchess on one machine.

Each worker repeatedly takes the current parameters, flips a random +/- sign per
parameter, plays one game pair (theta+ vs theta-, same opening, colors swapped)
and applies the update right away (asynchronous SPSA, as Fishtest workers do).

  c_k = c_end * (N / k)^0.101          (per parameter)
  a_k = r_end * c_end^2 * (A + N)^0.602 / (A + k)^0.602,  A = 0.1 N
  theta_i += a_k / c_k_i * result * flip_i,  result = wins - losses of theta+ (in [-2, 2])

Usage: lab/spsa.py --engine $LAB/engines/tune-spsa1 --params lab/spsa_params.txt \
        --pairs 20000 --workers 9 --tc 5+0.05 --state $LAB/spsa/spsa1.json
State is saved after every pair, so it resumes where it stopped.
"""
import argparse, json, os, random, re, subprocess, sys, threading, time

ap = argparse.ArgumentParser()
ap.add_argument("--engine", required=True)
ap.add_argument("--params", required=True)
ap.add_argument("--pairs", type=int, default=20000)
ap.add_argument("--workers", type=int, default=9)
ap.add_argument("--tc", default="5+0.05")
ap.add_argument("--r-end", type=float, default=0.002)
ap.add_argument("--state", required=True)
ap.add_argument("--lab", default=os.path.expanduser("~/Projects/gaofish-lab"))
args = ap.parse_args()

params = []
for line in open(args.params):
    if line.strip():
        n, v, lo, hi, c = line.strip().split(",")
        params.append(dict(name=n, start=float(v), lo=float(lo), hi=float(hi), c=float(c)))

N = args.pairs
A = 0.1 * N
state = {"k": 0, "theta": {p["name"]: p["start"] for p in params}, "wins": 0, "losses": 0, "draws": 0, "history": []}
if os.path.exists(args.state):
    state = json.load(open(args.state))
lock = threading.Lock()
FC = os.path.join(args.lab, "fastchess", "fastchess")
BOOK = os.path.join(args.lab, "books", "UHO_Lichess_4852_v1.epd")
res_re = re.compile(r"Games: (\d+), Wins: (\d+), Losses: (\d+), Draws: (\d+)")


def play_pair(plus, minus, seed):
    cmd = [FC, "-engine", f"cmd={args.engine}", "name=plus"] + [f"option.{k}={v}" for k, v in plus.items()]
    cmd += ["-engine", f"cmd={args.engine}", "name=minus"] + [f"option.{k}={v}" for k, v in minus.items()]
    cmd += ["-each", f"tc={args.tc}", "option.Hash=16", "option.Threads=1",
            "-openings", f"file={BOOK}", "format=epd", "order=random", "-srand", str(seed),
            "-repeat", "-games", "2", "-rounds", "1", "-concurrency", "1",
            "-draw", "movenumber=34", "movecount=8", "score=20",
            "-resign", "movecount=3", "score=600", "twosided=true"]
    out = subprocess.run(cmd, capture_output=True, text=True, timeout=600).stdout
    m = res_re.findall(out)
    if not m:
        return None
    g, w, l, d = map(int, m[-1])
    return w, l, d


def worker(wid):
    rng = random.Random(os.urandom(8))
    while True:
        with lock:
            if state["k"] >= N:
                return
            state["k"] += 1
            k = state["k"]
            theta = dict(state["theta"])
        plus, minus, flips, cks = {}, {}, {}, {}
        for p in params:
            ck = p["c"] * (N / k) ** 0.101
            f = rng.choice((-1, 1))
            t = theta[p["name"]]
            plus[p["name"]] = int(round(min(p["hi"], max(p["lo"], t + ck * f))))
            minus[p["name"]] = int(round(min(p["hi"], max(p["lo"], t - ck * f))))
            flips[p["name"]], cks[p["name"]] = f, ck
        r = play_pair(plus, minus, rng.randrange(1 << 30))
        if r is None:
            print(f"[w{wid}] pair {k} failed, skipping", flush=True)
            continue
        w, l, d = r
        result = w - l
        with lock:
            for p in params:
                n = p["name"]
                ak = args.r_end * p["c"] ** 2 * (A + N) ** 0.602 / (A + k) ** 0.602
                state["theta"][n] = min(p["hi"], max(p["lo"], state["theta"][n] + ak / cks[n] * result * flips[n]))
            state["wins"] += w; state["losses"] += l; state["draws"] += d
            if k % 100 == 0:
                state["history"].append({"k": k, "theta": {n: round(v, 1) for n, v in state["theta"].items()}})
                print(time.strftime("%H:%M"), f"pair {k}/{N}", " ".join(f"{n}={v:.1f}" for n, v in state["theta"].items()), flush=True)
            tmp = args.state + ".tmp"
            json.dump(state, open(tmp, "w"), indent=1)
            os.replace(tmp, args.state)


os.makedirs(os.path.dirname(os.path.abspath(args.state)), exist_ok=True)
threads = [threading.Thread(target=worker, args=(i,), daemon=True) for i in range(args.workers)]
for t in threads: t.start()
for t in threads: t.join()
print("done", json.dumps({n: round(v) for n, v in state["theta"].items()}))
