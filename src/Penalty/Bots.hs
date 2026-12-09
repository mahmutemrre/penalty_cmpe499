{-# LANGUAGE Safe #-}
-- | Three intentionally simple benchmark bots.
-- These are reference opponents, not examples of advanced strategy.
module Penalty.Bots
  ( houseBots
  , randomBot
  , cornerBot
  , echoBot
  ) where

import Penalty.Match (Bot (..))
import Penalty.Random
import Penalty.Types

houseBots :: [Bot]
houseBots = [randomBot, cornerBot, echoBot]

-- | Uniformly choose a shooting zone, shot type, and goalkeeper zone.
randomBot :: Bot
randomBot = Bot "house_random" shootRandom keepRandom
  where
    shootRandom _ g =
      let (zone, g1) = pick allZones g
          (shotType, _) = pick allShotTypes g1
       in Shot zone shotType
    keepRandom _ g = fst (pick allZones g)

-- | Choose one of four corners with a placed shot;
-- guard one of the two low corners. Easy to anticipate.
cornerBot :: Bot
cornerBot = Bot "house_corners" shootCorner keepCorner
  where
    shootCorner _ g = Shot (fst (pick [LD, LU, RD, RU] g)) Placed
    keepCorner _ g = fst (pick [LD, RD] g)

-- | Copy the most recent observed opponent shot.
-- On its own shot, copy both zone and type where known;
-- as goalkeeper, dive to the previous opponent aim zone.
-- Histories are newest-first. With no history, use the centre.
echoBot :: Bot
echoBot = Bot "house_echo" shootEcho keepEcho
  where
    lastShot st = case oppShots st of
      rec : _ -> Just rec
      []      -> Nothing
    lastZone rec = case aimed rec of
      Just z -> Just z
      Nothing -> ballZone rec
    shootEcho st _ = case lastShot st of
      Nothing -> Shot CM Placed
      Just rec -> Shot (maybe CM id (lastZone rec)) (maybe Placed id (kind rec))
    keepEcho st _ = case lastShot st of
      Nothing -> CM
      Just rec -> maybe CM id (lastZone rec)
