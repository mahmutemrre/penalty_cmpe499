-- Our own bots that take part in the experiments
module Variants (variants) where

import Penalty.Match (Bot (..))
import Penalty.Types (allShots, allZones)
import qualified StrategyLab as S
import qualified StrategyV2 as V2
import qualified StrategyV3 as V3
import qualified StrategyV4 as V4
import qualified StrategyV5Old as V5

ours :: String -> S.Params -> Bot
ours name prm = Bot name (S.shootWith prm) (S.keepWith prm)

-- Old V4 submission, before the nash fix and the exploit check
v4 :: String -> (V4.Params -> V4.Params) -> Bot
v4 name f = let prm = f V4.defaultParams in Bot name (V4.shootWith prm) (V4.keepWith prm)

-- Current Strategy.hs with the check turned off, so only the nash fix
nashFixOnly :: S.Params
nashFixOnly = S.defaultParams { S.pCheckRate = 0, S.pCheckBias = 50 }

variants :: [Bot]
variants =
  [ ours "new" S.defaultParams
  , ours "nobal" S.defaultParams { S.pBalance = 0 }
  , ours "n_bm1" S.defaultParams { S.pCheckBias = -1 }
  , ours "final" S.defaultParams { S.pTempShoot = 0.02, S.pTempKeep = 0.02, S.pCheckBias = -1 }
  , ours "bal1" S.defaultParams { S.pBalance = 1 }
  , ours "bal2" S.defaultParams { S.pBalance = 2 }
  , ours "bal05" S.defaultParams { S.pBalance = 0.5 }
  , Bot "v5" (V5.shootWith V5.defaultParams) (V5.keepWith V5.defaultParams)
  , Bot "nashref" (\_ g -> S.sampleFrom allShots S.nashShooter g) (\_ g -> S.sampleFrom allZones S.nashKeeper g)
  , v4 "v4" id
  , ours "a_only" nashFixOnly
  , ours "new_rate2" S.defaultParams { S.pCheckRate = 2 }
  , ours "new_rate8" S.defaultParams { S.pCheckRate = 8 }
  , ours "new_us1" S.defaultParams { S.pCheckVsUs = 1 }
  , Bot "v3" (V3.shootWith V3.defaultParams) (V3.keepWith V3.defaultParams)
  , Bot "v2" (V2.shootWith V2.defaultParams) (V2.keepWith V2.defaultParams)
    -- Small changes of V4, they play the role of classmates with a similar bot
  , v4 "sib_temp008" (\p -> p { V4.pTempShoot = 0.008, V4.pTempKeep = 0.008 })
  , v4 "sib_floor03" (\p -> p { V4.pNashFloor = 0.03 })
  , v4 "sib_smooth03" (\p -> p { V4.pSmoothing = 0.03 })
  , v4 "sib_decay85" (\p -> p { V4.pDecay = 0.85 })
  ]
