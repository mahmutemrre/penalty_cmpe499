-- Checks the nash mixes against the payoff table in Strategy.hs
-- Best shot vs nashKeeper and best zone vs nashShooter should both be the game value
module Main (main) where

import Penalty.Types
import StrategyLab
import Text.Printf (printf)

main :: IO ()
main = do
  let shotEVs = shotValues nashKeeper
      conceded = keeperLosses nashShooter
  printf "best shot vs nashKeeper:      %.5f\n" (maximum shotEVs)
  printf "best zone vs nashShooter:     %.5f (goals conceded)\n" (minimum conceded)
  printf "gap (should be ~0):           %.5f\n" (maximum shotEVs - minimum conceded)
  mapM_ (\(s, v) -> printf "  %-14s %.4f\n" (show s) v) (zip allShots shotEVs)
