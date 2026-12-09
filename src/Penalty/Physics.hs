{-# LANGUAGE Safe, BangPatterns #-}
-- | The physics of one kick. This is a faithful copy of the server's
-- referee (same formulas, same parameters), so local results match the
-- league statistically.
--
-- Coordinates are metres in the goal plane, seen from the shooter:
-- x = 0 is the middle of the goal, negative = shooter's left; y = height.
module Penalty.Physics
  ( ShotParams (..)
  , params
  , physicsVersion
  , goalWidth
  , goalHeight
  , zonePoint
  , isOnTarget
  , classify
  , saveProbability
  , Outcome (..)
  , resolveKick
  ) where

import Penalty.Random
import Penalty.Types

data ShotParams = ShotParams
  { sigmaX        :: Double  -- ^ horizontal scatter (m)
  , sigmaY        :: Double  -- ^ vertical scatter (m)
  , biasY         :: Double  -- ^ upward drift (m)
  , saveBase      :: Double  -- ^ committed dive cap, includes CD and CU
  , keeperReach   :: Double  -- ^ committed dive circular reach (m)
  , staySaveBase  :: Double  -- ^ CM (stay central) cap
  , stayReachX    :: Double  -- ^ CM horizontal reach (m)
  , stayReachY    :: Double  -- ^ CM vertical reach (m)
  } deriving (Show)

-- Keep synchronized with penalty/config.py in the Python referee.
params :: ShotType -> ShotParams
params Placed = ShotParams 0.42 0.29 0.00 0.82 1.30 0.95 1.50 2.20
params Power  = ShotParams 0.75 0.45 0.10 0.68 0.95 0.90 1.30 2.00

physicsVersion :: String
physicsVersion = "v2-rebalanced-2026-11"

goalWidth, goalHeight, ballRadius :: Double
goalWidth = 7.32
goalHeight = 2.44
ballRadius = 0.11

-- | Aim point of a shooter / dive point of a keeper.
zonePoint :: Zone -> (Double, Double)
zonePoint z = (colX (column z), rowY (row z))
  where
    colX L = -2.85
    colX C = 0
    colX R = 2.85
    rowY D = 0.30
    rowY M = 1.22
    rowY U = 2.05

isOnTarget :: (Double, Double) -> Bool
isOnTarget (x, y) = abs x < goalWidth / 2 && y < goalHeight

-- | Zone in which the ball crossed the line ('Nothing' = missed the frame).
classify :: (Double, Double) -> Maybe Zone
classify p@(x, y)
  | not (isOnTarget p) = Nothing
  | otherwise = Just (zoneAt col rw)
  where
    col | x < -goalWidth / 6 = L
        | x > goalWidth / 6 = R
        | otherwise = C
    rw | y < goalHeight / 3 = D
       | y > 2 * goalHeight / 3 = U
       | otherwise = M

-- | Different reach for the standing keeper (CM) and committed dives.
-- Upper balls are progressively harder to save, without a zone-boundary jump.
saveProbability :: ShotType -> (Double, Double) -> Maybe Zone -> Double
saveProbability _ _ Nothing = 0
saveProbability t (bx, by) (Just keeperZone) =
  let p = params t
      (kx, ky) = zonePoint keeperZone
      dx = bx - kx
      dy = by - ky
      (base, exponent) =
        if keeperZone == CM
        then (staySaveBase p,
              negate ((dx / stayReachX p) ^ (2 :: Int)
                     + (dy / stayReachY p) ^ (2 :: Int)))
        else (saveBase p,
              negate ((dx * dx + dy * dy) / (keeperReach p * keeperReach p)))
      u = max 0 (min 1 ((by - 1.15) / (goalHeight - 1.15)))
      smooth = u * u * (3 - 2 * u)
      relief = 1 - 0.32 * smooth
   in max 0 (min 1 (base * exp exponent * relief))

data Outcome = Outcome
  { outBall     :: (Double, Double)
  , outOnTarget :: Bool
  , outZone     :: Maybe Zone
  , outSaveProb :: Double
  , outResult   :: Result
  } deriving (Show)

-- | Simulate one kick.
resolveKick :: Shot -> Maybe Zone -> Gen -> (Outcome, Gen)
resolveKick (Shot aimZone t) keeperDive g0 =
  let p = params t
      (tx, ty) = zonePoint aimZone
      (nx, g1) = gaussian g0
      (ny, g2) = gaussian g1
      x = tx + sigmaX p * nx
      y = max ballRadius (ty + biasY p + sigmaY p * ny)
      ball = (x, y)
   in if not (isOnTarget ball)
        then (Outcome ball False Nothing 0 Miss, g2)
        else
          let ps = saveProbability t ball keeperDive
              (saved, g3) = bernoulli ps g2
           in (Outcome ball True (classify ball) ps (if saved then Saved else Goal), g3)

