# CMPE499 Functional Programming — 2026–2027 Fall — Penalty Shootout League starter kit

The only file you edit and upload is **`Strategy.hs`**. The remaining files provide
pure data types, a reproducible local match referee, and three intentionally
simple practice opponents. Read the course assignment before coding.

## Development environment and Ubuntu setup

Develop and test on **Ubuntu 22.04 or 24.04 LTS**. You need **GHC 9.4 or newer**, **Cabal**, a terminal and an Internet connection for initial installation. A text editor is enough for `Strategy.hs`; Docker and a server are **not** required for local development. Allow several gigabytes of free disk space for build tools.

Install system dependencies in the **Ubuntu terminal**:

```bash
sudo apt update
sudo apt install -y build-essential curl libffi-dev libgmp-dev libncurses-dev unzip
```

Install the Haskell toolchain with [GHCup](https://www.haskell.org/ghcup/):

```bash
curl --proto '=https' --tlsv1.2 -sSf https://get-ghcup.haskell.org | sh
```

Follow the prompts to install GHC and Cabal. Reopen the terminal and confirm:

```bash
ghc --version
cabal --version
```

GHC should be at least version 9.4 (the server uses GHC 9.4.7). Extract the student ZIP, then enter the directory containing `penalty-kit.cabal`:

```bash
unzip CMPE499_Student_Kit.zip
cd penalty-kit
cabal update
cabal build
cabal run play -- house_random
```

If you already extracted the ZIP, begin at `cd penalty-kit`. If your ZIP has a different name, substitute it in the first command. Edit only `Strategy.hs`, then rebuild and retest. If `cabal update` reports `No remote repositories configured`, check that your Cabal user configuration includes the Hackage repository at https://hackage.haskell.org/.

## Test your strategy

```bash
cabal run play -- house_random               # 2 matches, kick-by-kick trace
cabal run play -- house_corners --legs 20 --quiet
cabal run play -- house_echo --legs 20 --quiet
cabal run play -- self --seed 7
cabal run league -- --legs 40                 # your strategy + the three house bots
cabal repl                                    # experiment with pure Haskell code
```

| File | Purpose |
| --- | --- |
| `Strategy.hs` | Your submission: implement `shoot` and `keep` |
| `src/Penalty/Types.hs` | Data types, available zones, match state and history |
| `src/Penalty/Random.hs` | Functional pseudo-random generation |
| `src/Penalty/Physics.hs` | Exact local match physics (standing-centre ellipse, smooth height effect) |
| `src/Penalty/Match.hs` | Local match referee |
| `src/Penalty/Bots.hs` | Three simple public benchmark bots |
| `app/Play.hs`, `app/League.hs` | Local practice commands |
| `app/BotMain.hs` | Bot protocol runner |

## Public house bots

- `house_random`: picks every shooting zone and type uniformly at random; keeper also chooses randomly.
- `house_corners`: takes placed shots into randomly selected corners; keeper guesses a low corner.
- `house_echo`: repeats the opponent's most recent recorded shot zone and shot type; its keeper dives to the last observed opponent shot zone; defaults to centre without history.

## History ordering

All six histories in `State` are **newest first**, and include only completed kicks.
The original `myShots` and `oppShots` fields still contain only the current
pairing. Four additional fields cover **every opponent previously faced during
the current league run**, not just this pairing:

| Field | Contents (all completed matches in this run) |
| --- | --- |
| `myAllShots` | My shots against every opponent |
| `myAllFaced` | Shots I defended against every opponent |
| `oppAllShots` | All shots taken by the current opponent |
| `oppAllFaced` | All shots the current opponent defended |

These lists contain `HistoryEntry` values: `observed entry` is a `KickRecord`,
`against entry` is the anonymous ID of the other team in that kick, and
`fixtureRound entry` is the fixture round. IDs are stable only within one run.
No future matches, previous league runs, or simultaneously chosen actions
are included. The offline `play` command has only two bots, while the offline
`league` command also provides earlier completed series against other bots.

```haskell
case oppShots st of
  latest : _ -> aimed latest  -- Maybe Zone (can be Nothing)
  []         -> Nothing
```

`take 5 (oppAllShots st)` gives the five most recent opponent shots across
all opposing teams. Pattern match on entries before calling `observed`.
Stored match results and printed local kick logs remain chronological.

These bots are deliberately basic and fully visible. Develop and evaluate your own strategy
rather than relying on their strength. No computed shot-against-dive probability table is provided.
You know the physical model and can design your own experiments.

## Submission contract

```haskell
module Strategy (shoot, keep) where
import Penalty.Types
import Penalty.Random

shoot :: State -> Gen -> Shot
keep  :: State -> Gen -> Zone
```

Your functions must be pure and compile with Safe Haskell. Uploaded code is restricted
to 64 KB; each function invocation must finish within one second and 512 MB of Haskell heap.
See the assignment for supported imports, allowed language features, history fields and grading.

## Course assessment and academic integrity

Work in teams of exactly two. Read the CMPE499 student assignment for the 70-point code/report and 30-point official league grading system, the three-page original report and the permitted use of AI for background research and calculations only. Do not use AI to write submitted strategy code or the report. Keep your team access token private.
