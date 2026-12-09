-- | Local round-robin practice league. This simpler offline implementation
-- plays one series at a time. At the beginning of each series both bots can
-- study every completed series that either has previously played.
--
--   cabal run league -- [--legs N] [--seed S]
module Main (main) where

import Data.List (foldl', sortOn)
import qualified Data.Map.Strict as Map
import Penalty.Bots (houseBots)
import Penalty.Match
import Penalty.Types (HistoryEntry (..), KickRecord)
import qualified Strategy
import System.Environment (getArgs)
import Text.Printf (printf)

data Row = Row { pl, w, d, l, gf, ga, pts :: !Int }

emptyRow :: Row
emptyRow = Row 0 0 0 0 0 0 0

addMatch :: Int -> Int -> Row -> Row
addMatch for against r = r
  { pl = pl r + 1
  , w = w r + fromEnum (for > against)
  , d = d r + fromEnum (for == against)
  , l = l r + fromEnum (for < against)
  , gf = gf r + for
  , ga = ga r + against
  , pts = pts r + (if for > against then 3 else if for == against then 1 else 0)
  }

type Archive = Map.Map String ([HistoryEntry], [HistoryEntry])

archived :: Archive -> String -> ([HistoryEntry], [HistoryEntry])
archived h name = Map.findWithDefault ([], []) name h

-- A simple deterministic local pseudonym. The server uses salted SHA-256
-- instead; offline house-bot names are public and this is not a secret ID.
localId :: String -> String
localId name = "opp_local_" ++ show (foldl' step (5381 :: Int) name)
  where step h c = (h * 33 + fromEnum c) `mod` (2147483647 :: Int)

annotate :: String -> KickRecord -> HistoryEntry
annotate otherName = HistoryEntry (localId otherName) 0

-- Include this series' completed kicks at the front of older series' kicks.
-- Pair-only myShots/oppShots keep their original meaning for existing bots.
withHistory :: Archive -> Bot -> Bot -> Bot
withHistory archive me other =
  let (mineS, mineF) = archived archive (botName me)
      (otherS, otherF) = archived archive (botName other)
      decorate st = st
        { opponent = localId (botName other)
        , myAllShots = map (annotate (botName other)) (myShots st) ++ mineS
        , myAllFaced = map (annotate (botName other)) (oppShots st) ++ mineF
        , oppAllShots = map (annotate (botName me)) (oppShots st) ++ otherS
        , oppAllFaced = map (annotate (botName me)) (myShots st) ++ otherF
        }
   in me { botShoot = \st g -> botShoot me (decorate st) g
         , botKeep  = \st g -> botKeep me (decorate st) g }

archiveSeries :: Archive -> Bot -> Bot -> [MatchResult] -> Archive
archiveSeries archive a b ms = foldl' addKick archive [k | m <- ms, k <- mKicks m]
  where
    addKick acc k =
      let (shooter, keeper) = if kShooter k == A
                              then (botName a, botName b)
                              else (botName b, botName a)
          shotRecord = annotate keeper (toRecord True True k)
          facedRecord = annotate shooter (toRecord True False k)
          (oldShots, oldFaced) = archived acc shooter
          (keeperShots, keeperFaced) = archived acc keeper
       in Map.insert keeper (keeperShots, facedRecord : keeperFaced)
        $ Map.insert shooter (shotRecord : oldShots, oldFaced) acc

main :: IO ()
main = do
  args <- getArgs
  let opt name def = case dropWhile (/= name) args of
        (_ : v : _) -> read v
        _ -> def
      nLegs = opt "--legs" 20 :: Int
      seed = opt "--seed" 1 :: Int
      bots = Bot "my_strategy" Strategy.shoot Strategy.keep : houseBots
      pairs = [(a, b) | (i, a) <- zip [0 :: Int ..] bots
                      , (j, b) <- zip [0 ..] bots, i < j]
      (table, _) = foldl' addSeries (Map.empty, Map.empty) (zip [0 ..] pairs)
      addSeries (t, archive) (i, (a, b)) =
        let a' = withHistory archive a b
            b' = withHistory archive b a
            matches = playSeries True nLegs (seed * 1000 + i) a' b'
            t' = foldl' (addMatchToTable a b) t matches
            archive' = archiveSeries archive a b matches
         in (t', archive')
      addMatchToTable a b acc m =
        Map.insertWith (\_ old -> addMatch (goalsB m) (goalsA m) old)
          (botName b) (addMatch (goalsB m) (goalsA m) emptyRow)
          (Map.insertWith (\_ old -> addMatch (goalsA m) (goalsB m) old)
            (botName a) (addMatch (goalsA m) (goalsB m) emptyRow) acc)
      ranked = sortOn (\(n, r) -> (negate (pts r), negate (gf r - ga r), negate (gf r), n))
                      (Map.toList table)
  printf "%-2s %-16s %4s %4s %4s %4s %5s %5s %5s %5s\n"
    "#" "team" "P" "W" "D" "L" "GF" "GA" "GD" "Pts"
  mapM_ (\(i, (n, r)) -> printf "%-2d %-16s %4d %4d %4d %4d %5d %5d %5d %5d\n"
           (i :: Int) n (pl r) (w r) (d r) (l r) (gf r) (ga r) (gf r - ga r) (pts r))
        (zip [1 ..] ranked)
