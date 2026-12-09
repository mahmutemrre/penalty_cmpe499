-- | Play your Strategy against a house bot and print every kick.
--
--   cabal run play -- [house_random|house_corners|house_echo|self]
--                     [--legs N] [--seed S] [--quiet] [--hide-aim]
module Main (main) where

import Penalty.Bots (houseBots)
import Penalty.Match
import Penalty.Physics (Outcome (..))
import Penalty.Types
import qualified Strategy
import System.Environment (getArgs)
import Text.Printf (printf)

me :: Bot
me = Bot "my_strategy" Strategy.shoot Strategy.keep

main :: IO ()
main = do
  args <- getArgs
  let opt name def = case dropWhile (/= name) args of
        (_ : v : _) -> read v
        _ -> def
      nLegs = opt "--legs" 2 :: Int
      seed = opt "--seed" 1 :: Int
      quiet = "--quiet" `elem` args
      reveal = "--hide-aim" `notElem` args
      oppName = case [a | a <- args, take 2 a /= "--", a `notElem` map show [nLegs, seed]] of
        (n : _) -> n
        [] -> "house_random"
  opp <- case oppName of
    "self" -> pure me {botName = "my_strategy_2"}
    n -> case [b | b <- houseBots, botName b == n] of
      (b : _) -> pure b
      [] -> fail ("unknown opponent " ++ n ++ "; try one of: self, "
                    ++ unwords (map botName houseBots))
  let results = playSeries reveal nLegs seed me opp
      name A = botName me
      name B = botName opp
  mapM_ (printMatch quiet name) results
  let pts side = sum [points side m | m <- results]
  printf "\nPoints over %d match(es): %s %d | %s %d\n" nLegs (name A) (pts A) (name B) (pts B)
  where
    points side m = case winner m of
      Nothing -> 1 :: Int
      Just w -> if w == side then 3 else 0

printMatch :: Bool -> (Side -> String) -> MatchResult -> IO ()
printMatch quiet name m = do
  if quiet
    then pure ()
    else do
      printf "\n=== Match %d: %s shoots first ===\n" (mLeg m) (name (mFirst m))
      mapM_ line (mKicks m)
  printf "Match %d: %s %d - %d %s\n" (mLeg m) (name A) (goalsA m) (goalsB m) (name B)
  where
    line k = do
      let Shot z t = kShot k
          o = kOutcome k
          (x, y) = outBall o
          keeperSide = if kShooter k == A then B else A
      printf "kick %d %15s -> %s %-6s | %15s dives %s | %-5s ball %s (%.2f, %.2f)\n"
        (kNumber k) (name (kShooter k)) (show z) (show t) (name keeperSide) (show (kDive k))
        (show (outResult o)) (maybe "off target" show (outZone o)) x y
