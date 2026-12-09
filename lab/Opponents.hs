-- | A pool of practice opponents that imitate strategies classmates are
-- likely to write. Used only for local experiments, never submitted.
module Opponents (opponentPool, mkBot) where

import Data.List (maximumBy, minimumBy)
import Data.Ord (comparing)
import Penalty.Bots (houseBots)
import Penalty.Match (Bot (..))
import Penalty.Random
import Penalty.Types
import qualified StrategyLab as S

mkBot :: String -> (State -> Gen -> Shot) -> (State -> Gen -> Zone) -> Bot
mkBot = Bot

opponentPool :: [Bot]
opponentPool =
  houseBots ++
  [ nashBot, biasedBot, freqBot, fictitiousBot, softFictitiousBot
  , powerCentreBot, echoAwayBot, wslsBot, mirrorBot, topBinsBot
  , leftFootBot, keeperStaysBot, sequenceBot, noRepeatBot, cycleBot ]

zoneOf :: KickRecord -> Maybe Zone
zoneOf r = case aimed r of
  Just z -> Just z
  Nothing -> ballZone r

counts :: [Zone] -> [(Zone, Int)]
counts zs = [(z, length (filter (== z) zs)) | z <- allZones]

mostCommon :: [Zone] -> Maybe Zone
mostCommon [] = Nothing
mostCommon zs = Just (fst (maximumBy (comparing snd) (counts zs)))

sampleD :: [a] -> [Double] -> Gen -> a
sampleD xs ws g = fst (weighted (zip xs ws) g)

-- | Plays the minimax mixes and nothing else.
nashBot :: Bot
nashBot = Bot "nash" (\_ g -> sampleD allShots S.nashShooter g)
                     (\_ g -> sampleD allZones S.nashKeeper g)

-- | A fixed, lopsided habit.
biasedBot :: Bot
biasedBot = Bot "biased" sh kp
  where
    sh _ g = sampleD [Shot LD Placed, Shot RD Placed, Shot LU Power, Shot CM Placed]
                     [0.4, 0.2, 0.2, 0.2] g
    kp _ g = sampleD [LD, RD, CM] [0.4, 0.3, 0.3] g

-- | Keeper dives to the opponent's most frequent zone; shooter aims at a
-- corner the keeper has used least.
freqBot :: Bot
freqBot = Bot "freq" sh kp
  where
    kp st g = case mostCommon [z | Just z <- map zoneOf (oppShots st)] of
      Just z -> z
      Nothing -> fst (pick [LD, RD] g)
    sh st g =
      let dives = [d | Just d <- map dive (myShots st)]
          corners = [LD, LU, RD, RU]
          score z = length (filter (== z) dives)
          low = minimum (map score corners)
          (z, _) = pick [c | c <- corners, score c == low] g
       in Shot z Placed

-- | Deterministic best response to the opponent's league-wide frequencies.
fictitiousBot :: Bot
fictitiousBot = Bot "fictitious" sh kp
  where
    sh st _ =
      let dives = [d | Just d <- map (dive . observed) (oppAllFaced st)]
          freq = S.normalise [fromIntegral (length (filter (== z) dives)) + 1 | z <- allZones]
          vals = S.shotValues freq
       in fst (maximumBy (comparing snd) (zip allShots vals))
    kp st _ =
      let shots = [S.shotIndex (Shot z t) | e <- oppAllShots st, let r = observed e
                                          , Just z <- [zoneOf r], Just t <- [kind r]]
          freq = S.normalise [fromIntegral (length (filter (== i) shots)) + 1 | i <- [0 .. 17]]
          losses = S.keeperLosses freq
       in fst (minimumBy (comparing snd) (zip allZones losses))

-- | Softmax version of the above, harder to exploit.
softFictitiousBot :: Bot
softFictitiousBot = Bot "soft_fictitious" sh kp
  where
    sh st g =
      let dives = [d | Just d <- map (dive . observed) (oppAllFaced st)]
          freq = S.normalise [fromIntegral (length (filter (== z) dives)) + 1 | z <- allZones]
       in sampleD allShots (S.softmax 0.04 (S.shotValues freq)) g
    kp st g =
      let shots = [S.shotIndex (Shot z t) | e <- oppAllShots st, let r = observed e
                                          , Just z <- [zoneOf r], Just t <- [kind r]]
          freq = S.normalise [fromIntegral (length (filter (== i) shots)) + 1 | i <- [0 .. 17]]
       in sampleD allZones (S.softmax 0.04 (map negate (S.keeperLosses freq))) g

-- | Blasts down the middle, keeper never moves.
powerCentreBot :: Bot
powerCentreBot = Bot "power_centre" sh (\_ _ -> CM)
  where sh _ g = Shot (fst (pick [CD, CM, CU] g)) Power

-- | Keeper copies the opponent's last shot zone; shooter avoids the
-- keeper's last dive.
echoAwayBot :: Bot
echoAwayBot = Bot "echo_away" sh kp
  where
    kp st g = case oppShots st of
      r : _ | Just z <- zoneOf r -> z
      _ -> fst (pick allZones g)
    sh st g =
      let lastDive = case myShots st of
            r : _ -> dive r
            [] -> Nothing
          options = [z | z <- [LD, LU, RD, RU, LM, RM], Just z /= lastDive]
          (z, g1) = pick options g
          (t, _) = pick allShotTypes g1
       in Shot z t

-- | Win-stay, lose-shift in both roles.
wslsBot :: Bot
wslsBot = Bot "wsls" sh kp
  where
    sh st g = case myShots st of
      r : _ | result r == Goal, Just z <- aimed r, Just t <- kind r -> Shot z t
      _ -> let (z, g1) = pick allZones g
               (t, _) = pick allShotTypes g1
            in Shot z t
    kp st g = case oppShots st of
      r : _ | result r == Saved, Just d <- dive r -> d
      _ -> fst (pick allZones g)

-- | Confused about the viewpoint: dives to the MIRROR of the opponent's
-- favourite zone; shoots random low corners.
mirrorBot :: Bot
mirrorBot = Bot "mirror" sh kp
  where
    sh _ g = Shot (fst (pick [LD, RD] g)) Placed
    kp st g = case mostCommon [z | Just z <- map zoneOf (oppShots st)] of
      Just z -> S.mirrorZone z
      Nothing -> fst (pick [LD, RD] g)

-- | Likes the top corners and dives to corners.
topBinsBot :: Bot
topBinsBot = Bot "top_bins" sh kp
  where
    sh _ g = let (z, g1) = pick [LU, RU] g
                 (t, _) = pick allShotTypes g1
              in Shot z t
    kp _ g = fst (pick [LD, LU, RD, RU] g)

-- | Strong side preference in both roles.
leftFootBot :: Bot
leftFootBot = Bot "left_foot" sh kp
  where
    sh _ g = sampleD [Shot LD Placed, Shot LM Placed, Shot LU Placed, Shot CD Power]
                     [0.35, 0.25, 0.2, 0.2] g
    kp _ g = sampleD [LD, LM, CM, RM] [0.3, 0.3, 0.2, 0.2] g

-- | Keeper mostly stays; shooter uses mid-height sides with power.
keeperStaysBot :: Bot
keeperStaysBot = Bot "stay_keeper" sh kp
  where
    sh _ g = Shot (fst (pick [LM, RM] g)) Power
    kp _ g = sampleD [CM, LD, RD] [0.7, 0.15, 0.15] g

-- | The same scripted sequence in every match, by kick number.
sequenceBot :: Bot
sequenceBot = Bot "sequence" sh kp
  where
    sh st _ = [Shot LD Placed, Shot RU Placed, Shot RD Power, Shot LU Placed, Shot CD Power]
                !! (max 1 (min 5 (kick st)) - 1)
    kp st _ = [RD, LD, CM, RM, LM] !! (max 1 (min 5 (kick st)) - 1)

-- | Never repeats its previous zone (in either role), otherwise random corners.
noRepeatBot :: Bot
noRepeatBot = Bot "no_repeat" sh kp
  where
    corners = [LD, LU, RD, RU, CD]
    sh st g = let prev = case myAllShots st of
                    e : _ -> aimed (observed e)
                    [] -> Nothing
                  (z, _) = pick [c | c <- corners, Just c /= prev] g
               in Shot z Placed
    kp st g = let prev = case myAllFaced st of
                    e : _ -> dive (observed e)
                    [] -> Nothing
               in fst (pick [c | c <- [LD, RD, CM, LM, RM], Just c /= prev] g)

-- | Cycles through zones across its whole league history.
cycleBot :: Bot
cycleBot = Bot "cycle" sh kp
  where
    sh st _ = let n = length (myAllShots st)
               in [Shot LD Placed, Shot RD Placed, Shot LU Power, Shot RU Power] !! (n `mod` 4)
    kp st _ = let n = length (myAllFaced st)
               in [LD, CM, RD, LM, RM] !! (n `mod` 5)
