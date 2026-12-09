# Agent notes: CMPE499 Penalty Shootout League

Handoff notes for any agent (or person) continuing this work. Read this before touching `Strategy.hs`.
Last updated: 2026-12-09.

---

## 1. Ground rules from the user

- **Never publish or upload anything** (no league website upload, no artifacts, no external posting). The user uploads `Strategy.hs` themselves.
- The user says the professor emailed permission to use AI. The PDF (section 12) is older and forbids AI-written code/report. Not our call; flag it, don't lecture.
- The written report (3–4 pages) must be written by the students themselves. Supply data/experiments, not report prose, unless explicitly asked.
- User preferences: short, precise replies; no LaTeX; step by step when explaining. The user sometimes writes in Turkish; answer in the language they use.
- Deadline in the PDF: 6 Dec 2026 23:59 (already passed on 2026-12-09; the user was told to confirm whether uploads still count).

## 2. The assignment in one paragraph

Write a pure Haskell module `Strategy (shoot, keep)` with
`shoot :: State -> Gen -> Shot` and `keep :: State -> Gen -> Zone`. Each match: 5 kicks per team, all 10 played; win 3, draw 1, loss 0. Round robin, each pair meets once per league leg; ranking = points, goal diff, goals scored, wins, name. Grading: 25 code correctness, 25 functional code quality, 25 report, and league rank (ranks 1–5 all get the same top league points, so **robustly staying top 5 matters more than maximising points**). Limits: one file ≤ 64 KB, Safe Haskell, GHC 9.4.7 on the server, 1 s and 512 MB per decision, no IO. Server compiles and plays 2 test matches vs `house_random` on upload; max 30 uploads / 24 h.

## 3. Environment

- macOS arm64. Haskell installed with GHCup (non-interactive): GHC 9.4.7 + cabal 3.16 in `~/.ghcup/bin`. **Prepend it to PATH**: `export PATH=$HOME/.ghcup/bin:$PATH` (shell profile was not modified).
- Python 3 (miniconda) with numpy/scipy is available for offline maths.
- Build the kit: `cabal build lib:penalty-kit exe:play exe:bot` from `penalty-kit/`.
- **Kit bug (not ours):** `exe:league` (`app/League.hs`) fails to compile: its import `Penalty.Types (HistoryEntry (..), KickRecord)` lacks the `State` fields used in a record update. Plain `cabal build` therefore errors at the end; build the named targets instead. Do not "fix" kit files unless the user asks.
- The git repo root is the user's home directory; nothing has been committed. Don't commit unless asked.

## 4. Files

| Path | What |
| --- | --- |
| `Strategy.hs` | **The submission.** Final version (= `lab/versions/V4_final.hs`). |
| `PenaltyLeague_Project.pdf` | Assignment text. |
| `src/Penalty/*.hs`, `app/*.hs` | Kit (types, RNG, physics, referee, house bots). Don't edit. |
| `lab/` | Local experiment harness (never submitted). |
| `lab/Arena.hs` | League simulator closer to the official format than the kit's: every leg each pair plays ONE match, all six histories grow kick by kick, optional hidden aims. |
| `lab/Opponents.hs` | 18 opponent bots (3 house bots + 15 classmate-style bots). |
| `lab/Variants.hs` | Which versions/params of our bot enter the league. Edit this to test ideas. |
| `lab/sync.sh` | `./sync.sh SRC ModuleName` copies a strategy file to `lab/gen/ModuleName.hs`, replacing the export list so internals (`shootWith`, `Params`, …) are importable. Run `./sync.sh` after every change to `Strategy.hs` (creates `StrategyLab`). |
| `lab/par.sh` | `./par.sh JOBS SEEDS_PER_JOB [arena args]` runs arena in parallel on disjoint seeds and merges tables (`merge.py`). |
| `lab/solo.sh` | `./solo.sh "candA candB" JOBS SEEDS [args]` enters each candidate ALONE (plus `v2` as a strong rival) into the same field. **The most trustworthy comparison.** |
| `lab/Timing.hs` | Worst-case decision time with synthetic histories: `$(cabal list-bin timing) 5000`. |
| `lab/payoff.py` | Python: payoff matrix + Nash equilibrium via LP. |
| `lab/versions/` | Frozen versions: `V2.hs`, `V3.hs`, `V4_final.hs`. To use one as an opponent: `./sync.sh versions/V3.hs StrategyV3`, add it to `other-modules` in `lab/lab.cabal` and to `Variants.hs`. |
| `lab/results/` | Raw outputs of the main experiment runs. |

Arena flags: `--legs L --seeds N --seed S --hide-aim --variants "a b" --no-pool --focus NAME`. Build with `cd lab && cabal build arena`. A 25-team, 4-leg, 24-seed run takes ~8–10 min on 8 cores.

## 5. Analysis of the game (offline, `lab/payoff.py` and `goalProbability` in Haskell)

The public physics is a zero-sum 18 × 9 matrix game per kick (18 shots = 9 zones × Placed/Power, 9 keeper zones).

Key fact used in the code: save probability = cap · gx(x) · gy(y) · H(y), so
P(goal | shot, keeper) = P(x on) · P(y on) − cap · E[1on · gx] · E[1on · gy · H]: only **1-D integrals** are needed (midpoint grid of 1200 points on [−6, 6]). Matches the 2-D Python Gauss–Hermite result.

Selected values (goal probability):
- Best shots vs a uniformly random keeper: CD Power 0.882, CM Power 0.877. Worst: LU/RU Power 0.602.
- Best keeper vs a uniformly random shooter: stay CM (concedes 0.661 vs ~0.78 for other zones).

**Nash equilibrium (value 0.7822 goals per kick):**
- Shooter: LD Placed 0.1947, LU Placed 0.1893, RD Placed 0.1947, RU Placed 0.1893, CD Power 0.2319.
- Keeper: LD 0.0852, LM 0.2331, CM 0.3634, RD 0.0852, RM 0.2331.

Because each kick is a binary outcome and all 10 kicks are played, maximising P(goal) per kick is optimal regardless of score; there is no score-dependent risk trick.

## 6. Final strategy architecture (`Strategy.hs`)

1. **Physics + `payoffTable`** (computed once as a CAF). Physics re-implemented; does not import `Penalty.Physics` (may not be available on the server).
2. **Nash baseline** `nashShooter` / `nashKeeper` (hard-coded LP solution).
3. **History replay**:
   - `keeperEvents`: the opponent's past dives (`oppAllFaced`) with the context the keeper had: kick number, that shooter's earlier shots in the pairing, the shooter's league-wide shots, and its own earlier dives.
   - `shooterEvents`: the same idea for the opponent's past shots (`oppAllShots`).
   - Hidden aims: `shotEvidence` turns a ball position into a likelihood over the 9 aims (Gaussian scatter, clamp at y = 0.11 handled with a CDF).
   - `leagueView`: for kicks the opponent played against US, it rebuilds our exact league history at that moment (matched by leg, kick, ball position, round). For kicks against third teams, the pairing history serves as a proxy.
4. **Experts** (each returns a distribution over the opponent's next action):
   - Keeper model: Nash, uniform, echo our last shot, mirrored echo (viewpoint confusion), our zone frequency, mode of our zones (+mirror), best response to our pairing frequency, echo/mode/best-response/soft best-response to our *league-wide* history.
   - Shooter model: Nash, uniform, win-stay-lose-shift, best response to our dive frequency, best response to our last dive, aim away from our last dive, best response (hard/soft) to our league-wide dives.
   - `habitExperts` (both roles): own discounted frequency, repeat last, Markov "what follows a similar previous action", "what follows the same result", same kick number (scripted sequences).
5. **`predictWith`**: Bayesian mixture. Score = log prior + Σ decayᵢ · log p(observed). Every expert is smoothed with a uniform mix. Returns the mixed prediction and the amount of evidence.
6. **Decision**: softmax of expected goals against the prediction (shooter) or of goals conceded (keeper), mixed with Nash by `nashShare` (Nash weight shrinks as evidence grows).

Final `defaultParams`: smoothing 0.06, decay 0.90, window 120, temperature 0.003 (both roles), Nash floor 0.0, Nash half-life evidence 0.5.

Performance: 25–60 ms per decision even with 20,000-entry histories (`Timing.hs`); the server limit is 1 s. Compiles with `-Wall` and no warnings in `Strategy.hs`. File size about 22 KB.

## 7. Version history and what was tried

| Version | Change | Outcome |
| --- | --- | --- |
| V1 (not saved) | Physics + Nash + 10 keeper / 8 shooter experts; smoothing 0.12, decay 0.97, window 300, temp 0.015, Nash floor 0.15, half 8 | 1st in a 16-team league, 2.11 pts/match (next best 1.85). |
| Param sweep on V1 | Nash floor, temperature, decay, smoothing, half-life | All variants in 1.70–1.82 (noise). Trend: more exploitation (lower floor, colder, faster trust) is slightly better. |
| V2 (`versions/V2.hs`) | Added `habitExperts` (Markov, result-conditioned, kick-number) via `Act` records; temp 0.008, floor 0.05, half 2 | Big gains vs scripted bots (`sequence` +2.0, `cycle` +2.2 goals/match). |
| V3 (`versions/V3.hs`) | Added league-wide context (`leagueView`, `kcShooterAll`, `scKeeperAll`) and league-wide/soft best-response experts | Beat V2 head-to-head (+0.46 GD/match); vs `fictitious` improved +1.6 → +2.5. |
| V4 final | Params only: smoothing 0.06, decay 0.90, window 120, temp 0.003, floor 0, half 0.5 | Solo test (20 teams, 5 legs, 24 seeds, hidden aims): **2.333 pts/match, avg rank 1.04 (1st in 23/24)** vs V3 2.265, rank 1.25. |

Solo test, all candidates (pts/match, avg rank): best/V4 2.333 (1.04), best_temp008 2.304 (1.38), best_floor03 2.281 (1.29), v3 2.265 (1.25), best_decay85 2.249 (1.38).

Final bot vs field (solo run, points/match): nash ≈1.26 (GD −0.11), soft_fictitious 1.93, v2 1.78; all naive bots 2.1–3.0.
Kit `play` sanity checks (40 matches): 84–27 vs house_random, 100–13 vs house_corners, 110–5 vs house_echo, 59–50 vs self; hidden aims 82–28 vs random. The `bot` stdin protocol was tested and answers correctly.

## 8. Lessons about experiments (important for future tuning)

- **Noise is large.** Per-match points have SD ≈ 1.3. Differences under ~0.05 pts/match between our variants are not meaningful, even with 2,000+ matches, because results also depend on which other adaptive bots are in the league.
- **Sibling interference:** putting many variants of our own bot in one league makes them exploit each other intransitively (e.g. a variant beating its parent head-to-head while scoring less overall). Use `solo.sh` (one candidate at a time, same seeds) for decisions.
- **Position bias was checked and ruled out:** two identical copies split head-to-head at −0.006 GD.
- Weak spots: against a pure Nash player we are about even or slightly negative (−0.06 to −0.1 GD with floor 0), because noisy predictions pull us onto shots outside the Nash support. Against `no_repeat`/`freq`/`soft_fictitious` margins are only +0.2 to +0.6 GD: there is little to exploit there.

## 9. Ideas not yet tried (candidates for next steps)

- Restrict exploitation to the Nash support (or add a small Nash floor) when the Nash expert dominates the posterior, to recover the small loss against Nash-like bots.
- A "restricted Nash response" (maximise EV against the prediction subject to losing at most ε against best play) instead of softmax plus Nash mixing.
- Opponent-ID-specific priors are impossible (IDs reset per run), but the *population* of opponents in the current run could serve as a prior for a new opponent (e.g. the average habits seen across `myAllFaced`).
- Shooter-side echo expert (the opponent copies OUR last shot when it shoots, like `house_echo`): needs cross-role ordering within a kick number, which is ambiguous in the records. Skipped.
- Server details still unknown: whether opponents' aims are hidden (code handles both), and whether `oppAllFaced` includes the current pairing (assumed yes, as in the kit's `League.hs`).
- Once real league data exists: download CSV/JSON from "My data" and add opponents that imitate observed classmate behaviour to `Opponents.hs`.

## 10. Quick recipes

```bash
export PATH=$HOME/.ghcup/bin:$PATH
cd ~/Downloads/penalty_cmpe499
cabal build lib:penalty-kit exe:play exe:bot          # compile check (Safe Haskell)
cabal run -v0 play -- house_random --legs 40 --quiet   # sanity vs house bot
cd lab && ./sync.sh && cabal build arena               # refresh lab copy of Strategy.hs
./solo.sh "best v3" 8 3 --legs 5 --hide-aim            # fair comparison of candidates
$(cabal list-bin timing) 5000                          # decision-time check
```
