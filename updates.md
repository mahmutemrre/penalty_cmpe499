# Strategy updates after runs 56 to 60

Last updated: 2026-12-10. The evidence behind each change is in `findings.md`.

> **Current status (2026-12-10): the final file for run 61 (the last run) is the current `Strategy.hs` = `lab/versions/Final_run61.hs`.** It has changes 1–6 below. Change 4 (with temperature 0.02) played part of run 61; change 6 sets the temperature back to 0.003.
>
> | Run | File | Changes in it | Result |
> |---|---|---|---|
> | 56, 57 | Initial strategy (V5) | none | 1.30, 1.38 points per match |
> | 58, 59 | Updated strategy (H2H_v1 or H2H_v2) | 1, 2 (and 3 if H2H_v2) | 1.58 and 1.58; 3rd and **1st** |
> | 60 | H2H_v2 | 1, 2, 3 | 1.33, second last (league became near-Nash) |
> | 61 | Final_run61 | 1–5 | not played yet |
>
> Earlier status: **changes 1–3 played in runs 58 and 59** (user). Run 58: 3rd; run 59: **1st**; 1.58 points per match in both, up from 1.30 and 1.38. Details: `findings.md` section 10.
>
> Original note: **These changes take effect from run 58 at the earliest.**
>
> - Runs 56 and 57 were both played with our **initial strategy**, unchanged between the two runs.
> - **None of the changes below played in run 56 or run 57, and none has played in any real run yet.**
> - They reach the league only when the current `Strategy.hs` is uploaded. If it is uploaded before run 58, run 58 is the first real test.
> - Until then, every number below for the updated strategy is an estimate, not a result.

## Versions

| | File | Played in |
|---|---|---|
| **Initial strategy** | V5: `Strategy.hs` of commit `b3e103c` (2026-12-10 01:27), copy in `lab/versions/V5_b3e103c.hs` | Runs 56 and 57 |
| **Updated strategy** (called "the candidate" in `findings.md`) | Current `Strategy.hs`; frozen copy in `lab/versions/H2H_v2.hs` (`H2H_v1.hs` = the same without change 3) | **Not yet. Run 58 at the earliest** |

- The updated strategy is V5 plus the three changes below.

## Where the changes came from

- **Designed from run-56 data.**
- **Checked on run-57 data**, which was not used to design them. They gained more on run 57 than on run 56, so they are not just fitted to one run.
- **The run-57 analysis added no further code changes:**
  - The new ideas tried on it did not help (last section).
  - The run-57 patterns, such as EG_FC's keeper and Catspor's switch to copying our last shot, are already covered by the predictors below.

---

## Change 1: judge each opponent only by its kicks against us

| | Initial strategy | Updated strategy |
|---|---|---|
| What the opponent model learns from | All of the opponent's kicks in the run, against every team | Only the kicks between that opponent and us (`headToHead` in `Strategy.hs`) |

- Our own league-wide history is still used, for example by the "quiet corner" and "last 10 league shots" predictors below.
- Why [REAL]: in both runs the initial strategy scored at about the Nash value, although most opponents are simple, readable rule bots. It gained nothing from their habits, and several of them read us (`findings.md` section 2).
- Why [REPLAY]: given only head-to-head data, the initial strategy's own decision logic would have done far better than it really did:

| Expected goals per kick, shooting / keeping | Run 56 | Run 57 |
|---|---|---|
| Initial strategy, real | 0.771 / 0.783 | 0.787 / 0.785 |
| Same logic, head-to-head data only | 0.832 / 0.742 | 0.830 / 0.748 |

## Change 2: new predictors for the rules real teams use

The strategy forecasts each opponent with a weighted mix of simple predictors. A predictor that guesses an opponent badly loses weight and stops mattering against that opponent, so adding one costs little. New ones:

**Predicting the opponent's keeper (used when we shoot)**

| Predictor | It guesses the keeper will... | Seen in the real data |
|---|---|---|
| Side copy | Dive low to the side of our last shot, or CM if it was central | Sweet_Bounza 88% (run 56), 95% (run 57); Catspor 68%, Bozova 61%, Galatasaray 42% (run 57) |
| Reaction table, by zone and by side | Do what it did after our earlier shots to the same zone or side | General version of the copy rules |
| Our most common zone against them | Dive to the zone we shot most in all our kicks against it | Catspor 63–66% (run 56), EG_FC 41% (run 57) |
| Our most common recent zone | Dive to the zone we shot most in our last 10 league kicks | Canolar 51% (run 56) |

**Predicting the opponent's shooter (used when we keep)**

| Predictor | It guesses the shooter will... | Seen in the real data |
|---|---|---|
| Reaction table, by zone and by side | Do what it did after our earlier dives to the same zone or side | General version of the rules below |
| Away from our last dive | Shoot placed into the low corner on the other side from our last dive | Sweet_Bounza 65% (run 56), 56% (run 57) |
| Quiet corner | Shoot placed into the low corner our keeper used least in its last 10 league dives | Sweet_Bounza 60%, Catspor 48% (run 56); Muhallebi 36%, Galatasaray 31% (run 57) |

**Both roles**

| Predictor | It guesses the opponent will... | Seen in the real data |
|---|---|---|
| Long-memory frequency | Keep its overall mix from the whole run | Fixed mixes, e.g. PanTeam's keeper on CM 64% (run 57) |

## Change 3: no "uniform" predictor (2026-12-10, after the run-57 analysis)

- Removed the predictor that guesses "the opponent picks every option equally often", in both roles (two lines in `Strategy.hs`).
- Why [REAL]: in both runs our real choices were almost a fixed mix, keeper on CM about 50% and shooter CD Power about 33%. That is exactly the best answer to a forecast that blends "Nash" and "uniform". When the data says little, the uniform predictor pulls our keeper towards CM, which corner shooters punish (0.94 per kick).
- Without it, uninformative data leaves the forecast at Nash, so the fallback is the safe Nash mix.
- [REPLAY]: no measurable effect (run 56: −0.002 shooting, +0.001 conceded; run 57: +0.001, −0.002). It is a safety change, not a gain in the replay.

## Change 4: balance correction and final settings (2026-12-10, after run 60) — takes effect from run 61 at the earliest (the final run)

- In run 60 almost every team played close to Nash and leaned towards punishing our overall habits; our league-wide mix was off-Nash (too much CD Power, too few upper-corner shots), and we fell to second last.
- New function `balance` in `Strategy.hs` (parameters `pBalance = 3`, `pBalanceSize = 40`): after each decision, options we used more than the Nash mix over our last 40 league choices get less weight, and underused ones more.
- [REPLAY, run 60]: 1.399 → 1.458 expected points per match. Not simulated, not played yet. Details: `findings.md` section 11.
- Same date, final settings for run 61: softmax temperature 0.003 → 0.02 and check bias 1.5 → −1 (spread choices more, lean towards Nash unless exploiting is proven). Run-60 replay: 1.458 → 1.495 expected points per match. `findings.md` 11.5.
- Frozen copies: `lab/versions/H2H_v3_balance.hs` (balance only), `lab/versions/Final_run61.hs` (final, = `Strategy.hs`).

## Change 5: ready for teams that optimise against run 60 (2026-12-10) — takes effect from run 61

- Teams cannot target us by name; they can only lean harder on generic rules that read our history. Run 60 shows which ones they used (`findings.md` 12.1). All of them are predictable to us.
- New predictors: "the opponent best-answers our last 40 / last 20 league choices", in both roles.
- The best reply now uses only options the Nash mix uses; the others lose against near-Nash play.
- [REPLAY]: run 60 as played 1.495 → 1.499 expected points per match; with the opponents answering our league mix in 30% of kicks, 1.832 → 1.856. Details: `findings.md` section 12.
- Frozen copy: `lab/versions/Final_run61.hs` (updated); the previous final is `lab/versions/Final_run61_before_lbr.hs`.

## Change 6: softmax temperature back to 0.003 (2026-12-10, during run 61)

- The bot uploaded at 21:53 (with temperature 0.02) was 19th of 21 in the live run-61 table, with weak shooting (76.6% scored).
- The user decided to go back to 0.003 before the deadline, without run-61 data. The replay on run 60 still prefers 0.02 slightly (1.499 vs 1.470), so this is a judgement call on the live table, not a replay result.
- Kept from changes 4 and 5: balance 3, check bias −1, league predictors, Nash-support only.
- Warm version saved as `lab/versions/Final_run61_t0.02.hs`. Details: `findings.md` 12.6.

## What did not change

- **All parameters:** smoothing 0.06, decay 0.90, window 120, softmax temperatures 0.003, Nash share 0.5, and the check settings (60 steps, decay 0.95, our kicks weighted 3x, rate 4, bias 1.5).
- **The Nash mixes**, the payoff table and the exploit-vs-Nash check.
- **Server limits are still met:**
  - 30 KB (limit 64 KB).
  - Compiles under Safe Haskell with no warnings.
  - About 20–30 ms and 28 MiB per decision even with very long histories (limits 1 s and 512 MB).

---

## Expected effect: estimates only, until run 58

| Points per match | Run 56 | Run 57 |
|---|---|---|
| Initial strategy, **real** | 1.30 | 1.38 (rank 12) |
| Updated strategy, replay of the real kicks [REPLAY] | 1.79 | 1.80 |
| Updated strategy, simulated league vs imitations of the real teams [SIMULATED] | 1.74, 1st in 30 of 30 | 1.79, 1st in 30 of 30 |

- The replay is an **upper bound**: there, opponents cannot react to our different choices.
- The imitation bots are simpler than the real teams.
- **The real effect will be smaller** than these numbers. How much smaller only run 58 can show.

## Ideas tried after run 57 and dropped

| Idea | Result in the replay of both runs |
|---|---|
| Predict the keeper as a best answer to our last 40 or 15 league shots (as Canolar, Diva and EG_FC seemed to do in run 57) | No gain; already covered by an existing predictor |
| Move away from Nash more slowly at the start | Worse: loses more against readable teams than it saves against near-Nash ones |
| Other check settings, softmax temperatures, decay, smoothing | Changes within noise |

## What to look at in run 58

1. **Confirm which file played in run 58.** Only if it was the updated `Strategy.hs` does run 58 test these changes.
2. **Points per match against the estimates above.** The initial strategy got 1.30 and 1.38.
3. **Whether we got harder to read.**
   - Our shooter repeating its last aim against the same opponent: was about 35%.
   - Our keeper choosing CM: was about 50%.
   - Both should drop.
4. **Near-Nash teams** (PanTeam, 03af, Banana, Lightning_Praise). The updated keeper is expected to concede slightly more than a plain Nash mix against them (0.01–0.02 goals per kick). This is the known weak spot.
5. **Teams changing their rules.** PanTeam, Catspor and Canolar already did between runs 56 and 57. The updated strategy learns each opponent during the run, but only real data can show how fast.
