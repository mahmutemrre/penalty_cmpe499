-- Local league, closer to the real one than the kit's league command:
-- each pair plays one match per leg and all six histories grow kick by kick
-- Opponents are the imitations of the real teams in RealSims.hs: run 57 by default, run 56 with --real
-- Usage: arena [--legs L] [--seeds N] [--hide-aim] [--focus NAME] [--variants "a b"] [--pool "x y"] [--no-pool] [--real]
module Main (main) where

import Data.List (foldl', sortOn)
import qualified Data.Map.Strict as Map
import Penalty.Match (Bot (..))
import Penalty.Physics (Outcome (..), resolveKick)
import Penalty.Random
import Penalty.Types hiding (Row)
import System.Environment (getArgs)
import Text.Printf (printf)
import RealSims (realSims, realSims57, realSims60, realSims60x3)
import Variants (variants)

data K = K
  { kShooterN :: String
  , kKeeperN  :: String
  , kLegN     :: Int
  , kRoundN   :: Int
  , kNum      :: Int
  , kShotV    :: Shot
  , kDiveV    :: Zone
  , kOut      :: Outcome
  }

data World = World
  { shotsOf :: Map.Map String [K]              -- Newest first
  , facedOf :: Map.Map String [K]
  , pairOf  :: Map.Map (String, String) [K]    -- Key sorted
  }

emptyWorld :: World
emptyWorld = World Map.empty Map.empty Map.empty

pairKey :: String -> String -> (String, String)
pairKey a b = if a <= b then (a, b) else (b, a)

record :: Bool -> String -> K -> KickRecord
record reveal viewer k =
  let Shot z t = kShotV k
      o = kOut k
   in KickRecord
        { atLeg = kLegN k, atKick = kNum k
        , aimed = if reveal || kShooterN k == viewer then Just z else Nothing
        , kind = Just t, dive = Just (kDiveV k)
        , onTarget = outOnTarget o, ballZone = outZone o
        , ballPos = Just (outBall o), result = outResult o }

entry :: Bool -> String -> (K -> String) -> K -> HistoryEntry
entry reveal viewer other k = HistoryEntry (other k) (kRoundN k) (record reveal viewer k)

stateFor :: Bool -> World -> Int -> Int -> Int -> Role -> String -> String
         -> Bool -> (Int, Int, Int, Int) -> State
stateFor reveal w lg nLegs kickNo r me opp first (ms, os, mt, ot) =
  let pairK = Map.findWithDefault [] (pairKey me opp) (pairOf w)
      sh n = Map.findWithDefault [] n (shotsOf w)
      fc n = Map.findWithDefault [] n (facedOf w)
   in State
        { role = r, leg = lg, legs = nLegs, kick = kickNo, kicksPerMatch = 5
        , iShootFirst = first, myScore = ms, oppScore = os
        , myKicksTaken = mt, oppKicksTaken = ot, opponent = opp
        , myShots = [record reveal me k | k <- pairK, kShooterN k == me]
        , oppShots = [record reveal me k | k <- pairK, kShooterN k == opp]
        , myAllShots = map (entry reveal me kKeeperN) (sh me)
        , myAllFaced = map (entry reveal me kShooterN) (fc me)
        , oppAllShots = map (entry reveal me kKeeperN) (sh opp)
        , oppAllFaced = map (entry reveal me kShooterN) (fc opp)
        }

addKick :: K -> World -> World
addKick k w = w
  { shotsOf = Map.insertWith (++) (kShooterN k) [k] (shotsOf w)
  , facedOf = Map.insertWith (++) (kKeeperN k) [k] (facedOf w)
  , pairOf = Map.insertWith (++) (pairKey (kShooterN k) (kKeeperN k)) [k] (pairOf w)
  }

-- Plays one match, returns (goals of a, goals of b)
playMatch :: Bool -> Int -> Int -> Int -> Bot -> Bot -> (Gen, World) -> ((Int, Int), (Gen, World))
playMatch reveal nLegs lg rnd a b (g0, w0) =
  let order = [(n, s) | n <- [1 .. 5], s <- [True, False]]  -- True = a shoots
      step (g, w, ga, gb, ta, tb) (n, aShoots) =
        let (sb, kb) = if aShoots then (a, b) else (b, a)
            (sScore, kScore) = if aShoots then (ga, gb) else (gb, ga)
            (sTaken, kTaken) = if aShoots then (ta, tb) else (tb, ta)
            sFirst = botName sb == botName a
            sSt = stateFor reveal w lg nLegs n Shooter (botName sb) (botName kb) sFirst
                    (sScore, kScore, sTaken, kTaken)
            kSt = stateFor reveal w lg nLegs n Keeper (botName kb) (botName sb) (not sFirst)
                    (kScore, sScore, kTaken, sTaken)
            (gS, g1) = splitGen g
            (gK, g2) = splitGen g1
            shot = botShoot sb sSt gS
            dv = botKeep kb kSt gK
            (o, g3) = resolveKick shot (Just dv) g2
            k = K (botName sb) (botName kb) lg rnd n shot dv o
            goal = if outResult o == Goal then 1 else 0
         in if aShoots
              then (g3, addKick k w, ga + goal, gb, ta + 1, tb)
              else (g3, addKick k w, ga, gb + goal, ta, tb + 1)
      (gEnd, wEnd, goalsA, goalsB, _, _) = foldl' step (g0, w0, 0, 0, 0, 0) order
   in ((goalsA, goalsB), (gEnd, wEnd))

data Row = Row { rP, rW, rD, rL, rGF, rGA, rPts :: !Int }

emptyRow :: Row
emptyRow = Row 0 0 0 0 0 0 0

addResult :: Int -> Int -> Row -> Row
addResult f a r = r
  { rP = rP r + 1, rW = rW r + fromEnum (f > a), rD = rD r + fromEnum (f == a)
  , rL = rL r + fromEnum (f < a), rGF = rGF r + f, rGA = rGA r + a
  , rPts = rPts r + (if f > a then 3 else if f == a then 1 else 0) }

type Table = Map.Map String Row
type PairStats = Map.Map (String, String) (Int, Int, Int)  -- Matches, points, goal diff

runLeague :: Bool -> Int -> Int -> [Bot] -> (Table, PairStats)
runLeague reveal nLegs seed bots =
  let fixtures = [ (lg, rnd, if even lg then b else a, if even lg then a else b)
                 | lg <- [1 .. nLegs]
                 , (rnd, (a, b)) <- zip [1 ..] (rotatedPairs seed lg bots) ]
      go (t, ps, gw) (lg, rnd, home, away) =
        let ((gh, ga), gw') = playMatch reveal nLegs lg rnd home away gw
            t' = Map.insertWith (\_ r -> addResult gh ga r) (botName home) (addResult gh ga emptyRow)
               $ Map.insertWith (\_ r -> addResult ga gh r) (botName away) (addResult ga gh emptyRow) t
            pts x y = if x > y then 3 else if x == y then 1 else 0
            upd (m1, p1, d1) (m2, p2, d2) = (m1 + m2, p1 + p2, d1 + d2)
            ps' = Map.insertWith upd (botName home, botName away) (1, pts gh ga, gh - ga)
                $ Map.insertWith upd (botName away, botName home) (1, pts ga gh, ga - gh) ps
         in (t', ps', gw')
      (table, pstats, _) = foldl' go (Map.empty, Map.empty, (mkGen seed, emptyWorld)) fixtures
   in (table, pstats)

-- All pairs, shuffled differently in every leg
rotatedPairs :: Int -> Int -> [Bot] -> [(Bot, Bot)]
rotatedPairs seed lg bots =
  let ps = [(a, b) | (i, a) <- zip [0 :: Int ..] bots, (j, b) <- zip [0 ..] bots, i < j]
      key (n, _) = (n * 7919 + seed * 104729 + lg * 15485863) `mod` 1000003
   in map snd (sortOn key (zip [0 :: Int ..] ps))

main :: IO ()
main = do
  args <- getArgs
  let opt name def = case dropWhile (/= name) args of
        (_ : v : _) -> read v
        _ -> def
      strOpt name def = case dropWhile (/= name) args of
        (_ : v : _) -> v
        _ -> def
      nLegs = opt "--legs" 4 :: Int
      nSeeds = opt "--seeds" 10 :: Int
      seed0 = opt "--seed" 1 :: Int
      reveal = "--hide-aim" `notElem` args
      onlyVariants = words (strOpt "--variants" "")
      noPool = "--no-pool" `elem` args
      onlyPool = words (strOpt "--pool" "")
      vs = [b | b <- variants, null onlyVariants || botName b `elem` onlyVariants]
      basePool
        | "--real" `elem` args = realSims
        | "--real57" `elem` args = realSims57
        | "--real60x3" `elem` args = realSims60x3
        | otherwise = realSims60
      pool = [b | b <- basePool, null onlyPool || botName b `elem` onlyPool]
      bots = vs ++ (if noPool then [] else pool)
      focus = strOpt "--focus" (botName (head vs))
      results = [runLeague reveal nLegs s bots | s <- [seed0 .. seed0 + nSeeds - 1]]
      tables = map fst results
      total = Map.unionsWith (\x y -> Row (rP x + rP y) (rW x + rW y) (rD x + rD y) (rL x + rL y)
                                          (rGF x + rGF y) (rGA x + rGA y) (rPts x + rPts y)) tables
      rankIn t n = 1 + length [() | (m, r) <- Map.toList t, m /= n
                                  , (rPts r, rGF r - rGA r, rGF r) > maybe (0, 0, 0) (\x -> (rPts x, rGF x - rGA x, rGF x)) (Map.lookup n t)]
      ranked = sortOn (\(_, r) -> negate (fromIntegral (rPts r) / fromIntegral (max 1 (rP r)) :: Double))
                      (Map.toList total)
      pairs = Map.unionsWith (\(a, b, c) (d, e, f) -> (a + d, b + e, c + f)) (map snd results)
  printf "%d teams, %d legs, %d seeds, aims %s\n" (length bots) nLegs nSeeds
         (if reveal then "revealed" else "hidden")
  printf "%-22s %7s %6s %6s %6s %7s %7s %8s\n" "team" "pts/m" "W%" "D%" "L%" "GF/m" "GA/m" "avgRank"
  mapM_ (\(n, r) -> do
          let m = fromIntegral (max 1 (rP r)) :: Double
              avgRank = fromIntegral (sum [rankIn t n | t <- tables]) / fromIntegral (length tables) :: Double
          printf "%-22s %7.3f %6.1f %6.1f %6.1f %7.3f %7.3f %8.2f\n" n
            (fromIntegral (rPts r) / m) (100 * fromIntegral (rW r) / m)
            (100 * fromIntegral (rD r) / m) (100 * fromIntegral (rL r) / m)
            (fromIntegral (rGF r) / m) (fromIntegral (rGA r) / m) avgRank)
        ranked
  printf "\n%s vs each opponent (points per match, goal diff per match):\n" focus
  mapM_ (\((a, b), (m, p, d)) ->
          if a == focus
            then printf "  %-22s %6.3f %+7.3f\n" b (fromIntegral p / fromIntegral m :: Double)
                         (fromIntegral d / fromIntegral m :: Double)
            else pure ())
        (Map.toList pairs)
  -- With --matrix also print every pair, for the full head to head table
  if "--matrix" `elem` args
    then mapM_ (\((a, b), (m, p, d)) -> printf "pair %s %s %d %d %d\n" a b m p d) (Map.toList pairs)
    else pure ()
