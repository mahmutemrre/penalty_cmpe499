-- | Versions of our own strategy that take part in local experiments.
module Variants (variants) where

import Penalty.Match (Bot (..))
import qualified StrategyLab as S
import qualified StrategyV2 as V2
import qualified StrategyV3 as V3

ours :: String -> S.Params -> Bot
ours name prm = Bot name (S.shootWith prm) (S.keepWith prm)

combo :: S.Params
combo = S.defaultParams { S.pSmoothing = 0.06, S.pNashHalf = 0.5, S.pTempShoot = 0.003
                        , S.pTempKeep = 0.003, S.pNashFloor = 0.0, S.pWindow = 120
                        , S.pDecay = 0.90 }

variants :: [Bot]
variants =
  [ ours "best" combo
  , ours "best_copy" combo
  , Bot "v3" (V3.shootWith V3.defaultParams) (V3.keepWith V3.defaultParams)
  , Bot "v2" (V2.shootWith V2.defaultParams) (V2.keepWith V2.defaultParams)
  , ours "best_smooth03" combo { S.pSmoothing = 0.03 }
  , ours "best_decay85" combo { S.pDecay = 0.85 }
  , ours "best_floor03" combo { S.pNashFloor = 0.03 }
  , ours "best_temp008" combo { S.pTempShoot = 0.008, S.pTempKeep = 0.008 }
  ]
