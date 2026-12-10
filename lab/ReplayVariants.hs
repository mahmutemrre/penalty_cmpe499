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
  , ("prev_t003", P.shootPolicy P.defaultParams { P.pTempShoot = 0.003, P.pTempKeep = 0.003 }, P.keepPolicy P.defaultParams { P.pTempShoot = 0.003, P.pTempKeep = 0.003 })
  , ours "bal05" d { S.pBalance = 0.5 }
  , ours "bal1" d { S.pBalance = 1 }
  , ours "bal2" d { S.pBalance = 2 }
  , ours "bal3" d { S.pBalance = 3 }
  , ours "bal15" d { S.pBalance = 1.5 }
  , ours "bal2b0" d { S.pBalance = 2, S.pCheckBias = 0 }
  , ours "bal2bm1" d { S.pBalance = 2, S.pCheckBias = -1 }
  , ours "bal2w20" d { S.pBalance = 2, S.pBalanceSize = 20 }
  , ours "bal2w80" d { S.pBalance = 2, S.pBalanceSize = 80 }
  , ours "bal2f2" d { S.pBalance = 2, S.pNashFloor = 0.2 }
  , ours "bal3w20" d { S.pBalance = 3, S.pBalanceSize = 20 }
  , ours "bal4" d { S.pBalance = 4 }
  , ours "bal4w20" d { S.pBalance = 4, S.pBalanceSize = 20 }
  , ours "bal3bm1" d { S.pBalance = 3, S.pCheckBias = -1 }
  , ours "nobal" d { S.pBalance = 0 }
  , ours "n_b0" d { S.pCheckBias = 0 }
  , ours "n_bm1" d { S.pCheckBias = -1 }
  , ours "n_bm2" d { S.pCheckBias = -2 }
  , ours "n_w30" d { S.pBalanceSize = 30 }
  , ours "n_b4w30" d { S.pBalance = 4, S.pBalanceSize = 30 }
  , ours "n_t01" d { S.pTempShoot = 0.01, S.pTempKeep = 0.01 }
  , ours "n_t02" d { S.pTempShoot = 0.02, S.pTempKeep = 0.02 }
  , ours "n_t03" d { S.pTempShoot = 0.03, S.pTempKeep = 0.03 }
  , ours "n_t01bm1" d { S.pTempShoot = 0.01, S.pTempKeep = 0.01, S.pCheckBias = -1 }
  , ours "n_t02bm1" d { S.pTempShoot = 0.02, S.pTempKeep = 0.02, S.pCheckBias = -1 }
  , ours "n_t01bm2" d { S.pTempShoot = 0.01, S.pTempKeep = 0.01, S.pCheckBias = -2 }
  , ours "bal1w20" d { S.pBalance = 1, S.pBalanceSize = 20 }
  , ours "bal1w80" d { S.pBalance = 1, S.pBalanceSize = 80 }
  , ours "b0" d { S.pCheckBias = 0 }
  , ours "bm1" d { S.pCheckBias = -1 }
  , ours "r8" d { S.pCheckRate = 8 }
  , ours "r8b0" d { S.pCheckRate = 8, S.pCheckBias = 0 }
  , ours "s30" d { S.pCheckSteps = 30 }
  , ours "dec90" d { S.pCheckDecay = 0.90 }
  , ours "floor2" d { S.pNashFloor = 0.2 }
  , ours "t01" d { S.pTempShoot = 0.01, S.pTempKeep = 0.01 }
  , ours "t003" d { S.pTempShoot = 0.003, S.pTempKeep = 0.003 }
  , ours "t003s" d { S.pTempShoot = 0.003 }
  , ours "t003k" d { S.pTempKeep = 0.003 }
  , ours "nb" d { S.pBalance = 0 }
  , ours "nb_t003" d { S.pBalance = 0, S.pTempShoot = 0.003, S.pTempKeep = 0.003 }
  , ours "b4_t003" d { S.pBalance = 4, S.pTempShoot = 0.003, S.pTempKeep = 0.003 }
  , ours "b5_t003" d { S.pBalance = 5, S.pTempShoot = 0.003, S.pTempKeep = 0.003 }
  , ours "dec95" d { S.pDecay = 0.95 }
  ]
  where
    ours name params = (name, S.shootPolicy params, S.keepPolicy params)
    d = S.defaultParams
