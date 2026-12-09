{-# LANGUAGE Safe #-}
-- | A pure, local referee: plays series between two bots exactly the way the
-- league does (5 kicks each per match, first shooter alternates per leg,
-- history shared across the legs of a series).
module Penalty.Match
  ( Bot (..)
  , Side (..)
  , Kick (..)
  , MatchResult (..)
  , playSeries
  , stateFor
  , toRecord
  , winner
  ) where

import Data.List (foldl')
import Penalty.Physics
import Penalty.Random
import Penalty.Types

data Bot = Bot
  { botName  :: String
  , botShoot :: State -> Gen -> Shot
  , botKeep  :: State -> Gen -> Zone
  }

data Side = A | B
  deriving (Eq, Show)

other :: Side -> Side
other A = B
other B = A

data Kick = Kick
  { kLeg     :: Int
  , kNumber  :: Int
  , kShooter :: Side
  , kShot    :: Shot
  , kDive    :: Zone
  , kOutcome :: Outcome
  } deriving (Show)

data MatchResult = MatchResult
  { mLeg   :: Int
  , mFirst :: Side
  , goalsA :: Int
  , goalsB :: Int
  , mKicks :: [Kick]   -- ^ in the order they were taken
  } deriving (Show)

winner :: MatchResult -> Maybe Side
winner m
  | goalsA m > goalsB m = Just A
  | goalsB m > goalsA m = Just B
  | otherwise = Nothing

toRecord :: Bool -> Bool -> Kick -> KickRecord
toRecord revealAim mine k =
  let Shot z t = kShot k
      o = kOutcome k
   in KickRecord
        { atLeg = kLeg k
        , atKick = kNumber k
        , aimed = if revealAim || mine then Just z else Nothing
        , kind = Just t
        , dive = Just (kDive k)
        , onTarget = outOnTarget o
        , ballZone = outZone o
        , ballPos = Just (outBall o)
        , result = outResult o
        }

-- | The 'State' a side sees. @history@ is newest first (most recent
-- completed kick at the head). @current@ is the match being played.
stateFor :: Bool -> Int -> Role -> Side -> [Kick] -> MatchResult -> Int -> State
stateFor revealAim nLegs r me history current kickNo =
  let inMatch = mKicks current
      goals s = if s == A then goalsA current else goalsB current
   in State
        { role = r
        , leg = mLeg current
        , legs = nLegs
        , kick = kickNo
        , kicksPerMatch = 5
        , iShootFirst = mFirst current == me
        , myScore = goals me
        , oppScore = goals (other me)
        , myKicksTaken = length [k | k <- inMatch, kShooter k == me]
        , oppKicksTaken = length [k | k <- inMatch, kShooter k /= me]
        , opponent = "opp_local"
        , myShots = [toRecord revealAim True k | k <- history, kShooter k == me]
        , oppShots = [toRecord revealAim False k | k <- history, kShooter k /= me]
        -- A standalone local series has exactly two participants. The
        -- local league command supplies previous other-pairing observations.
        , myAllShots = [HistoryEntry "opp_local" 0 (toRecord revealAim True k)
                       | k <- history, kShooter k == me]
        , myAllFaced = [HistoryEntry "opp_local" 0 (toRecord revealAim False k)
                       | k <- history, kShooter k /= me]
        , oppAllShots = [HistoryEntry "opp_local" 0 (toRecord revealAim False k)
                        | k <- history, kShooter k /= me]
        , oppAllFaced = [HistoryEntry "opp_local" 0 (toRecord revealAim True k)
                        | k <- history, kShooter k == me]
        }

-- | Play @nLegs@ matches. Deterministic for a given seed.
-- The accumulated history uses cons (:) so the latest kick is always first.
-- Returned MatchResult.mKicks is chronological for readable local match logs.
playSeries :: Bool -> Int -> Int -> Bot -> Bot -> [MatchResult]
playSeries revealAim nLegs seed botA botB =
  let (_, done, _) = foldl' playLeg (mkGen seed, [], []) [1 .. nLegs]
   in reverse done
  where
    botOf A = botA
    botOf B = botB

    playLeg (g, done, historyNewest) l =
      let first = if odd l then A else B
          start = MatchResult l first 0 0 []
          order = [(n, s) | n <- [1 .. 5], s <- [first, other first]]
          (g', finished, history') = foldl' step (g, start, historyNewest) order
       in (g', finished {mKicks = reverse (mKicks finished)} : done, history')

    -- The current match is accumulated newest-first internally, while the
    -- public match log is reversed to chronological order at the end.
    step (g, cur, historyNewest) (n, shooter) =
      let keeper = other shooter
          sState = stateFor revealAim nLegs Shooter shooter historyNewest cur n
          kState = stateFor revealAim nLegs Keeper keeper historyNewest cur n
          (gShoot, g1) = splitGen g
          (gKeep, g2) = splitGen g1
          shot = botShoot (botOf shooter) sState gShoot
          diveZ = botKeep (botOf keeper) kState gKeep
          (o, g3) = resolveKick shot (Just diveZ) g2
          k = Kick (mLeg cur) n shooter shot diveZ o
          scored = outResult o == Goal
          cur' = cur
            { mKicks = k : mKicks cur
            , goalsA = goalsA cur + (if scored && shooter == A then 1 else 0)
            , goalsB = goalsB cur + (if scored && shooter == B then 1 else 0)
            }
       in (g3, cur', k : historyNewest)
