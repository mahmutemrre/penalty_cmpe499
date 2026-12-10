-- Strategies compared by the replay; each gives a shooting and a keeping policy
module ReplayVariants (replayVariants, payoff, nashS, nashK) where

import Penalty.Random (mkGen)
import Penalty.Types
import qualified PolicyV2 as V2
import qualified PolicyV3 as V3
import qualified PolicyV4 as V4
import qualified PolicyV5 as V5
import qualified StrategyLab as S
import qualified StrategyPrev as P

nashS, nashK :: [Double]
nashS = V5.nashShooter
nashK = V5.nashKeeper

payoff :: Shot -> Zone -> Double
payoff shot zone = V5.payoffTable !! V5.shotIndex shot !! fromEnum zone

replayVariants :: [(String, State -> [Double], State -> [Double])]
replayVariants =
  [ ("nash", const V5.nashShooter, const V5.nashKeeper)
  , ("v2", \st -> V2.shootWith V2.defaultParams st (mkGen 1), \st -> V2.keepWith V2.defaultParams st (mkGen 1))
  , ("v3", \st -> V3.shootWith V3.defaultParams st (mkGen 1), \st -> V3.keepWith V3.defaultParams st (mkGen 1))
  , ("v4", \st -> V4.shootWith V4.defaultParams st (mkGen 1), \st -> V4.keepWith V4.defaultParams st (mkGen 1))
  , ("v5", \st -> V5.shootWith V5.defaultParams st (mkGen 1), \st -> V5.keepWith V5.defaultParams st (mkGen 1))
  , ours "new" S.defaultParams
  , ("prev", P.shootPolicy P.defaultParams, P.keepPolicy P.defaultParams)
  , ours "b0" d { S.pCheckBias = 0 }
  , ours "bm1" d { S.pCheckBias = -1 }
  , ours "r8" d { S.pCheckRate = 8 }
  , ours "r8b0" d { S.pCheckRate = 8, S.pCheckBias = 0 }
  , ours "s30" d { S.pCheckSteps = 30 }
  , ours "dec90" d { S.pCheckDecay = 0.90 }
  , ours "floor2" d { S.pNashFloor = 0.2 }
  , ours "t01" d { S.pTempShoot = 0.01, S.pTempKeep = 0.01 }
  , ours "dec95" d { S.pDecay = 0.95 }
  ]
  where
    ours name params = (name, S.shootPolicy params, S.keepPolicy params)
    d = S.defaultParams
