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
| 2 | SPSA tune of 17 search constants (10k pairs at 5+0.05), then the tuned values as constants vs master a7af0dc9 at 10+0.1 | `try/spsa1-tuned` (from `tune/spsa1`) | about 23,800 | +2.7 ± 2.3 | +5.2 ± 4.5 | [0, 5] | **H1 accepted (passed)** 2026-12-20 17:06, after a stop and resume from fastchess's saved state. Superseded by 4 |
| 3 | **bundle2**: latest Stockfish master (10aa82cd) + bundle1 + 12 more unmerged green Fishtest patches | `try/bundle2` | 1,276 | **+31.7 ± 10.2** | +59.7 ± 19.1 | [0, 5] | **H1 accepted (passed)** in 28 minutes |
| 3b | bundle2 with the newest green net nn-c4ea7c94357a instead of nn-010925df405f | `try/bundle2-c4ea` | 8,000 | +0.2 ± 3.9 | +0.3 ± 7.6 | [0, 5], max 8,000 games | no decision (LLR -0.72), so the net stays nn-010925df405f |
| 4 | **bundle2-tuned**: bundle2 + SPSA 2 (32 search constants, 30,000 pairs at 5+0.05) vs master 10aa82cd | `try/bundle2-tuned` (from `tune/spsa2`) | 1,322 | **+31.1 ± 9.9** | +59.0 ± 18.7 | [0, 5] | **H1 accepted (passed)** |
| 4b | bundle2-tuned vs bundle2 (does SPSA 2 help on its own?) | `try/bundle2-tuned` | 5,788 | **+7.5 ± 4.5** | +14.9 ± 9.0 | [0, 5] | **H1 accepted (passed)** |
| 4c | bundle2-tuned vs master 10aa82cd at **60+0.6**, Hash 64 | `try/bundle2-tuned` | 2,528 | **+15.0 ± 6.6** | +31.0 ± 13.5 | [0, 5] | **H1 accepted (passed)** in 5h35m |
| 4d | bundle2-tuned vs master 10aa82cd with **8 threads** each, 10+0.1, Hash 64, 3 games at a time | `try/bundle2-tuned` | 2,316 | **+16.2 ± 6.8** | +33.6 ± 14.2 | [0, 5] | **H1 accepted (passed)** |
| 5 | Net: fine-tune master's net nn-f12a5c2e781c on Colab (A100, 10.7B positions, bigger BT6 data mix, peak LR 5e-6), new net nn-b6f71bb64494 vs master's net, same 10aa82cd binary | `lab/net/` | 12,604 | -7.1 ± 3.3 | -13.1 ± 6.1 | [0, 2] | **H0 accepted (failed)**, LLR -2.95. The short trial (1.07B positions) was also -9.0 ± 12.0 over 1,000 games |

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

## Plan 2 (started 2026-12-20)

Alex wanted a bigger, clearer gain than +9 Elo at 10+0.1 on one thread. Honest ceiling first: Stockfish
master is the strongest engine there is, and the whole Fishtest community adds maybe 20 to 40 Elo a year.
Nobody gets a big jump with a weekend of CPU. What one person with one server can do:

1. **Rebase onto the latest master** (10aa82cd, 8 commits newer than a7af0dc9), so the base we beat is
   current Stockfish, not a week-old one.
2. **Stack every green Fishtest patch that isn't merged yet.** On 2026-12-20 the finished-tests page had
   18 gaining green tests not in master (Fishtest only shows the last 50 green tests without a login, so older
   ones are missed). `try/bundle2` has 18 of them as separate commits: bundle1's six, plus
   slider-pins NNUE dispatch, per-thread search bounds, skip razoring into the excluded move, deep LMR
   hinge, threat-indexed main history, more hindsight reduction when the opponent is much worse,
   futility pruning under threat, nearnull reduction scaled with depth, hindsight compensation scaled
   with the parent reduction, material-based optScale time management, singular margin history cap, and
   root aspiration fail-low beta. Five were ported by hand because master moved under them. Left out:
   Mineta's three movepicker/position micro-optimizations (big rewrites that clash with master's own
   refactor, and mostly target AVX2/AVX-512 speed, which this SSE4.1 test box can't show).
3. **Pick the net**: the newest green net (nn-c4ea7c94357a, STC only) against the LTC-confirmed
   nn-010925df405f.
4. **A bigger SPSA**: 32 search constants instead of 17, 30,000 pairs instead of 10,000, on the bundle
   itself (`lab/tune2.py`).
5. **Check it where it counts**: STC, then 60+0.6, then 8 threads each, all SPRT [0, 5] against master.
6. **No net training.** A Stockfish net is trained on billions of positions on GPUs for days. On this
   CPU it would take months and still lose to the nets above. Revisit when the RTX 5090 is back.

All of it runs unattended as `gaofish-plan2` (`lab/plan2.sh`, then `lab/plan2-stage3.sh`), logging to
`~/gaofish-work/plan2.log`. Expected timing at about 2,600 STC games an hour: bundle2 SPRT a few
hours, net check up to 3 hours, SPSA about 13 hours, STC checks about 6 hours, 60+0.6 about half a day
to a day, 8 threads about 10 hours. So roughly 2 to 2.5 days. Guess, not a promise: bundle2 lands
somewhere around +12 to +20 Elo at STC, SPSA adds 0 to 4, and the 60+0.6 gain is smaller than STC.

### Thinking ahead, not just Elo

Alex wants Gaofish to see further, not only score more. Plan 2 is already mostly search: 16 of bundle2's
18 patches change pruning, reductions, extensions or time use (the other two are the net and an NNUE
speedup), and SPSA 2 tunes only search constants: razoring, futility, null move, probcut, LMR, SEE
pruning and singular extension margins. Time use: bundle2 has tmpc3, which scales optimum time by
material taken instead of ply, so it spends more in sharp middlegames.

`lab/measure.py` (run by `lab/measure-queue.sh` as `gaofish-measure`, 8 cores) checks each version
against master side by side, one thread each, same position at the same moment:

- **Depth**: the 40 Stockfish bench positions at 1s, 10s and 60s: average depth, selective depth and speed
- **WAC**: 300 Win At Chess tactics at 1s: how many best moves found
- **Arasan 2026**: 199 hard test positions at 10s: how many found
- **STS v6**: 1,188 strategic positions at 1s: points out of 100 each

Depth is only a hint. A version that prunes more gets deeper without being smarter, and Stockfish
solves almost all of WAC anyway. A change only counts if it also passes SPRT.

### December 21 verified plan 2 results

The following completed matches were read from the server's plan2.log and the individual fastchess logs.

| Stage | Comparison | Games | W-L-D | Score | Elo ± reported 95% error | SPRT |
|---|---|---:|---|---:|---:|---|
| S1 | bundle2 vs sf-master-10aa82cd | 1,276 | 375-259-642 | 54.55% | +31.67 ±10.17 | H1 accepted |
| S2 | bundle2-c4ea vs bundle2 | 8,000 | 2004-2000-3996 | 50.02% | +0.17 ±3.94 | cap reached without acceptance |
| S4 | bundle2-tuned vs sf-master-10aa82cd | 1,322 | 385-267-670 | 54.46% | +31.09 ±9.92 | H1 accepted |
| S5 | bundle2-tuned vs bundle2 | 5,788 | 1528-1403-2857 | 51.08% | +7.50 ±4.52 | H1 accepted |
| S6 | bundle2-tuned vs sf-master-10aa82cd | 2,528 | 711-602-1215 | 52.16% | +14.99 ±6.56 | H1 accepted |
| S7 | bundle2-tuned vs sf-master-10aa82cd, 8 threads each | 2,316 | 646-538-1132 | 52.33% | +16.21 ±6.84 | H1 accepted |

S3 finished the 32-parameter SPSA tuning; the final candidate build is 9bdbbba4. S6 used 60+0.6, one thread per engine, 64 MB hash, paired UHO Lichess openings and nElo SPRT bounds [0,5]. Its final LLR was 2.95 and fastchess accepted H1.

On the 40-position depth benchmark at 60 seconds, bundle2-tuned averaged depth 43.35 versus 40.67 for master. The WAC, Arasan and STS results were mixed. The match is the primary strength evidence.

S7 ran 10+0.1 with 8 threads and 64 MB hash per engine, 3 games at a time, SPRT [0,5]. It finished at 00:20 PST on December 22 with LLR 2.97 (pentanomial [0, 216, 622, 316, 4]), and plan 2 ended there. So bundle2-tuned passed against current master at short time control, at 60+0.6, and with 8 threads, all on gaovyx-server's SSE4.1 build. Also: try 2 (spsa1-tuned vs a7af0dc9) passed at 25,184 games, +2.77 ±2.24, LLR 2.94.

## Big structural ideas vs bundle2-tuned (December 22-23)

Bigger search changes than single-constant tweaks, each on its own `research/` branch off
`try/bundle2-tuned` (9bdbbba4). Screened with 600-game pilots (300 pairs, 10+0.1, Hash 16, UHO
openings, colors swapped, 8 games at a time per lane at nice 5) on gaovyx-server. A pilot at or above
0 goes on to SPRT [0, 5] vs bundle2-tuned. Scripts and logs: `~/gaofish-work/bigideas/`.

| Idea | Branch | Games | Elo ± 95% | Pentanomial | Result |
|------|--------|------:|-----------|-------------|--------|
| Threat correction history: new eval-correction table keyed by which of our pieces are attacked | `research/threat-corrhist` (d55f0302) | 600 | -9.3 ± 15.6 | [6, 81, 139, 71, 3] | dropped |
| Continuation history for captures (ordering term + updates for captures) | `research/capture-conthist` (33a82cb8) | 600 | -4.1 ± 14.5 | [3, 75, 149, 72, 1] | dropped |
| Null-move threat: reduce less for moves answering the null-move refutation, and under mate threat | `research/nmp-threat` (b074fd96) | 600 | -1.7 ± 14.6 | [1, 79, 144, 74, 2] | dropped |
| TT-predicted node type: cut node with a failing-low TT upper bound treated as an all node | `research/tt-node-type` (32ecaee5) | 600 | -7.5 ± 15.8 | [5, 86, 129, 77, 3] | dropped |
| Threat-indexed pawn history (destination attacked or not) | `research/threat-pawnhist` (ad4e9907) | 600 | -22.0 ± 13.8 | [3, 83, 166, 45, 3] | dropped (clearly worse) |
| Complexity time management: more time when root search score and static eval disagree | `research/complexity-tm` (ad66df41) | 600 pilot + 5,526 SPRT | pilot +0.6 ± 13.3; SPRT **-5.2 ± 4.6** | SPRT [11, 683, 1459, 598, 12] | **failed** (H0 accepted, LLR -2.97) |
| Quiet checks (up to 3, SEE >= 0) at the first quiescence ply | `research/qsearch-checks` (a64d3e62) | 600 pilot + 7,112 SPRT | pilot +13.3 ± 13.9; SPRT **-3.8 ± 4.1** | SPRT [19, 864, 1860, 801, 12] | **failed** (H0 accepted, LLR -2.95) |
| PV recapture extension (even recaptures on the last capture square) | `research/pv-recapture-ext` (8fec0531) | 600 | -9.3 ± 13.5 | [1, 76, 161, 62, 0] | dropped |
| Root-gap time allocation (Windows Codex): time x1.18 when the best root move's average leads the best alternative by <= 20, else x0.75 | `research/root-gap-time-allocation` (370a3dbd, pushed as d2cb0b30, same diff) | 600 PC pilot + 4,140 server SPRT | PC pilot +7.0 ± 13.5; SPRT **-7.4 ± 5.3** | SPRT [11, 517, 1103, 425, 13] | **failed** (H0 accepted, LLR -2.95) |

**Windows PC Codex results (December 22-23), for the record:**

- `research/near-alpha-plus-threat` (2e3a1479): +8.0 ± 10.5 in 1,000 games on the PC, but the
  2,000-game confirmation on the server with a fresh seed came out **-6.3 ± 7.7** (473-509-1018).
  Not an improvement. So `research/combined-root-time` (9e2f894b, near-alpha+threat plus root-gap)
  was not tested further; root-gap is tested on its own instead.
- LMR policy fit (`lmr-policy`, search-lmr-policy.cpp): **-17.7 ± 11.6** in 1,000 server games. Dropped.
- Root-gap and complexity-tm both change only how time is spent, so if both pass they will be
  tested stacked, since they could overlap.

The LMR-audit dataset on the Windows PC turned out to have 3,834 labeled decisions with only 41
positives, too few to train a learned reduction policy that could beat the hand-tuned one, so that
idea was not tried.

## Plan 2 results (finished 2026-12-22 00:20)

`try/bundle2-tuned` beats current Stockfish master (10aa82cd) in every SPRT we ran: +31 Elo at 10+0.1,
+15 at 60+0.6, +16 with 8 threads. All of them passed [0, 5]. Things to keep in mind:

- An SPRT that stops early overstates the Elo a bit (it stops on a lucky streak more often than an
  unlucky one). The +31 at STC came from only about 1,300 games, so read it as "clearly better,
  probably +20 to +30". The 60+0.6 result (+15 ± 6.6) is the most honest headline.
- Almost all of the gain comes from other people's Fishtest patches that aren't merged yet. Some of
  them only passed at STC on Fishtest and may fail at LTC there. As Stockfish merges them, the gap to
  master will shrink. Our own part is the stacking, the porting and SPSA 2, which is worth +7.5 ± 4.5
  at STC by itself (4b).
- One box only: gaovyx-server, SSE4.1 build, with llama-servers running beside it.
- The newest net (nn-c4ea7c94357a) was no better than nn-010925df405f here (+0.2 ± 3.9 over 8,000 games).

### Depth and test suites

Each version against master side by side, one thread, same moment, same load (`lab/measure.py`).
Depth is the average over the 40 bench positions.

| | depth 1s | depth 10s | depth 60s | seldepth 60s | WAC 1s (/300) | Arasan 10s (/200) | STS 1s (% of max) |
|---|---|---|---|---|---|---|---|
| master a7af0dc9 | 18.6 | 29.9 | 40.0 | 49.6 | 277 | 164 | 95.7% |
| bundle1 | 18.3 | 29.6 | 40.2 | 51.4 | 274 | 158 | 95.4% |
| master 10aa82cd (run beside bundle2) | 18.3 | 30.2 | 40.8 | 48.6 | 276 | 165 | 95.2% |
| bundle2 | 18.3 | 29.8 | 41.9 | 53.4 | 273 | 167 | 94.6% |
| master 10aa82cd (run beside bundle2-tuned) | 18.7 | 30.5 | 40.7 | 47.8 | 276 | 162 | 95.5% |
| **bundle2-tuned** | **19.2** | **32.1** | **43.4** | **50.4** | 272 | **167** | 95.3% |

What it says: bundle2-tuned searches about 1.6 plies deeper at 10s and 2.7 plies deeper at 60s at the
same speed, so it does look further ahead in the same time. It finds 5 more of the 200 hard Arasan
positions at 10s (167 vs 162). On the easy WAC tactics and the STS positional suite it's the same as
master within noise (WAC 272 vs 276 and STS 95.3% vs 95.5%, both less than the run-to-run spread at 1s
on a loaded box). So it's deeper and stronger in games, but these suites don't show it finding
different best moves.

**Outcome of this round:** none of the 10 structural ideas or the 3 Windows Codex ideas beat
bundle2-tuned. Every pilot that looked positive (near-alpha+threat +8.0, root-gap +7.0,
qsearch-checks +13.3) came out negative in its full SPRT or confirmation, which is what pilot noise
of about ±14 Elo looks like. With no passing idea there was nothing to combine. bundle2-tuned stays
the main version on master.
