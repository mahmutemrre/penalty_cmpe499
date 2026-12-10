# Findings from real league data: runs 56 to 60

Last updated: 2026-12-10. Sources: the "My data" downloads, covering every kick we took or faced.
- Run 56: `Real_Necmispor_all_runs_run56.json`
- Run 57: `Real_Necmispor_run57.json` (run 57 only; also includes our final standing). `Real_Necmispor_all_runs_run57.json` holds both runs.

What the code changes are, and from which run they take effect: `updates.md`.

## Summary of all runs

| Run | Our file | Result [REAL] | What the league did | Section |
|---|---|---|---|---|
| 56 | Initial strategy (V5, commit `b3e103c`) | 1.30 points per match | Many simple rule bots that read predictable opponents | 2, 3 |
| 57 | Initial strategy (unchanged) | 1.38, 12th | Same rules; some teams switched rules | 3.2 |
| 58 | Updated strategy (H2H_v1 or H2H_v2) | 1.58, 3rd | Top teams moved to near-Nash play | 10 |
| 59 | Updated strategy | 1.58, **1st** | Near-Nash | 10 |
| 60 | H2H_v2 | 1.33, second last | Almost all teams near-Nash, punishing our off-Nash overall habits | 11 |
| 61 (final) | `lab/versions/Final_run61.hs` = current `Strategy.hs`: balance correction, softmax 0.02, check bias −1, league predictors, Nash-support only, temperature back to 0.003 (12.6) | uploaded late in run 61 | | 11.4–11.6, 12 |

- Runs 58–60 come from `Real_Necmispor_all_runs_run58.json`, `..._run59.json` (identical, runs 56–59) and `..._run60.json` (runs 56–60). Convert with `lab/tolines.py FILE OUT RUN_ID`.
- Teams change between runs, so the latest run matters most (user, after run 60).
- The sections below were written in run order; the older ones describe the league as it was then.

> **Update, runs 58 and 59** (user, 2026-12-10): played with the updated strategy ("the candidate" below). Run 58: only Sweet_Bounza and Galatasaray finished above us. Run 59: **we finished 1st**. See section 10.
> Which file exactly (H2H_v1 or H2H_v2) is not confirmed yet; see section 10.1.

> **Both real runs, 56 and 57, were played with our initial strategy. Nothing changed between the two runs** (user, 2026-12-10).
> So we have two real samples of one strategy, and **no real data at all for any other version**.
>
> Names used below:
> - **Initial strategy**: the file that played runs 56 and 57. It was **V5**: `Strategy.hs` of commit `b3e103c` ("Fix Nash mixes, add exploit check, cleanup and new experiments", committed 2026-12-10 01:27 +0300), frozen copy `lab/versions/V5_b3e103c.hs`. Identified by the user ("the version we changed in the night around 1-2 am") and git: it is the only change to `Strategy.hs` in that window.
> - **Candidate**: the current `Strategy.hs` (= `lab/versions/H2H_v2.hs`; H2H_v1 is the same without the change 3 of `updates.md`). It was designed from the run-56 data and checked on the run-57 data, and **first played in runs 58 and 59** (section 10).

Confidence levels:
- **High**: large effect, visible in several independent ways, hard to explain by chance.
- **Medium**: clear in one method, but it depends on an assumption we could not check.
- **Low**: small effect, or only seen in our own simulations.

## 0. Three kinds of evidence. Only the first is real

| Tag | What it is | Real? |
|---|---|---|
| **[REAL]** | Counts taken straight from the league downloads: what we and the real teams chose, and what happened | **Yes. The only complete real source** |
| **[REPLAY]** | The real kicks fed back through our code, asking "what would version X have chosen here?". Scored by expected value from the payoff table against the opponent's real choice on that kick | Partly. Opponents' choices are real, but ours are hypothetical, no balls are kicked, and the opponents cannot react to the different choice |
| **[SIMULATED]** | Local leagues in `lab/` against imitations of the real teams (`lab/RealSims.hs`) | No. Opponents are our imitations, not the real teams |

- The simulations are real simulations, not made-up numbers. Every kick goes through the kit's referee (`resolveKick` in `src/Penalty/Physics.hs`, the public formulas from the assignment), with random ball scatter and random saves, in a full 20-leg round robin with growing histories.
- What is not real is the **opponents**: short rule bots fitted to how each team played against us (one set for run 56, one for run 57). They never saw the real teams' code or their matches against anyone else.
- Inside the [REAL] sections, numbers marked "expected" apply the payoff table to the real choices (for example, how often a real shot would score against the real dive on average). The choices are real; the averaging is a calculation.

**Only [REAL] numbers say what actually happened.** [REPLAY] and [SIMULATED] numbers are estimates for choosing between versions, and the next real run is the test.

---

## 1. The data [REAL]

| | Run 56 | Run 57 |
|---|---|---|
| Strategy | Initial | Initial (unchanged) |
| Teams, legs | 17, 20 | 18, 20 (EG_FC new) |
| Our matches | 320 | 340 |
| Our record | 106 W, 97 D, 117 L | 126 W, 91 D, 123 L |
| Points per match | **1.30** | **1.38** (rank 12) |
| Goals per kick: scored / conceded | 0.766 / 0.774 | 0.784 / 0.771 |
| Same, expected from the real choices | 0.771 / 0.783 | 0.787 / 0.785 |
| League top teams (from the user) | Sweet_Bounza, Canolar, Catspor, Bozova_SK, Lightning_Praise | EG_FC, Muhallebi, PanTeam, Bozova_SK, Galatasaray, Catspor |
| Worst head-to-heads | Bozova 2-7-11, Sweet 2-8-10, Galatasaray 3-5-12, Muhallebi 5-5-10 | Sweet 0-7-13, The_Finalists 3-7-10, Muhallebi 5-4-11, Catspor 6-3-11 |

- The Nash value is 0.787 goals per kick. A fixed Nash mix gets that against anyone, in both roles.
- Over both runs the initial strategy was roughly at the Nash value: a bit below it when shooting, a bit better when keeping. So it gained nothing overall from opponents' habits. The gap between 1.30 and 1.38 points is within what luck and opponents' changes can explain.

---

## 2. What went wrong with the initial strategy [REAL, both runs]

### 2.1 Our shooter was readable (confidence: high)
- **Repeats:** we repeated our previous aim zone in 35% (run 56) and 34% (run 57) of shots against the same opponent. By opponent the range was 26–61% and 14–56%. The policy is close to greedy and the forecast changes slowly.
- **Keepers matched our aim more often than chance.** Real match rate vs the rate expected if independent:

| Team | Run 56 | Run 57 |
|---|---|---|
| Sweet_Bounza | 28% vs 21% | 30% vs 19% |
| Bozova_SK | 26% vs 18% | 13% vs 11% |
| Galatasaray | 19% vs 13% | 16% vs 15% |
| Muhallebi | 19% vs 13% | 16% vs 13% |
| Catspor | (reacts to our mode) | 19% vs 14% |

- **Expected goals of our real shots against the real dives:**
  - Run 56: overall 0.771. Bozova 0.674, Sweet_Bounza 0.700, Galatasaray 0.723.
  - Run 57: overall 0.787. Sweet_Bounza 0.668, Catspor 0.737, Muhallebi 0.738, Galatasaray 0.754, EG_FC 0.764.
  - The Nash mix would have given about 0.787 against each.
- Example, run 56: Catspor's keeper dove RD in 63% of kicks against us, and we kept shooting RD 33% of the time. A CD Power shot would have scored about 0.92.

### 2.2 Our keeper stayed central against corner shooters (confidence: high)
- We chose CM in 52% (run 56) and 49% (run 57) of all kicks we faced.
- A placed low-corner shot scores **0.94** against a keeper who stays CM.
- Expected goals conceded per kick, compared with the plain Nash keeper against the same real shots (about 0.785):

| Team | Run 56 | Run 57 |
|---|---|---|
| Sweet_Bounza | 0.838 (we were CM 68%) | 0.823 (CM 59%) |
| Muhallebi | 0.846 (CM 67%) | 0.816 |
| Catspor | 0.818 | 0.825 |
| Galatasaray | 0.833 | 0.797 |
| Lightning_Praise | 0.753 | 0.837 |

---

## 3. What the other teams do [REAL]

These patterns come from their kicks against us only; the downloads have nothing else. "Hit rate" = how often the rule predicts their exact choice.

### 3.1 Run 56 top teams

| Team | Keeper | Shooter |
|---|---|---|
| **Sweet_Bounza** (1st) | Low corner on the side of our last shot, or CM if that shot was central: **88%**. Only ever uses LD, RD and CM | Low corner our keeper used least in its last 10 league dives (60%). Away from our last dive's side (65% when that dive was to a side). Mix: RD 43%, LD 31%, LU 11%, RU 9% |
| **Canolar** (2nd) | Most common zone in our last 10 league shots (51%). Repeats its own dive within a match (54%) | Repeats its own shot 30%; otherwise a spread mix |
| **Catspor** (3rd) | Most common zone of all our shots against it (63–66%) | Quiet low corner (48%). Mix: RD 31%, LD 25%, RM 11% |
| **Bozova_SK** (4th) | Copies our last shot zone: **71%** (74% even on the first kick of a match) | Close to Nash (RD 29%, CD Power 18%, LD 17%, RU 16%, LU 13%) |
| **Lightning_Praise** (5th) | Nash-like mix; no pattern found | Nash-like mix |

- Muhallebi and Galatasaray: fixed shooting mixes with almost no CD Power; CM-heavy keepers with a little copying.
- 03af, pure_luck, Banana: close to Nash in both roles. ESA, tokyo-drift: close to uniform random.

### 3.2 Run 57 top teams, and what changed

| Team | Keeper in run 57 | Shooter in run 57 | Changed since run 56? |
|---|---|---|---|
| **EG_FC** (1st, new) | Our most frequent zone against them (41%). After we shot LD most in legs 1–5, it dove LD on 52–60% of kicks in legs 6–15 | No pattern; close to Nash (RD 23%, RU 21%, LD 18%, CD Power 15%, LU 13%) | New team |
| **Muhallebi** (2nd) | CM 33%, RD 25%, LD 21%; weak "our most frequent zone" (32%) | Placed corners (LD 26%, RD 23%, LU 21%, RU 15%); quiet low corner (36%) | Little; more CD Power (11%, was 3%) |
| **PanTeam** (3rd) | **Stays CM 64%**, repeats its own dive (48%) | Close to Nash | **Yes**: keeper was "our most frequent zone" (47%) |
| **Bozova_SK** (4th) | Copies our last shot (60%), side version 61% | LD 28%, RU 18%, RD 17%; some "away from our last dive" (34%) | Copying down from 71% |
| **Galatasaray** (5th) | Side copy (42%); CM 39% | Quiet low corner (31%) | Little |
| **Catspor** (6th) | **Copies our last shot (66%)**, side version 68% | More central power (CD Power 20%, CM Power 15%); repeats own shot (26%) | **Yes**: keeper was "our most frequent zone" (63%) |
| Sweet_Bounza | Side copy **95%** | Away from our last dive (56%), quiet corner (50%); LD 51% | No |
| Canolar | Best answer to our last 40 league shots (63%), repeats own dive (57%) | Spread mix | Keeper changed |
| Diva_FC | Best answer to our last 40 league shots (48%), side copy (37%) | Quiet corner / away from our dive (~40%) | More readable |

What this tells us (confidence: medium; we only see their games against us):
- **Teams change between runs** (PanTeam, Catspor, Canolar). A fixed counter to one team's run-56 habit would have failed in run 57.
- They switch within the same small family of rules: copy our last shot, side copy, our most frequent zone, best answer to our recent mix, quiet corner.
- **Why they beat us:** these cheap rules punish predictable opponents. The initial strategy was predictable in both roles (section 2).
- **EG_FC's recipe** is safe in both roles: an unreadable, near-Nash shooter plus a keeper that punishes repetitive shooters.

---

## 4. The candidate strategy (current `Strategy.hs`), designed from run 56

**Not played in any real run yet.** Two changes from the initial strategy:
1. **Head-to-head modelling.** The opponent is modelled only from its kicks against us. Its kicks against other teams are no longer used.
   - Implemented as `headToHead`. It keeps a history entry if its `against` ID equals `opponent state`, or if its kick record appears in the pairing list (`myShots` / `oppShots`). The second test is a fallback in case the ID formats differ.
2. **New predictors (experts)**, taken from the run-56 patterns in section 3.1:
   - side copy
   - reaction tables ("what this opponent did right after we did X", by exact zone and by side)
   - full-count mode of our shots against them
   - mode of our last 10 league shots
   - long-memory frequency of their own choices
   - "away from our last dive"
   - quiet low corner

---

## 5. Evidence for the candidate [REPLAY and SIMULATED, not real results]

### 5.1 Head-to-head modelling [REPLAY] (confidence: medium-high)
- The replay tool (`lab/replay`) rebuilds the State the initial strategy would have seen before every real decision. Our own histories are exact. The opponent's league-wide histories contain only its kicks against us, because that is all the downloads have.
- Given that State, the initial strategy's own decision logic does far better than it did in reality, in both runs. V4 is shown too for comparison:

| Expected goals per kick, shooting / keeping | Run 56 | Run 57 |
|---|---|---|
| Initial strategy, real (expected) | 0.771 / 0.783 | 0.787 / 0.785 |
| Initial logic (V4) on head-to-head data | 0.832 / 0.737 | 0.834 / 0.744 |
| Initial logic (V5) on head-to-head data | 0.832 / 0.742 | 0.830 / 0.748 |

- Reading: the decision logic works on head-to-head data. What differed in the real league was the opponent's kicks against other teams, and they made the forecasts worse.
- Hiding the opponents' aims in the replay changes nothing, so that is not the cause.
- **Why not high:** we never found the exact mechanism. It could be a difference in how the server builds the histories, or opponents behaving differently against other teams. The replay also cannot reproduce the opponents' kicks against other teams, so the real State differed from the rebuilt one in ways we cannot see.

### 5.2 New predictors [REPLAY] (confidence: medium-high)
Run 56 is where the predictors came from (in-sample). Run 57 is data they were not built from (out-of-sample).

| Expected goals per kick | Fixed Nash mix | Initial logic (V5), head-to-head | **Candidate** |
|---|---|---|---|
| Run 56 shooting (in-sample) | 0.791 | 0.832 | **0.840** |
| Run 56 keeping | 0.778 | 0.742 | **0.736** |
| Run 57 shooting (out-of-sample) | 0.792 | 0.830 | **0.845** |
| Run 57 keeping | 0.779 | 0.748 | **0.736** |

- The gain from the new predictors is **larger on run 57 than on run 56** (+0.015 / −0.011 vs +0.008 / −0.006). So it is not just the in-sample fit.
- Per top team, run 57 (shooting / keeping, real expected → candidate):

| Team | Real expected | Candidate |
|---|---|---|
| EG_FC | 0.765 / 0.786 | 0.905 / 0.744 |
| Muhallebi | 0.739 / 0.816 | 0.789 / 0.779 |
| PanTeam | 0.813 / 0.777 | 0.821 / **0.807** (worse than Nash 0.786) |
| Bozova_SK | 0.770 / 0.799 | 0.920 / 0.745 |
| Galatasaray | 0.755 / 0.797 | 0.806 / 0.787 |
| Catspor | 0.737 / 0.826 | 0.898 / 0.626 |
| Sweet_Bounza | 0.669 / 0.823 | 0.945 / 0.611 |

### 5.3 Expected points [REPLAY + model] (confidence: medium for the direction, low for the size)
- Method: turn the replay scoring rates into win/draw/loss chances, assuming 5 independent kicks each side.
- Applied to the initial strategy's real choices, the model gives 1.30 (run 56) and 1.36 (run 57); the real results were 1.30 and 1.38, so it is calibrated.
- **Candidate: 1.79 (run 56) and 1.80 (run 57).**
- This is an upper bound: in the replay an opponent cannot react to the candidate's different choices.

| Opponent | Run 56: real → candidate | Run 57: model of real → candidate |
|---|---|---|
| Sweet_Bounza | 0.70 → 2.57 | 0.76 → 2.65 |
| Catspor | 1.30 → 2.17 | 0.98 → 2.44 |
| Bozova_SK | 0.65 → 2.11 | 1.22 → 2.14 |
| Canolar | 1.35 → 1.87 | 1.48 → 1.90 |
| EG_FC | – | 1.26 → 2.07 |
| Muhallebi | 1.00 → 1.58 | 1.02 → 1.39 |
| Galatasaray | 0.70 → 1.25 | 1.17 → 1.42 |
| Lightning_Praise | 1.60 → 1.24 | 1.01 → 1.35 |
| PanTeam | 1.35 → 2.18 | 1.50 → **1.40** |
| 03af | 1.25 → 1.25 | 1.57 → **1.24** |

### 5.4 Simulated leagues against imitations of the real teams [SIMULATED] (confidence: low-medium)
- `lab/RealSims.hs` has one bot per real team, built from the rules and mixes in section 3. Unlike the replay, these bots react to what we do.
- **Run-56 teams** (`--real`): 20 legs, 17 teams (one of our versions plus 16 imitations), 30 leagues per version, same seeds.

| Our version | Pts/match | GD/match | Average rank |
|---|---|---|---|
| **Candidate** | **1.737** | **+0.48** | **1.00** (1st in all 30) |
| V5 (one of the two possible initial files; uses league-wide data) | 1.658 | +0.36 | 1.30 |
| Fixed Nash mix | 1.424 | +0.08 | 5.80 |

| Imitation (run 56) | Candidate | V5 | Nash mix |
|---|---|---|---|
| sim_sweet | **2.63 / +1.70** | 1.51 / +0.18 | 1.33 / -0.02 |
| sim_catspor | **2.06 / +0.87** | 1.84 / +0.54 | 1.47 / +0.14 |
| sim_bozova | 1.86 / +0.56 | **1.96 / +0.65** | 1.42 / +0.11 |
| sim_canolar | 1.58 / +0.30 | 1.53 / +0.31 | 1.51 / +0.19 |
| sim_lightning | 1.41 / +0.05 | 1.39 / +0.01 | 1.40 / +0.02 |
| sim_muhallebi | 1.55 / +0.24 | **1.61 / +0.30** | 1.43 / +0.07 |
| sim_galatasaray | 1.49 / +0.15 | 1.42 / +0.11 | 1.41 / +0.08 |
| sim_03af | 1.35 / +0.02 | 1.38 / +0.08 | 1.23 / -0.10 |
| sim_banana | 1.38 / +0.03 | 1.41 / +0.05 | 1.47 / +0.08 |

- Reading:
  - The candidate beats V5 by about 0.08 points per match, roughly 3 standard errors. Most of the gain comes against the Sweet_Bounza and Catspor imitations.
  - **In this arena V5 does well (1.66), but the initial strategy got 1.30 and 1.38 in the real runs.** The arena builds opponents' histories correctly, so this gap supports section 5.1: something about the real league-wide histories hurt the initial strategy. The arena cannot reproduce that.
- **Run-57 teams** (default pool, `realSims57`, refitted to run 57: EG_FC added; Catspor, PanTeam, Canolar and Diva changed): 20 legs, 18 teams (one of our versions plus 17 imitations), 30 leagues per version, same seeds. The candidate was not changed for these bots: they were fitted after it was finished.

| Our version | Pts/match | GD/match | Average rank |
|---|---|---|---|
| **Candidate** | **1.792** | **+0.53** | **1.00** (1st in all 30) |
| V5 | 1.656 | +0.37 | 1.13 |
| Fixed Nash mix | 1.410 | +0.07 | 7.93 |

| Imitation (run 57) | Candidate | V5 | Nash mix |
|---|---|---|---|
| s57_egfc | **1.53 / +0.20** | 1.35 / +0.06 | 1.45 / +0.12 |
| s57_muhallebi | **1.70 / +0.38** | 1.61 / +0.23 | 1.46 / +0.11 |
| s57_panteam | 1.72 / +0.42 | 1.74 / +0.45 | 1.23 / -0.12 |
| s57_bozova | **1.79 / +0.53** | 1.68 / +0.32 | 1.39 / +0.01 |
| s57_galatasaray | **1.86 / +0.63** | 1.63 / +0.38 | 1.36 / -0.02 |
| s57_catspor | **1.93 / +0.64** | 1.66 / +0.33 | 1.52 / +0.17 |
| s57_sweet | **2.59 / +1.57** | 1.54 / +0.25 | 1.41 / +0.05 |
| s57_canolar | 1.86 / +0.58 | 1.92 / +0.64 | 1.42 / +0.09 |
| s57_finalists | **1.59 / +0.27** | 1.31 / -0.04 | 1.37 / +0.01 |
| s57_lightning | **1.43 / +0.12** | 1.33 / -0.04 | 1.33 / -0.04 |
| s57_03af | 1.38 / +0.04 | 1.43 / +0.10 | 1.33 / -0.05 |
| s57_banana | 1.36 / +0.04 | 1.37 / +0.02 | 1.30 / -0.06 |

- Reading:
  - The candidate beats V5 by about 0.14 points per match, larger than the 0.08 gap against the run-56 imitations. Again the biggest gains are against the Sweet_Bounza and Catspor imitations, plus EG_FC, Galatasaray and The_Finalists.
  - V5 does worse than the Nash mix against the EG_FC imitation (1.35 vs 1.45). The candidate does better (1.53).
  - Against the near-Nash imitations (03af, Banana) the candidate is slightly below V5, though still above Nash. This matches the weakness in section 7.
  - **These imitations flatter us against PanTeam.** Here the candidate gets 1.72, but the replay against PanTeam's real kicks gives 1.40 (section 5.3). The imitation copies PanTeam's 64% CM keeper; its real keeper must be harder to read than that simple rule.
- **Why low-medium:** the imitation bots are fitted to the same data and are simpler than the real bots, so they flatter any strategy built from that data. The PanTeam gap above is one example.

---

## 6. What does not work, or makes no difference [mostly REPLAY]

| Idea | Result | Confidence |
|---|---|---|
| Using the opponent's kicks against other teams, as the initial strategy did | It played below its own head-to-head replay in both real runs (5.1) | Medium-high |
| Hidden aims as the explanation | No: the replay with hidden aims gives the same numbers | High |
| Exploit check: bias 0 / −1 / −2, rate 8, memory 0.90 / 0.98 (both runs) | Within ±0.002 per kick of the default | Medium |
| Slower move away from Nash (Nash share halves at evidence 2 or 4, default 0.5; both runs) | **Worse**: −0.006 to −0.014 shooting, +0.005 to +0.011 keeping. Protects against Nash-like teams but loses more against readable ones | Medium-high |
| Keeper experts "best answer to our last 40 / 15 league shots" (from Canolar, PanTeam, Diva in run 57) | −0.001 shooting, no change keeping; already covered by an existing expert | Medium |
| Softmax temperature 0.01 / 0.001 (default 0.003), expert decay 0.85 / 0.95, smoothing 0.03 / 0.10 (run 56) | ±0.004 at most, within noise | Medium |
| Score-dependent tactics | Not tried: each kick is a binary outcome, so maximising goal chance per kick is already optimal | High (reasoning) |

| Only Nash-support shots and dives | Within ±0.001 per kick on both runs | Medium |
| Ramp exploitation up over the first 10 head-to-head kicks | Within ±0.001 per kick on both runs | Medium |
| Remove the "uniform" predictor | Within ±0.002 per kick on both runs, **kept** as a safety change (`updates.md` change 3) | Medium |

Run-57 follow-up [REAL / REPLAY], 2026-12-10:
- **Our real choices were almost a fixed mix in both runs**: keeper CM 52% / 49%, shooter CD Power 34% / 32%, upper corners 16% / 18%. This is the best answer to a forecast blending Nash and uniform, so in the real league V5's pattern predictors seem to have received no useful information.
- **0 errors** in the standing, so timeouts are ruled out.
- Under the replay's rebuilt State, V2 and V3 explain these real choices better than V5 does (shooting log-likelihood about −2.1 vs −2.6 per decision). Git and the user say V5 played, so this stays an open puzzle; the rebuilt State lacks the opponents' kicks against other teams.
- The candidate stays above Nash when the histories are rebuilt in other formats (`replay --quirk rev|both|match`), so a server format difference should not break it.

`Strategy.hs` now equals `lab/versions/H2H_v2.hs` (H2H_v1 minus the uniform predictor).

---

## 7. Remaining weaknesses of the candidate [REPLAY]

- **Near-Nash opponents (confidence: medium, seen in both runs).** Against near-Nash shooters (PanTeam and 03af in run 57; Lightning, 03af, Galatasaray and Banana in run 56), the candidate's keeper concedes 0.01–0.02 more per kick than the Nash mix.
  - Cause, from the per-decision dump (`replay --dump new`): in legs 1–3 it bets heavily after 5–10 head-to-head kicks (for example 89% on one zone). In the middle legs it sits at Nash. Late, noise can flip the check back into betting.
  - Every fix tried (section 6) costs more against readable teams than it saves here.
  - The run-57 simulated leagues show the same thing, only smaller: against the 03af and Banana imitations the candidate is 0.02–0.05 points per match below V5 [SIMULATED].
- **Adaptation (confidence: low, not measurable before a real run).** Teams changed between runs 56 and 57, and they may also react to the candidate's new behaviour. The candidate learns each opponent's rule during the run, which should help, but only a real run can show it.
- **First leg.** With no head-to-head history the candidate plays about like Nash in each opponent's first match, and legs 2–3 are a ramp-up. Together that is worth about 0.003 goals per kick over a run; not worth bringing league-wide data back.

---

## 8. How to reproduce

From `lab/`, with `export PATH=$HOME/.ghcup/bin:$PATH`:

```sh
python3 -I tolines.py ../Real_Necmispor_all_runs_run56.json real_run56.txt   # JSON to replay format
python3 -I tolines.py ../Real_Necmispor_run57.json real_run57.txt
./sync.sh ../Strategy.hs StrategyLab
./policy_sync.sh versions/V5_b3e103c.hs PolicyV5
./policy_sync.sh versions/V4_final.hs PolicyV4
cabal build replay arena
./replay_all.sh "nash v4 v5 new"                          # replay run 56
FILE=real_run57.txt ./replay_all.sh "nash v4 v5 new"      # replay run 57
./replay_all.sh "nash v5 new" --hide-aim                  # opponents' aims hidden
./replay --file real_run57.txt --team PanTeam --variants new --dump new   # every decision against one team
./compare.sh "new v5 nashref" "" 15 2 --legs 20 --real    # simulated league, run-56 teams
./compare.sh "new v5 nashref" "" 15 2 --legs 20           # simulated league, run-57 teams
# Runs 58 and 59 (files with several runs need the run id)
python3 -I tolines.py ../Real_Necmispor_all_runs_run59.json real_run58.txt 58
python3 -I tolines.py ../Real_Necmispor_all_runs_run59.json real_run59.txt 59
FILE=real_run58.txt TOP="Sweet_Bounza Galatasaray Catspor" ./replay_all.sh "nash v5 prev new"
FILE=real_run58.txt ./replay_all.sh "nash new b0 bm1 r8 r8b0 s30 dec90 floor2 t01 dec95"   # parameter variants (ReplayVariants.hs)
# Which version explains our real choices (log-likelihood is printed at the end of a whole-file run)
./replay --file real_run58.txt --variants "nash v2 v3 v4 v5 prev new"
./replay --file real_run57.txt --variants "nash v5 prev" --quirk rev        # other history formats: rev, both, match, oppempty (comma-separated)
./replay --file real_run57.txt --variants "nash v5 new" --marginal         # average choice mix vs our real mix (slow, ~10 min)
```

Replay variants: `nash`, `v2`–`v5` (old files via `policy_sync.sh`), `prev` (= `gen/StrategyPrev.hs`, H2H_v1), `new` (= `gen/StrategyLab.hs`, whatever `sync.sh` last copied, normally `Strategy.hs`), and parameter variants of `new`.

The replay's line format is described at the top of `lab/Replay.hs`.

---

## 9. What to check with the next data (written before run 58; see 10.6 for the current list)

1. **Which version played.** Runs 56 and 57 used the initial strategy. If the next run uses the candidate (`lab/versions/H2H_v2.hs`), compare its real result with the replay prediction (about 1.8 points per match). That is the first real test of sections 4 and 5.
2. **Whether the patterns still hold.** Recompute the hit rates in section 3, for example Sweet_Bounza side copy (88% → 95%) and Bozova copy (71% → 60%).
3. **Our repeat rate and keeper CM share.** With the candidate both should drop from about 35% and 50%.
4. **Head-to-heads against near-Nash teams** (PanTeam, 03af, Banana, Lightning_Praise), to watch the weakness in section 7.
5. **Replay the new file.** If the candidate played, the replay should reproduce its real numbers closely, because it would then be scoring the candidate's own choices.

---

## 10. Runs 58 and 59: the updated strategy in the real league

Source: `Real_Necmispor_all_runs_run58.json` and `..._run59.json`. The two files are identical and hold runs 56–59 (no standings inside). Replay format: `lab/real_run58.txt`, `lab/real_run59.txt` (`tolines.py FILE OUT RUN_ID`).

### 10.1 Results [REAL]

| | Run 56 | Run 57 | **Run 58** | **Run 59** |
|---|---|---|---|---|
| Strategy | Initial (V5) | Initial (V5) | Updated | Updated |
| League position (user) | | 12th | 3rd (behind Sweet_Bounza, Galatasaray) | **1st** |
| Record | 106-97-117 | 126-91-123 | 149-90-101 | 146-100-94 |
| Points per match | 1.30 | 1.38 | **1.58** | **1.58** |
| Goals per kick, scored / conceded | 0.766 / 0.774 | 0.784 / 0.771 | 0.796 / 0.762 | 0.825 / 0.771 |
| Same, expected from the real choices | 0.771 / 0.783 | 0.787 / 0.785 | 0.799 / 0.767 | 0.809 / 0.777 |
| Our keeper on CM | 52% | 49% | 43% | 39% |

- Confidence high that the update helped: about +0.2 points per match in both runs, and better expected values in both roles.
- Run 59 also had some luck in shooting (0.825 real vs 0.809 expected).
- **Which file played:** the user said "the strategy we decided". The replay's likelihood of our real choices is slightly higher for H2H_v1 than for H2H_v2 (shooting −1.21 vs −1.23 per decision in run 58, −1.00 vs −1.02 in run 59; keeping about 0.006 apart). Not proof; ask the user. The two files differ only in the uniform predictor.
- Worst head-to-heads: Catspor 5-3-12 and 4-6-10, Sweet_Bounza 5-5-10 (run 59), Diva_FC 7-3-10 (run 59).

### 10.2 The replay now reproduces reality [REPLAY]

The updated strategy uses only data the download holds in full, so the replay now matches what happened:

| Expected goals per kick, run 58 | Real choices | Replay of the updated strategy | Plain Nash mix |
|---|---|---|---|
| Shooting | 0.799 | 0.801 | 0.792 |
| Keeping (lower is better) | 0.767 | 0.770 | 0.778 |

- Log-likelihood of our real choices: −1.0 to −1.2 per decision with the updated strategy, against −1.9 to −3.2 for Nash.
- **The replay estimate from runs 56/57 (about 1.8 points per match) was too high**, because the opponents changed (10.3). The replay can never see that in advance.

### 10.3 The top teams changed to near-Nash play [REAL] (confidence: high)

| | Run 57 | Run 58 | Run 59 |
|---|---|---|---|
| Sweet_Bounza keeper, side copy of our last shot | 95% | 24% | 20% |
| Catspor keeper, copies our last shot | 66% | 13% | 5% |
| Sweet_Bounza / Catspor / Galatasaray keeper on CM | 24% / 30% / 39% | 40% / 36% / 48% | 41% / 36% / 47% |

- Their shooters now use close to the Nash shot mix too.
- Against near-Nash play nobody can gain much. Our edge over a plain Nash mix fell to about 0.01 goals per kick in each role (it was 0.05 in the runs 56/57 replay).
- Against the top teams (Sweet_Bounza, Galatasaray, Catspor) the updated strategy is **slightly worse than Nash** in both roles (run 58: 0.779 / 0.791 vs Nash 0.787 / 0.783; run 59: 0.774 / 0.792). That is the known near-Nash weakness (section 7).

### 10.4 Is there room to improve? [REPLAY] (confidence: medium)

Tested on all four runs; every change within ±0.002 goals per kick of the current file, none better on all runs:
- check bias 0 or −1, rate 8, rate 8 with bias 0, 30 steps, decay 0.90
- a fixed 20% Nash share
- softmax temperature 0.01 (better keeping on all four runs by 0.001–0.002, worse shooting on three)
- expert decay 0.95

Upper bound for the near-Nash weakness: playing pure Nash against exactly the three top teams would add only about 0.02 points per match overall. **Conclusion: little room left in the replay. Keep the strategy as is.** The real risk is teams changing again, which only the next real runs can show.

Scripts for 10.1 and 10.3: `lab/analysis/runstats.py` and `lab/analysis/rules.py` (run from `lab/`).

### 10.5 Our points per leg [REAL]

Points per match in each leg (16–17 matches per leg, so about ±0.3 by chance):

| Leg | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | Run |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Run 56 | 1.50 | 1.44 | 1.94 | 1.06 | 1.50 | 1.00 | 1.25 | 1.19 | 1.25 | 1.31 | 1.69 | 1.25 | 1.00 | 1.56 | 1.25 | 0.62 | 1.12 | 1.56 | 1.44 | 1.00 | 1.30 |
| Run 57 | 1.00 | 1.82 | 1.65 | 1.88 | 1.35 | 1.53 | 1.24 | 1.12 | 1.47 | 1.53 | 1.41 | 1.18 | 0.94 | 1.41 | 2.00 | 1.12 | 1.41 | 1.18 | 1.35 | 1.00 | 1.38 |
| Run 58 | 1.41 | 1.65 | 2.35 | 1.35 | 1.82 | 1.24 | 1.29 | 1.88 | 1.88 | 1.53 | 1.47 | 1.24 | 1.94 | 1.47 | 1.65 | 1.71 | 1.24 | 1.76 | 1.24 | 1.47 | 1.58 |
| Run 59 | 1.06 | 1.29 | 1.71 | 1.94 | 1.71 | 2.18 | 2.06 | 1.00 | 1.24 | 1.24 | 1.71 | 1.41 | 1.82 | 1.53 | 1.41 | 1.94 | 1.18 | 1.94 | 1.82 | 1.47 | 1.58 |

- No clear trend within runs 58 and 59: no early or late weakness.
- **Our league position after each leg cannot be computed:** the downloads hold only our own matches, with no other team's results and no standings (the run-57 file gives only our final rank, 12th). It would need the league table per leg, or other teams' downloads.

### 10.6 What to check with the next data

1. **Which file was uploaded for runs 58 and 59: H2H_v1 or H2H_v2?** Ask the user. The likelihood points slightly to H2H_v1 (10.1).
2. **Whether the top teams stay near-Nash** (rerun `rules.py`-style hit rates as in 10.3). If one goes back to a readable rule, the strategy should pick it up by itself.
3. **Catspor** has been our worst head-to-head in runs 58 and 59 (0.90 points per match in both). Partly luck: real goals 0.73 vs 0.764 expected in run 58.
4. **Compare the replay of each new run with its real numbers**; they should agree within about 0.003 per kick (10.2). A larger gap would mean the server's State differs from what the replay rebuilds.

---

## 11. Run 60: we fell to second last (only Bozova_SK below us)

Source: `Real_Necmispor_all_runs_run60.json` (holds runs 56–60, no standings). Played with H2H_v2 (best likelihood match). Replay file `lab/real_run60.txt`. Per the user, older runs matter little now: the other teams changed. Everything here is from run 60 only.

### 11.1 Results [REAL]
- **360 matches, 125-105-130, 1.33 points per match** (run 59: 1.58); goals per kick 0.782 / 0.759. The match against The_Finalists in leg 20 round 4 (all our answers invalid) counts as a 0-1 loss; without it: 359 matches, 125-105-129, 1.34. Expected from our real choices: 1.41 (binomial model), so luck cost about 0.07.
- (Corrected 2026-12-10: an earlier version of this section said 121-100-121 / 1.35, computed from a partly converted file.)
- Bozova_SK is broken (keeper always CU, shooter always CM placed): everyone beats it, we went 19-0.
- **11 invalid kicks**: all 10 kicks of leg 20 round 4 against The_Finalists (both teams failed there, so most likely a server problem), plus one of our shots in leg 19 round 19 against EG_FC. `tolines.py` now skips invalid kicks.
- Worst: 03af 5-4-11, Catspor 4-7-9, Sweet_Bounza 5-4-11 (0.95 points per match each), Lightning_Praise 4-8-8, Banana 5-6-9.

### 11.2 What the other teams do [REAL] (confidence: high)
- **Almost every team now plays close to the Nash mixes**: keeper CM 30–37%, LM/RM 16–32%; shots spread over CD Power and the four corners at ~15–25% each (`analysis/rules.py`). The old readable rules (side copy, copy last shot, our most common zone) are gone (hit rates at chance).
- Several teams lean a little towards **best-answering our last 40 league choices** (`analysis/leaguereply.py`): keepers Equilibrium, Canolar, Galatasaray, ESA, PanTeam; shooters Equilibrium, Diva_FC, Banana, EG_FC, The_Finalists (hit rate 5–9 points above chance).
- **They gain from pairing their choices with ours** (`analysis/readus.py`): on average about −0.01 goals per kick for us compared with independent play; Canolar −0.09, 03af −0.05, Banana −0.04.

### 11.3 Why we lost ground [REAL + REPLAY] (confidence: medium-high)
- **Our league-wide mix was off-Nash** (`analysis/ourmix.py`): shots CD Power 28% (Nash 23%), upper corners 23% (Nash 38%); dives CM 41%, LM/RM 35%. Every team sees all our kicks, so a near-Nash team that leans towards our overall habits gains.
- The cause is the near-greedy best reply: some options (upper corners) are rarely the single best answer, so we underuse them across the league.
- Against near-Nash opponents our exploitation gains nothing: replay of run 60 gives the current file 1.399 expected points per match, the plain Nash mix 1.411 (`analysis/exppoints.py`).

### 11.4 The fix: balance correction [REPLAY] (confidence: medium)
- New in `Strategy.hs`: `balance`. After the usual decision, each option is weighted by `((nash + 0.02) / (recent + 0.02)) ^ pBalance`, where `recent` is our own mix over our last `pBalanceSize` league choices. Options we overused lose weight, underused ones gain, so our league-wide mix stays near Nash.
- Run-60 replay, expected points per match (all teams / without Bozova): current 1.399 / 1.305, Nash 1.411 / 1.354, balance 1: 1.417 / 1.324, 2: 1.438 / 1.346, **3: 1.458 / 1.369 (chosen)**, 4: 1.471 / 1.387, 4 over 20 choices: 1.464 / 1.406.
- The replay cannot show the main benefit (opponents who read our overall mix finding less), so the real gain may be larger. It also cannot show the risk: a very strong correction could itself become a pattern. Strength 3 was chosen a step below the best replay value for that reason.
- Simulated leagues against run-60 imitations (`realSims60`, `realSims60x3` in `lab/RealSims.hs`, arena default and `--real60x3`) were set up but **not run** (about 30 minutes; skipped for time).
- `Strategy.hs` = `lab/versions/H2H_v3_balance.hs`. 30,989 bytes, Safe Haskell without warnings, about 25 ms per decision.

### 11.5 Final settings for run 61 [REPLAY + SIMULATED]
Run-60 replay, expected points per match (all teams / without Bozova), each on top of balance 3:
- check bias −1: 1.471 / 1.383; −2: 1.475 / 1.388
- softmax temperature 0.01: 1.479 / 1.392; 0.02: 1.488 / 1.401; 0.03: 1.488 / 1.402
- **temperature 0.02 + check bias −1: 1.495 / 1.409 (chosen)**; 0.01 + bias −2: 1.491 / 1.405
- Reading: in a near-Nash league that reads us, spreading choices more (warmer softmax) and leaning towards Nash unless exploiting is proven both help.

Simulated league against `realSims60x3` (run-60 imitations, best-answer rates ×3), 15 leagues, 20 legs [SIMULATED]:

| Version | Points per match | Average rank (of 19) |
|---|---|---|
| Run-60 file (no balance) | 1.490 | 5.3 |
| Balance 3 | 1.515 | 2.9 |
| Final (balance 3, temperature 0.02, bias −1) | 1.500 | 3.5 |
| Best imitation (Equilibrium) | 1.456 | 6.3 |

The difference between balance 3 and the final version is within the simulation's noise (about ±0.025); the replay on real kicks favours the final version, so it was kept. `Strategy.hs` = `lab/versions/Final_run61.hs`.

### 11.6 What to check in run 61
1. Our league-wide mix (`analysis/ourmix.py`): the best fixed answer against us should be close to 0.787 in both roles.
2. `analysis/readus.py`: the average pairing loss should move from −0.01 towards 0.
3. Points against the near-Nash teams, and whether any team switches back to a readable rule.

---

## 12. Preparing for run 61: other teams optimise against run 60

The user's framing (2026-12-10): run 60 is the only real truth, and every team will optimise its code against run 60. Older runs and our own simulations are not reliable. The question is therefore what holds up when teams push harder on what paid off for them in run 60.

### 12.1 What teams can and cannot do [reasoning]
- Opponent IDs are anonymous and change every run, so no team can target us by name. They can only run generic rules on our history (league-wide and head-to-head).
- Run 60 shows which generic rules they used against us (`analysis/rules60.py`, `analysis/leaguereply.py`; percentage points above chance):
  - **Best answer to our league-wide mix**: Canolar, Equilibrium, Galatasaray, ESA, PanTeam keepers; Equilibrium, Diva_FC, Banana, EG_FC, The_Finalists shooters (+5 to +9).
  - **Copy, or dive to the side of, our last shot** (league-wide or head-to-head): The_Finalists (+15 / +19), Catspor (+13), 03af (+12), Equilibrium, Galatasaray.
  - **Best answer to our head-to-head history**: EG_FC (+14), pure_luck (+14), Panenka (+12 to +16).
  - Banana, Lightning_Praise: nothing above chance (plain near-Nash).
- If these teams optimise, the obvious move is to lean harder on these rules. Every one of them is predictable to us, because they only use our own history, which we know exactly.

### 12.2 Test: run 60 with the opponents pushing harder [REPLAY on modified real data]
- `analysis/counterfactual.py`: in a share of the kicks, each opponent's real run-60 choice is replaced by the best answer to our last 40 league choices; everything else stays real.
- Expected points per match (binomial model):

| Version | Run 60 as played | Teams answer our mix in 15% | in 30% |
|---|---|---|---|
| Plain Nash mix | 1.411 | 1.406 | 1.398 |
| Final file before this step | 1.495 | 1.677 | 1.832 |
| **+ league predictors + Nash-support only (new final)** | **1.499** | **1.686** | **1.856** |

- Reading: teams that lean harder on answering our league mix become exploitable, and both versions exploit them; the new one slightly more. Caveat: the modified data uses exactly the rule the new predictors look for, so the 15%/30% columns flatter them. The honest claim is "costs nothing on real run 60, helps if teams move that way".

### 12.3 Changes kept
1. **League predictors**: "the opponent best-answers our last 40 / last 20 league choices", in both roles (the old ones used 60 kicks with smoothing). Run 60 as played: 1.494 vs 1.495 alone, neutral.
2. **Nash-support only**: the best reply to the forecast uses only options the Nash mix uses. Against near-Nash opponents any other option loses value. Run 60: 1.500 vs 1.495, better in both roles.
- Together: 1.499 on run 60 as played.

### 12.4 Tried and dropped
- "Side of our last league shot" keeper predictor: no change (1.499); already covered by the head-to-head side-echo predictor.
- Settings around the new final (run 60 / teams answer our mix in 30%): balance 2: 1.487 / 1.803; balance 4: 1.502 / 1.884 (marginally better, but at that strength our next choice becomes predictable, so 3 stays); softmax 0.01: 1.490 / 1.850; 0.03: 1.501 / 1.854; check bias 0: 1.499 / 1.858; −2: 1.499 / 1.853. The chosen settings are at or near the top.
- Reverting the softmax temperature to the old 0.003 on the final file (run 60 / teams answer our mix in 30%): both roles 1.470 / 1.828, shooting only 1.478 / 1.858, keeping only 1.491 / 1.826, against 1.499 / 1.856 for 0.02. Kept at 0.02.
- Is the warm softmax redundant with the balance step? No: on run 60 as played the two gains add up. Balance 3 + 0.02: 1.499; balance 3 + 0.003: 1.470; no balance + 0.02: 1.445; no balance + 0.003: 1.411. A stronger balance with the old temperature does not replace it (balance 4: 1.479, balance 5: 1.482), although it scores higher with teams answering our mix in 30% (1.861, 1.883 vs 1.856), because those modified opponents do not read the balance step itself. Balance fixes our overall mix over 40 league kicks; the temperature stops each single decision from betting on forecast differences that are only noise.
- Does the warm softmax cost anything in leagues where the cold bot did well? Final file on runs 58 / 59 / 60: temperature 0.02: 1.503 / 1.496 / 1.499; 0.01: 1.504 / 1.501 / 1.490; 0.003: 1.490 / 1.499 / 1.470. 0.01 and 0.02 are tied over the three runs, 0.003 is the worst. Note: the bot that played run 60 had 0.003, so 0.02 has not played yet.

### 12.5 The final file
- `Strategy.hs` = `lab/versions/Final_run61.hs` (updated); the version before this step is `lab/versions/Final_run61_before_lbr.hs`.
- 31.6 KB, Safe Haskell without warnings, about 20 ms per decision.
- **Upload timeline (2026-12-10, local time):** run-60 results downloaded 21:21 (run 60 was over and was played with H2H_v2, temperature 0.003); balance step added 21:38; temperature 0.02 and check bias −1 at 21:45; **user uploaded the bot at 21:53**, so the uploaded bot has balance + 0.02 + bias −1 (same behaviour as `Final_run61_before_lbr.hs`, which differs only in comments) and has not played a run yet. The league predictors and Nash-support-only step (23:24) are not in that upload; they need a new upload of `Strategy.hs`.

### 12.6 Run 61 in progress, and the temperature revert (2026-12-10)
- [REAL, partial] Live table after about 250 matches (bot uploaded at 21:53: balance 3, temperature 0.02, bias −1, without the 23:24 changes): Real_Necmispor **19th of 21**, 85-71-95, 326 points (1.30 per match), goals 961 for / 980 against. Scored 76.6% (most teams 78–80%), saved 17.6% (mid-table). Leaders: Banana 367, Equilibrium 365, Yuzuk_Kardesligi / Sweet_Bounza / Panenka 362. New team Canakkale_SK is very weak (202 points).
- Reading: shooting is the weak role, 961 goals in about 1,255 kicks against about 988 for the Nash value 0.787 (about −1.8 standard errors). Goal difference −19 is within about one standard deviation of luck for two Nash players. The cold bot was also near the bottom in run 60, so the table does not single out the temperature.
- [REPLAY] On run 60 the uploaded bot shoots 0.801 per kick, its 0.003 version 0.797; expected points 1.495 vs 1.471. No sign of a leak to shots outside the Nash mix (Nash-support-only adds only +0.001 in shooting).
- **Decision (user, deadline before run-61 data):** temperature back to 0.003 in both roles. Everything else stays: balance 3, check bias −1, league predictors, Nash-support only. Replay cost about −0.03 points per match on run 60, small next to the luck in one run.
- Files: `Strategy.hs` = `lab/versions/Final_run61.hs` (0.003); the warm version is `lab/versions/Final_run61_t0.02.hs`; a 0.01 version is `lab/versions/Final_run61_t0.01.hs`.
