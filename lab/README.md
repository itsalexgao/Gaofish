# Gaofish test lab

How every change is tested, roughly like Fishtest's STC:

- Engines: `dev` (the change) vs `base` (unmodified Stockfish at the same upstream commit).
- Time control 10+0.1, Threads=1, Hash=16 for both.
- Openings: `UHO_Lichess_4852_v1.epd` from official-stockfish/books, random order, each opening played twice with colors reversed.
- Adjudication like Fishtest: draw after move 34 if |score| <= 20cp for 8 moves, resign at 600cp for 3 moves (both sides agree).
- SPRT with alpha = beta = 0.05 and normalized Elo (nElo) bounds, pentanomial model (fastchess `model=normalized`).
- Runner: [fastchess](https://github.com/Disservin/fastchess), on Alex's Mac Mini (Apple M6, 12 cores), concurrency 6 (it was 9 at first, but about 10% of games were lost on time, so it was lowered and fastchess gets a 100 ms time margin).

Scripts:

- `lab/build.sh <git-ref> <name>` builds a branch with `make profile-build ARCH=apple-silicon` into `$LAB/engines/<name>`.
- `lab/sprt.sh <dev> <base> [elo0] [elo1] [concurrency]` runs an SPRT and writes logs and PGNs under `$LAB`.
- `lab/spsa.py` tunes search parameters with SPSA (see the file).

`$LAB` defaults to `~/Projects/gaofish-lab` (engines, book, nets, logs, PGNs; not in git).
