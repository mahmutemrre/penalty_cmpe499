{-# LANGUAGE Safe #-}
-- | A small, pure random number generator (SplitMix64).
--
-- Your strategy receives a fresh 'Gen' on every call. Every function here
-- returns the value AND the next generator: thread it through if you need
-- several random numbers, e.g.
--
-- > let (x, g1) = uniform g0
-- >     (z, g2) = pick allZones g1
module Penalty.Random
  ( Gen
  , mkGen
  , nextWord
  , uniform
  , uniformR
  , bernoulli
  , pick
  , weighted
  , gaussian
  , splitGen
  ) where

import Data.Bits (shiftR, xor)
import Data.Word (Word64)

newtype Gen = Gen Word64
  deriving (Eq, Show)

mkGen :: Int -> Gen
mkGen seed = Gen (mix (fromIntegral seed))

golden :: Word64
golden = 0x9e3779b97f4a7c15

mix :: Word64 -> Word64
mix z0 =
  let z1 = (z0 `xor` (z0 `shiftR` 30)) * 0xbf58476d1ce4e5b9
      z2 = (z1 `xor` (z1 `shiftR` 27)) * 0x94d049bb133111eb
   in z2 `xor` (z2 `shiftR` 31)

nextWord :: Gen -> (Word64, Gen)
nextWord (Gen s) = let s' = s + golden in (mix s', Gen s')

-- | Uniform 'Double' in [0, 1).
uniform :: Gen -> (Double, Gen)
uniform g =
  let (w, g') = nextWord g
   in (fromIntegral (w `shiftR` 11) / 9007199254740992, g')

-- | Uniform 'Int' in [lo, hi] (inclusive).
uniformR :: (Int, Int) -> Gen -> (Int, Gen)
uniformR (lo, hi) g
  | hi < lo = uniformR (hi, lo) g
  | otherwise =
      let (u, g') = uniform g
       in (lo + min (hi - lo) (floor (u * fromIntegral (hi - lo + 1))), g')

-- | 'True' with probability p.
bernoulli :: Double -> Gen -> (Bool, Gen)
bernoulli p g = let (u, g') = uniform g in (u < p, g')

-- | Uniformly random element of a NON-EMPTY list.
pick :: [a] -> Gen -> (a, Gen)
pick [] _ = error "Penalty.Random.pick: empty list"
pick xs g = let (i, g') = uniformR (0, length xs - 1) g in (xs !! i, g')

-- | Random element with the given (non-negative, not all zero) weights.
weighted :: [(a, Double)] -> Gen -> (a, Gen)
weighted [] _ = error "Penalty.Random.weighted: empty list"
weighted xs g =
  let total = sum [max 0 w | (_, w) <- xs]
      (u, g') = uniform g
      go _ [(x, _)] = x
      go t ((x, w) : rest)
        | t < max 0 w = x
        | otherwise = go (t - max 0 w) rest
      go _ [] = fst (head xs)
   in if total <= 0 then pick (map fst xs) g' else (go (u * total) xs, g')

-- | Standard normal sample (Box-Muller).
gaussian :: Gen -> (Double, Gen)
gaussian g =
  let (u1, g1) = uniform g
      (u2, g2) = uniform g1
      r = sqrt (-2 * log (max 1e-300 (1 - u1)))
   in (r * cos (2 * pi * u2), g2)

-- | Two independent generators.
splitGen :: Gen -> (Gen, Gen)
splitGen g =
  let (a, g1) = nextWord g
      (b, _) = nextWord g1
   in (Gen (mix a), Gen (mix (b `xor` golden)))
