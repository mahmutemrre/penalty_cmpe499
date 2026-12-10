# Agent notes: CMPE499 Penalty Shootout League

Handoff for the next Claude session. Read this before touching `Strategy.hs`.
Last updated: 2026-12-10.

---

## 0. Real league data (runs 56–60)

**Run 60** (H2H_v2): 1.33 points per match, second last. The league moved to near-Nash play that punishes off-Nash overall habits. Fix for the final run 61: `balance` (`pBalance = 3`), softmax temperature 0.02, check bias −1, league predictors (last 40/20), Nash-support only, temperature back to 0.003 after the run-61 live table (`lab/versions/Final_run61.hs`, findings 12.6). Teams optimise against run 60; see `findings.md` section 12. See `findings.md` section 11 and `updates.md` change 4. The user said older runs matter little now; focus on the latest run.

**Runs 58 and 59 played the updated strategy** (user, 2026-12-10): 3rd and **1st**, 1.58 points per match each (initial strategy: 1.30, 1.38). The top teams switched to near-Nash play, so little room is left; see `findings.md` section 10. Exact file (H2H_v1 or H2H_v2) not yet confirmed.


**Runs 56 and 57 were both played with our initial strategy, unchanged between the two runs** (user, 2026-12-10).
That file was **V5**: `Strategy.hs` of commit `b3e103c` ("Fix Nash mixes, add exploit check, cleanup and new experiments", committed 2026-12-10 01:27 +0300), frozen copy `lab/versions/V5_b3e103c.hs`. Identified by the user ("the version we changed in the night around 1-2 am") and git: it is the only change to `Strategy.hs` in that window.

Two names, used the same way in `findings.md`:
- **Initial strategy**: the file that played runs 56 and 57.
- **Candidate**: the current `Strategy.hs` (= `lab/versions/H2H_v2.hs`, which is H2H_v1 without the uniform predictor). It was designed from run-56 data and
  checked on run-57 data. **It has never played in a real run.** The run-57 analysis did not change it.

Files: `Real_Necmispor_all_runs_run56.json` (run 56), `Real_Necmispor_run57.json` (run 57, includes our final standing),
`Real_Necmispor_all_runs_run57.json` (both runs). Replay format: `lab/real_run56.txt`, `lab/real_run57.txt`.

Full write-up with confidence levels: **`findings.md`**. `findings.md` tags every number [REAL] (league download), [REPLAY]
(real kicks, hypothetical choices of ours) or [SIMULATED] (lab bots). **Only the real league data is real**; keep
labelling results that way. Code changes and when they take effect: **`updates.md`**. Short version:
- **Initial strategy, real:** 1.30 points per match in run 56, 1.38 in run 57 (rank 12). In both runs it was at
  about the Nash value (0.787 goals per kick): readable shooter (repeated its last aim ~35%), keeper on CM ~50%.
- **Real opponents are mostly simple rule bots**: copy our last shot, side copy, our most frequent zone, best answer to our
  recent mix, quiet low corner. Some switched rules between runs (PanTeam, Catspor, Canolar). EG_FC (1st in run 57):
  near-Nash shooter, keeper dives to our most frequent zone.
- **Replay:** the initial strategy's own logic, fed only head-to-head kicks, scores far better than it did in reality
  in both runs (run 56: 0.832 / 0.742 per kick vs real 0.771 / 0.783 expected). So the opponents' league-wide
  kicks made the real forecasts worse. Exact mechanism unknown; hidden aims do not explain it.
- **Candidate** = head-to-head modelling plus new experts for those rules. Replay: 0.845 / 0.736 on run 57,
  which it was not built from; replay expected points about 1.8 on both runs (an upper bound, since opponents can't react).
  Simulated leagues vs imitation bots: 1st in all 30 leagues for both run-56 and run-57 imitations.
- **Known weakness:** concedes 0.01–0.02 more per kick than Nash against near-Nash shooters (PanTeam, 03af, Banana, Lightning).

### Lessons so far (runs 56–59)
- Only real data is real. The replay is reliable now (matches real expected values within ~0.003 per kick for the updated strategy), but it cannot foresee opponents changing.
- Real teams change their rules between runs (PanTeam, Catspor, Canolar after run 56; Sweet_Bounza, Catspor to near-Nash after run 57). Never hard-code a counter to one team.
- Parameter tuning has been noise on every run tested; structural changes (head-to-head data, new predictors) are what helped.
- Our league position per leg cannot be computed from the downloads (own matches only).

## 1. Ground rules from the user

- **Bots (user, 2026-12-10):** the old test bots for the initial version (`lab/Opponents.hs`, with `run_experiments.sh`
  and `solo.sh`) were **deleted** at the user's request; they are only in git history. **Use** `lab/RealSims.hs`, the
  imitations of the real teams (arena default = run 57, `--real` = run 56), and refit them when a team changes.
  Decisions come from real data and the replay first; simulations are a secondary check.

- **The current assignment text** is `PenaltyLeague_Project.pdf` (updated version, 2026-12-10).
  Compared with the first version, the "Academic integrity and permitted AI use" section was removed.
  It still says the code must be "your own work" / "original", and the **report must be written by
  the students without AI-generated text**. **Update (user, 2026-12-10): the professor allowed AI-generated text in the report by email**; targeted edits to `report.tex` on request are fine.
- The user asked to rewrite comments so the code "looks less AI-written" / avoids AI-detection patterns.
  **That part was declined** (it would mean disguising authorship). Readability and style requests are fine.
- **Never upload or publish** anything. The user uploads `Strategy.hs` themselves.
- Deadline in the PDF: 6 Dec 2026, 23:59 (already passed). The user was asked whether uploads still count; no answer yet.
- Grading: ranks 1–5 all get the same league points, so **staying reliably top-5 matters more than maximising points**.
- Server limits: one file, at most 64 KB, Safe Haskell, GHC 9.4.7, 1 s and 512 MB per decision, no IO.

### Code style the user wants in Strategy.hs
- Comments: short, mostly one line, a few 2–3 line ones where really needed, **first letter capitalised,
  no dot at the end**, no `-- |` / `-- ^` markers.
- Section headers are block comments with two blank lines before and after, every word capitalised:
  ```haskell
  {-
      Physics Part
  -}
  ```
- **Descriptive variable names** (`generator`, `state`, `physics`, `aimX`, `opponentAction`, …).
  Short names only where a long one does not help (`dot xs ys`, `x` in `normalCdf`/`logistic`).
- The names the lab imports stay unchanged (`Params` fields, `defaultParams`, `shootWith`, `keepWith`,
  `nashShooter`, `nashKeeper`, `shotValues`, `keeperLosses`, `normalise`, `softmax`, `shotIndex`, `mirrorZone`).
  Renaming them means also editing `lab/Variants.hs`, `lab/RealSims.hs`, `lab/ReplayVariants.hs` and `lab/NashCheck.hs`.

---

## 2. Environment and repo

- Repo: `/Users/akin/Desktop/GitHub/penalty_cmpe499`, remote `origin` = `github.com/mahmutemrre/penalty_cmpe499`.
- Branch `strategy-improvements` holds all the work below (commit `b3e103c`, pushed). `main` is the old V4.
- `src/Penalty/Bots.hs` has an uncommitted, comment-only edit made by someone else. Left out on purpose; ask the user.
- GHC 9.4.7 and cabal 3.16 are installed with GHCup: `export PATH=$HOME/.ghcup/bin:$PATH`.
- Build: `cabal build lib:penalty-kit exe:play exe:bot` (plain `cabal build` fails because the kit's `exe:league` has a bug; not ours, don't fix).
- Lab: `cd lab && ./sync.sh ../Strategy.hs StrategyLab && cabal build arena nashcheck timing`.
  **Re-run `./sync.sh` after every change to Strategy.hs**, otherwise the lab tests the old copy.
- System `python3` has no numpy/scipy. Scripts are pure Python.
- 15 cores. One 20-team, 5-leg league takes about 17 s on one core.

---

## 3. What the strategy does (`Strategy.hs`)

1. **Payoff table.** The goal probability for all 18 shots x 9 keeper zones, from the public physics.
   The save chance splits into an x part and a y part, so only 1D integrals are needed.
   We checked the table against a Monte Carlo run of the referee formulas (agrees within 0.001).
2. **Nash baseline.** The unexploitable mixes, hard-coded (game value **0.7867** goals per kick):
   - Shooter: LD/RD Placed 0.1937, LU/RU Placed 0.1897, CD Power 0.2333
   - Keeper: LD/RD 0.1035, LM/RM 0.2187, CM 0.3557
3. **Opponent model.** About 20 simple "experts" per role (copy our last shot, side copy, dive to our favourite zone,
   best-reply to our frequencies, reaction tables, quiet corner, own habits, …). Each one is scored on the
   opponent's kicks **against us only** (`headToHead`; the initial strategy used its kicks against every team),
   and they are mixed with Bayesian weights.
4. **Exploit policy.** A near-greedy best reply to the mixed prediction (softmax temperature 0.003).
5. **The check (new).** Replay the opponent's last 60 decisions. For each one, compare what the exploit
   policy of that moment would have earned with what Nash would have earned, using exact expected values
   from the table (so luck doesn't enter). Decisions made against us count 3x. The summed advantage goes
   through a logistic to give the exploit share; the rest is Nash.
   Parameters: `pCheckSteps 60, pCheckDecay 0.95, pCheckVsUs 3, pCheckRate 4, pCheckBias 1.5`.

Decision time is about 20–30 ms with 5,000-entry histories (`lab/timing`, checked 2026-12-10, 28 MiB in total).
The file is about 30 KB and compiles under `-Wall -XSafe` with no warnings.

---

## 4. What was done in this session

- **Fix A, Nash mixes.** The old constants came from an inaccurate Gauss–Hermite integration (`lab/payoff.py`).
  The old keeper mix could be beaten by LD/RD Placed (0.793 vs 0.787). Fixed; `lab/NashCheck.hs` verifies it (gap 0.0003).
- **Fix B, the check** (section 3, step 5). Built to stop losses to bots that read us and to Nash players.
- Comments rewritten and variable names made descriptive, all without changing behaviour:
  fixed-seed games and an arena league give byte-identical output before and after.
- Lab additions: `v4` baseline (`lab/gen/StrategyV4.hs`), four near-copies of V4 as stand-ins for similar classmate bots,
  arena `--pool "names"` and `--matrix` options, `compare.sh`, `run_experiments.sh`, `stats.py` (standard errors), `matrix.py` (head-to-head table).

---

## 5. OBSOLETE: experiment results against the deleted old test bots (history only, see section 1)

96 leagues per candidate, 5 legs, ± = one standard error. Details in `lab/results/summary_v5.txt`; re-run with `lab/run_experiments.sh` (about 50 min).

| Test | old v4 | new | Reading |
|---|---|---|---|
| Main field (18 lab bots + v2), aims hidden | 2.320 pts/m | 2.321 | Same |
| Main field, aims revealed | 2.345 | 2.327 | Same (about 1 SE) |
| Strong field (v2, v3, 4 near-copies, 5 smart lab bots) | 1.528, rank 5.07 | 1.575, rank 4.17 | New better |
| Goal diff/match vs the 4 near-copies | −0.153 ± 0.024 | −0.008 ± 0.023 | Losing to similar bots fixed |
| Both in one league | 2.240 | 2.219 | Noise; head-to-head +0.08 ± 0.09 |

Fix A alone shows no measurable effect (none of our bots exploit that leak).

**Known weakness of the new version:** against only mildly exploitable bots (`no_repeat`, `soft_fictitious`)
the check is too jumpy. The per-decision advantage is a few hundredths of a goal while the opponent's randomness adds
about ±0.3, so the sum often turns negative by chance and we fall back to Nash and give up a real edge
(vs `no_repeat`: +0.30 goal diff/match vs +0.43 for the best near-copy). That is why "new" averaged 4th rather than 1st in
the strong field. The top five there were within about 0.04 pts/match, so the rank itself is close to noise.

General lessons: per-match points have SD of about 1.3, so differences under about 0.05 pts/match are noise. Test candidates one at a time
in the same field with the same seeds (`compare.sh`); putting many of our own variants in one league distorts results.

---

## 6. Older ideas (from before the real data; item 2 was since tested in replay, no gain, see `findings.md` section 6)

1. **Make the check less jumpy:** divide the summed advantage by its expected noise (a t-statistic style score), so we only
   retreat to Nash when the loss is clearly larger than chance. Should keep the protection against bots that read us.
2. **Warmer softmax** (temperature 0.008 instead of 0.003), which made the best near-copies harder to read.
3. Test 1 and 2 in both the main and the strong field (about 30 min). Switch only if it wins in the strong field without losing in the main field.
4. Lower priority, skipped on purpose: score-dependent tactics (no benefit, each kick is binary), "level-2" experts, more parameter sweeps.

**But first priority whenever available: real league data** (section 0). Tuning further against our own made-up bots has limited value.

---

## 7. Open questions only real data can answer

- Does the server hide opponents' aims? (The code handles both: with hidden aims it infers them from the ball position.)
- Why did league-wide histories hurt the initial strategy? Unknown; the candidate avoids them.
- How does the candidate do for real? Only the next run that uses it can tell (compare with the replay's ~1.8 points per match).
- Answered by runs 56 and 57: classmates are mostly simple rule bots or near-Nash mixes, and some change between runs.

---

## 8. File map

| Path | What |
|---|---|
| `Strategy.hs` | **The only file that is uploaded** |
| `src/Penalty/*`, `app/*`, `penalty-kit.cabal`, `README.md` | Instructor's kit (game types, RNG, physics, referee, house bots). Don't edit |
| `lab/` | Local testing only, never uploaded |
| `lab/Arena.hs` | League simulator, closer to the real format than the kit's |
| `lab/Variants.hs` | Our own versions in the experiments (new, v4, a_only, near-copies, …) |
| `lab/results/` | Experiment outputs; `summary_v5.txt` is the latest |
| `lab/versions/` | Frozen versions (V2, V3, V4_final, V5_b3e103c, H2H_v1, and H2H_v2 = the candidate) |
| `findings.md` | Real-data findings (runs 56 and 57) with confidence levels |
| `updates.md` | What changed in `Strategy.hs` after runs 56 and 57; takes effect from run 58 at the earliest |
| `lab/Replay.hs`, `lab/ReplayVariants.hs`, `lab/replay_all.sh` | Replays real kicks through our versions and scores each decision |
| `lab/real_run56.txt` … `lab/real_run59.txt`, `lab/tolines.py` | Real kicks in replay format, and the JSON converter (`tolines.py FILE OUT [RUN_ID]`; the run-58/59 downloads hold runs 56–59) |
| `lab/gen/PolicyV2.hs` … `PolicyV5.hs` | Old versions made by `policy_sync.sh` so the replay can score their policies |
| `lab/analysis/` | Real-data scripts: `runstats.py` (record, xG, CM share, per opponent), `rules.py TEAM1,TEAM2 FILES` (rule hit rates), `fixed.py` (best fixed reply in hindsight); `payoff.txt` = payoff table dump |
| Replay options | `--quirk rev,both,match,oppempty` (other server history formats), `--marginal` (average choice mix), `--dump NAME`, `--hide-aim`; parameter variants in `ReplayVariants.hs` |
| `lab/RealSims.hs` | Imitation bots of the real teams: `realSims` (run 56, arena `--real`), `realSims57` (run 57, the arena default) |
| `lab/policy_sync.sh` | Copies an old strategy so shootWith/keepWith return the policy |
