# Findings from real league data: runs 56 and 57

Last updated: 2026-12-10. Sources: the "My data" downloads, covering every kick we took or faced.
- Run 56: `Real_Necmispor_all_runs_run56.json`
- Run 57: `Real_Necmispor_run57.json` (run 57 only; also includes our final standing). `Real_Necmispor_all_runs_run57.json` holds both runs.

What the code changes are, and from which run they take effect: `updates.md`.

> **Both real runs, 56 and 57, were played with our initial strategy. Nothing changed between the two runs** (user, 2026-12-10).
> So we have two real samples of one strategy, and **no real data at all for any other version**.
>
> Names used below:
> - **Initial strategy**: the file that played runs 56 and 57. It was **V5**: `Strategy.hs` of commit `b3e103c` ("Fix Nash mixes, add exploit check, cleanup and new experiments", committed 2026-12-10 01:27 +0300), frozen copy `lab/versions/V5_b3e103c.hs`. Identified by the user ("the version we changed in the night around 1-2 am") and git: it is the only change to `Strategy.hs` in that window.
> - **Candidate**: the current `Strategy.hs` (= `lab/versions/H2H_v2.hs`; H2H_v1 is the same without the change 3 of `updates.md`). It was designed from the run-56 data and checked on the run-57 data, but **has never played in a real run**.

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
```

The replay's line format is described at the top of `lab/Replay.hs`.

---

## 9. What to check with the next data

1. **Which version played.** Runs 56 and 57 used the initial strategy. If the next run uses the candidate (`lab/versions/H2H_v2.hs`), compare its real result with the replay prediction (about 1.8 points per match). That is the first real test of sections 4 and 5.
2. **Whether the patterns still hold.** Recompute the hit rates in section 3, for example Sweet_Bounza side copy (88% → 95%) and Bozova copy (71% → 60%).
3. **Our repeat rate and keeper CM share.** With the candidate both should drop from about 35% and 50%.
4. **Head-to-heads against near-Nash teams** (PanTeam, 03af, Banana, Lightning_Praise), to watch the weakness in section 7.
5. **Replay the new file.** If the candidate played, the replay should reproduce its real numbers closely, because it would then be scoring the candidate's own choices.
