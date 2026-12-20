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
| 1c | Same bundle on gaovyx-server (both engines rebuilt there, x86-64-sse41-popcnt, gcc 15), 24 games at a time | `try/bundle1` | running | | | [0, 5] | running since 2026-12-19 23:00 (systemd user unit gaofish-sprt-bundle1, about 2,800 games/hour, no time losses so far) |

## Notes on each idea

**1. bundle1.** All six patches come from other Stockfish contributors' Fishtest tests (credit:
JackYBT/shawnxu for the net, Benroc, tsoj, locutus2/sg, namahanna, tobi437a). Each one passed
Fishtest's STC SPRT in the last two weeks and none was in master on 2026-12-19. Some of them are
still being tested at LTC, and a few may fail there, so a gain at 10+0.1 may not carry to longer games.
Branches with each patch on its own: `try/new-net`, `try/record`, `try/se-node-count`,
`try/blending-node-type`, `try/se-cut-ttpv`, `try/quiet-check-see`.
