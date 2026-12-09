-- How long one decision takes with very long fake histories
module Main (main) where

import Control.Exception (evaluate)
import Penalty.Random
import Penalty.Types
import qualified Strategy
import System.CPUTime (getCPUTime)
import System.Environment (getArgs)
import Text.Printf (printf)

fakeRecord :: Int -> KickRecord
fakeRecord i =
  let z = toEnum (i * 7 `mod` 9)
      d = toEnum (i * 5 `mod` 9)
   in KickRecord (1 + i `div` 50) (1 + i `mod` 5) (if even i then Just z else Nothing)
        (Just (if i `mod` 3 == 0 then Power else Placed)) (Just d) True (Just z)
        (Just (fromIntegral (i `mod` 7) - 3, 0.2 + fromIntegral (i `mod` 5) * 0.4))
        (toEnum (i `mod` 3))

fakeEntries :: Int -> [HistoryEntry]
fakeEntries n = [HistoryEntry ("team" ++ show (i `mod` 40)) (i `div` 10) (fakeRecord i) | i <- [1 .. n]]

timeIt :: String -> IO a -> IO ()
timeIt label act = do
  t0 <- getCPUTime
  _ <- act
  t1 <- getCPUTime
  printf "%-28s %8.1f ms\n" label (fromIntegral (t1 - t0) / 1e9 :: Double)

main :: IO ()
main = do
  args <- getArgs
  let n = case args of
        (a : _) -> read a
        [] -> 5000
      recs = map fakeRecord [1 .. min n 200]
      st r = State r 3 4 3 5 True 1 2 2 2 "team1" recs recs
                   (fakeEntries n) (fakeEntries n) (fakeEntries n) (fakeEntries n)
  _ <- evaluate (length (show (st Shooter)))
  timeIt "first shoot (cold tables)" (evaluate (Strategy.shoot (st Shooter) (mkGen 1)))
  timeIt "first keep" (evaluate (Strategy.keep (st Keeper) (mkGen 2)))
  mapM_ (\s -> timeIt ("shoot seed " ++ show s) (evaluate (Strategy.shoot (st Shooter) (mkGen s)))) [3, 4]
  mapM_ (\s -> timeIt ("keep seed " ++ show s) (evaluate (Strategy.keep (st Keeper) (mkGen s)))) [5, 6]
