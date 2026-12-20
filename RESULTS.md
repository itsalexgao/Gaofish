# Gaofish results

Every attempt to beat Stockfish is logged here, pass or fail.

**Setup** (see [lab/README.md](lab/README.md)): dev vs unmodified Stockfish master at the same commit
(`a7af0dc9`, 2026-12-19), 10+0.1, Threads=1, Hash=16, UHO_Lichess_4852_v1 openings (pairs, colors
swapped), fastchess, SPRT alpha = beta = 0.05 with normalized-Elo bounds, on an Apple M6 Mac Mini
running 6 games at a time (100 ms time margin).

From test 1c on, tests run on **gaovyx-server** (4x Xeon E5-4650, 64 threads, AVX but no AVX2, so
`ARCH=x86-64-sse41-popcnt COMP=gcc`), up to 24 games at a time at nice 5, because the Mac Mini kept
going to sleep. Its other jobs (llama-servers, Gaovyx Hub, LiteLLM) keep running beside it, so its
games are slower and noisier than the Mac's. A test only counts if both engines ran on the same box,
so Mac and server games are never added together.

Fishtest uses nElo bounds [0, 2] at this time control. That needs ~50k-150k games for a typical
patch, which is several days on one Mac (about 1,000 games an hour here), so tests here use wider
bounds such as [0, 5]. Wider bounds mean a patch has to be clearly better to pass: a real +1 Elo
change will usually fail here even though it would pass on Fishtest.

Elo below is plain (logistic) Elo with its 95% error, as fastchess reports it; nElo is normalized Elo.

| # | Idea | Branch | Games | Elo ± 95% | nElo ± 95% | SPRT bounds (nElo) | Result |
|---|------|--------|------:|-----------|------------|--------------------|--------|
| 0 | Harness check: master vs master (smoke test, no SPRT) | `master` | 62 | +5.6 ± 42.7 | +11.4 ± 86.5 | none | as expected (0 within error) |
| 1 | Bundle of 6 Fishtest patches that passed STC but aren't merged yet (new net nn-010925df405f, record eval gain, singular tree size, cut-node blending, deep cut ttPv tripleMargin, quiet-check SEE margin) | `try/bundle1` | 1,500 | +0.2 ± 9.8 | +0.4 ± 17.6 | [0, 5] | aborted at LLR -0.13: run stopped after 1h26m and 10% of games were lost on time at 9 games at a time |
| 1b | Same bundle, rerun on the Mac Mini at 6 games at a time with a 100 ms time margin | `try/bundle1` | 300 | +13.9 ± 18.4 | +29.9 ± 39.3 | [0, 5] | moved: stopped at LLR 0.34 (no time losses) on 2026-12-19 when the test moved to gaovyx-server, since the Mac Mini kept going to sleep. Too few games to say anything |
| 1c | Same bundle on gaovyx-server (both engines rebuilt there, x86-64-sse41-popcnt, gcc 15), 24 games at a time | `try/bundle1` | 4,866 | **+8.9 ± 5.0** | +17.2 ± 9.8 | [0, 5] | **H1 accepted (passed)**, LLR 2.95 after 1h46m (about 2,800 games an hour), no time losses |
| 2 | SPSA tune of 17 search constants (10k pairs at 5+0.05), then the tuned values as constants vs master at 10+0.1 | `try/spsa1-tuned` (from `tune/spsa1`) | 21,398 so far | +2.3 ± 2.4 | +4.4 ± 4.7 | [0, 5] | running, LLR 1.70 at 15:44 on 2026-12-20 (SPSA itself: 10,000 pairs in 4h19m) |

## Notes on each idea

**1. bundle1.** All six patches come from other Stockfish contributors' Fishtest tests (credit:
JackYBT/shawnxu for the net, Benroc, tsoj, locutus2/sg, namahanna, tobi437a). Each one passed
Fishtest's STC SPRT in the last two weeks and none was in master on 2026-12-19. Some of them are
still being tested at LTC, and a few may fail there, so a gain at 10+0.1 may not carry to longer games.
Branches with each patch on its own: `try/new-net`, `try/record`, `try/se-node-count`,
`try/blending-node-type`, `try/se-cut-ttpv`, `try/quiet-check-see`.

**1c result.** bundle1 passed SPRT [0, 5] at 10+0.1 on gaovyx-server: +8.9 ± 5.0 Elo over 4,866 games
(pentanomial [16, 518, 1247, 630, 22]). That's the first thing here that counts as stronger than
Stockfish master a7af0dc9, but only at short time control, one thread, on this one box with an SSE4.1
build. Most of the gain is probably the new net, which is also the part most likely to land in
Stockfish master on its own soon. Not tested yet: longer time control (60+0.6), more threads, and an
AVX2 build. The Mac Mini's 1,500 games (+0.2 ± 9.8) were on a different machine and aren't counted.

**2. spsa1.** `lab/server-try2.sh` runs it all as a systemd user unit (`gaofish-try2`): SPSA with
24 workers (`lab/spsa.py`, state in `~/gaofish-work/spsa/spsa1.json`, resumes if stopped), then
`lab/apply_tuned.py` writes the tuned numbers into a7af0dc9 as plain constants on `try/spsa1-tuned`,
builds it and runs the same SPRT against master. Tuned values only count if that SPRT passes.

**2, SPSA result.** 10,000 pairs at 5+0.05 with 24 workers took 4h19m on gaovyx-server. Tuned values
(start in brackets): razorMargin 340 (339), futImp 2798 (2790), futRetBeta 705 (702), nmpDepth 15 (14),
nmpBase 352 (368), nmpEvalDiv 259 (261), nearNull 58 (57), pcBase 240 (242), pcImp 66 (66),
smallPc 403 (404), pvRed 528 (532), ttPvRed 964 (958), capFutBase 238 (234), capFutSlope 245 (238),
seeMargin 175 (173), cutRed 4225 (4267), cutRedNoTT 1072 (1031). Most moved less than one step size,
so this tune probably found little. They're committed as constants on `try/spsa1-tuned` (010bceb3),
and only count if the 10+0.1 SPRT against master passes.
