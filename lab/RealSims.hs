-- Imitations of the 16 real teams of league run 56, fitted from Real_Necmispor_all_runs_run56.json
-- Each bot follows a few simple rules with fixed probabilities and otherwise
-- samples its observed zone mix. Lab only
module RealSims (realSims, realSims57) where

import Data.List (maximumBy)
import Data.Ord (comparing)
import Penalty.Match (Bot (..))
import Penalty.Random
import Penalty.Types
import qualified StrategyLab as S

data KeeperRule = Echo | SideEcho | ModePair | ModeLeague10 | RepeatOwn | BestReplyLeague40
data ShooterRule = QuietCorner | AwaySide | RepeatOwnShot | BestReplyPair

zoneOf :: KickRecord -> Maybe Zone
zoneOf r = case aimed r of
  Just z -> Just z
  Nothing -> ballZone r

mostCommon :: [Zone] -> Maybe Zone
mostCommon [] = Nothing
mostCommon zs = Just (fst (maximumBy (comparing snd) [(z, length (filter (== z) zs)) | z <- allZones]))

lowOf :: Zone -> Zone
lowOf z = case column z of
  L -> LD
  C -> CM
  R -> RD

keeperRule :: KeeperRule -> State -> Maybe Zone
keeperRule rule st = case rule of
  Echo -> lastShot
  SideEcho -> fmap lowOf lastShot
  ModePair -> mostCommon [z | Just z <- map zoneOf (oppShots st)]
  ModeLeague10 -> mostCommon [z | Just z <- map (zoneOf . observed) (take 10 (oppAllShots st))]
  BestReplyLeague40 ->
    let shots = [S.shotIndex (Shot z t) | e <- take 40 (oppAllShots st), let r = observed e, Just z <- [zoneOf r], Just t <- [kind r]]
        freq = S.normalise [fromIntegral (length (filter (== i) shots)) + 0.5 | i <- [0 .. 17]]
     in if null shots then Nothing
        else Just (fst (maximumBy (comparing (negate . snd)) (zip allZones (S.keeperLosses freq))))
  RepeatOwn -> case oppShots st of
    r : _ | atLeg r == leg st -> dive r
    _ -> Nothing
  where
    lastShot = case oppShots st of
      r : _ -> zoneOf r
      [] -> Nothing

shooterRule :: ShooterRule -> State -> Gen -> Maybe Shot
shooterRule rule st g = case rule of
  QuietCorner ->
    let dives = [d | Just d <- map (dive . observed) (take 10 (oppAllFaced st))]
        n z = length (filter (== z) dives)
     in if null dives then Nothing
        else Just (Shot (if n LD < n RD then LD else if n RD < n LD then RD else fst (pick [LD, RD] g)) Placed)
  AwaySide -> case myShots st of
    r : _ | Just d <- dive r -> case column d of
      L -> Just (Shot RD Placed)
      R -> Just (Shot LD Placed)
      C -> Nothing
    _ -> Nothing
  RepeatOwnShot -> case myShots st of
    r : _ | atLeg r == leg st, Just z <- aimed r, Just t <- kind r -> Just (Shot z t)
    _ -> Nothing
  BestReplyPair ->
    let dives = [d | Just d <- map dive (myShots st)]
        freq = S.normalise [fromIntegral (length (filter (== z) dives)) + 0.5 | z <- allZones]
     in if null dives then Nothing
        else Just (fst (maximumBy (comparing snd) (zip allShots (S.shotValues freq))))

-- Walks the rules with their probabilities; falls back to the zone mix
sim :: String -> [(Double, KeeperRule)] -> [(Zone, Double)] -> [(Double, ShooterRule)] -> [(Shot, Double)] -> Bot
sim name keeperRules keeperMix shooterRules shooterMix = Bot name shootFn keepFn
  where
    keepFn st g =
      let (u, g1) = uniform g
          chosen = pickRule u keeperRules
       in case chosen >>= \r -> keeperRule r st of
            Just z -> z
            Nothing -> fst (weighted keeperMix g1)
    shootFn st g =
      let (u, g1) = uniform g
          (g2, g3) = splitGen g1
          chosen = pickRule u shooterRules
       in case chosen >>= \r -> shooterRule r st g2 of
            Just s -> s
            Nothing -> fst (weighted shooterMix g3)
    pickRule u rules = go u rules
      where
        go _ [] = Nothing
        go x ((p, r) : rest) = if x < p then Just r else go (x - p) rest

pl, pw :: Zone -> Shot
pl z = Shot z Placed
pw z = Shot z Power

uniformKeeper :: [(Zone, Double)]
uniformKeeper = [(z, 1) | z <- allZones]

uniformShooter :: [(Shot, Double)]
uniformShooter = [(s, 1) | s <- allShots]

realSims :: [Bot]
realSims =
  [ sim "sim_sweet" [(0.85, SideEcho)] [(RD, 0.46), (CM, 0.33), (LD, 0.17), (LM, 0.04)]
        [(0.5, QuietCorner), (0.15, AwaySide)]
        [(pl RD, 0.40), (pl LD, 0.31), (pl LU, 0.11), (pl RU, 0.09), (pw CD, 0.03), (pl LM, 0.03), (pl CD, 0.02), (pl RM, 0.01)]
  , sim "sim_canolar" [(0.45, ModeLeague10), (0.2, RepeatOwn)] [(LD, 0.38), (RD, 0.20), (CM, 0.19), (LM, 0.16), (RM, 0.07)]
        [(0.25, RepeatOwnShot)]
        [(pl RU, 0.25), (pl LD, 0.18), (pw CD, 0.16), (pl RD, 0.15), (pl LU, 0.10), (pl LM, 0.06), (pl RM, 0.05), (pw CM, 0.03), (pw LD, 0.02)]
  , sim "sim_catspor" [(0.6, ModePair)] [(CM, 0.35), (RM, 0.2), (LM, 0.2), (LD, 0.125), (RD, 0.125)]
        [(0.4, QuietCorner)]
        [(pl RD, 0.29), (pl LD, 0.24), (pl RM, 0.11), (pl LU, 0.09), (pl LM, 0.08), (pl RU, 0.07), (pw CD, 0.06), (pw CM, 0.03), (pw RD, 0.03)]
  , sim "sim_bozova" [(0.7, Echo)] [(CM, 0.52), (LD, 0.20), (RD, 0.14), (LM, 0.07), (RM, 0.07)]
        [(0.1, BestReplyPair)]
        [(pl RD, 0.24), (pl LD, 0.19), (pl RU, 0.18), (pw CD, 0.17), (pl LU, 0.15), (pl RM, 0.06), (pw CM, 0.01)]
  , sim "sim_lightning" [] [(CM, 0.35), (RM, 0.24), (LD, 0.17), (LM, 0.13), (RD, 0.10)]
        []
        [(pw CD, 0.24), (pl RU, 0.23), (pl LD, 0.19), (pl LU, 0.16), (pl RD, 0.13)]
  , sim "sim_muhallebi" [(0.1, ModePair)] [(CM, 0.34), (RD, 0.21), (LD, 0.17), (LM, 0.15), (RM, 0.11)]
        []
        [(pl RD, 0.31), (pl LD, 0.30), (pl LU, 0.17), (pl RU, 0.15), (pw CD, 0.03), (pl LM, 0.01)]
  , sim "sim_galatasaray" [(0.18, Echo)] [(CM, 0.51), (LM, 0.13), (RD, 0.13), (LD, 0.12), (RM, 0.09)]
        [(0.1, BestReplyPair)]
        [(pl LD, 0.26), (pl RD, 0.17), (pl RM, 0.16), (pl LU, 0.11), (pl RU, 0.09), (pl LM, 0.09), (pw CD, 0.04), (pw CM, 0.03)]
  , sim "sim_banana" [(0.14, Echo), (0.13, RepeatOwn)] [(CM, 0.38), (RM, 0.25), (LM, 0.23), (RD, 0.07), (LD, 0.06)]
        []
        [(pw CD, 0.21), (pl LD, 0.20), (pl LU, 0.19), (pl RU, 0.19), (pl RD, 0.16)]
  , sim "sim_03af" [] [(CM, 0.38), (LM, 0.24), (RM, 0.19), (LD, 0.09), (RD, 0.09)]
        []
        [(pw CD, 0.22), (pl RD, 0.21), (pl LU, 0.20), (pl RU, 0.17), (pl LD, 0.15)]
  , sim "sim_panteam" [(0.29, ModePair)] [(RD, 0.25), (LD, 0.24), (CM, 0.21), (LM, 0.13), (RM, 0.13), (LU, 0.04)]
        [(0.12, BestReplyPair)]
        [(pl RU, 0.19), (pw CD, 0.19), (pl RM, 0.14), (pl LU, 0.12), (pl RD, 0.11), (pl LD, 0.09), (pw CM, 0.07), (pl CD, 0.03), (pl CU, 0.02)]
  , sim "sim_panenka" [] [(LD, 0.51), (RD, 0.20), (CM, 0.12), (RM, 0.09), (LM, 0.07)]
        []
        [(pl LU, 0.33), (pl LD, 0.30), (pl RU, 0.17), (pl RD, 0.11), (pw CD, 0.05)]
  , sim "sim_diva" [] [(CM, 0.37), (LD, 0.20), (RM, 0.14), (LM, 0.14), (RD, 0.13)]
        [(0.12, RepeatOwnShot)]
        [(pl LD, 0.30), (pl RD, 0.19), (pl RU, 0.19), (pl LU, 0.15), (pw CD, 0.10), (pl RM, 0.03)]
  , sim "sim_finalists" [] [(CM, 0.40), (RD, 0.15), (LD, 0.13), (LM, 0.13), (RM, 0.11), (LU, 0.04), (RU, 0.03)]
        [(0.15, BestReplyPair)]
        [ (pl RU, 0.16), (pl LU, 0.13), (pl LD, 0.11), (pl RD, 0.11), (pw CM, 0.11), (pl LM, 0.07), (pl RM, 0.06)
        , (pw CD, 0.06), (pl CD, 0.05), (pw RM, 0.04), (pw LD, 0.03), (pw LM, 0.03) ]
  , sim "sim_pureluck" [] [(CM, 0.44), (RM, 0.20), (LM, 0.16), (RD, 0.12), (LD, 0.07)]
        []
        [(pw CD, 0.24), (pl LU, 0.23), (pl RD, 0.19), (pl LD, 0.19), (pl RU, 0.12)]
  , sim "sim_esa" [] uniformKeeper [] uniformShooter
  , sim "sim_tokyo" [] uniformKeeper [] uniformShooter
  ]

-- Same teams as they played in run 57 (Real_Necmispor_run57.json); EG_FC is new there, Sweet_Bounza unchanged
realSims57 :: [Bot]
realSims57 =
  [ sim "s57_egfc" [(0.4, ModePair)] [(RD, 0.32), (RM, 0.23), (LM, 0.18), (CM, 0.18), (LD, 0.07)]
        [(0.08, BestReplyPair)]
        [(pl RU, 0.22), (pl RD, 0.20), (pl LD, 0.16), (pl LU, 0.14), (pw CD, 0.12), (pw CM, 0.05), (pl LM, 0.02), (pl RM, 0.02)]
  , sim "s57_muhallebi" [(0.12, ModePair)] [(CM, 0.37), (RD, 0.21), (LD, 0.17), (LM, 0.14), (RM, 0.09)]
        [(0.3, QuietCorner)]
        [(pl LD, 0.27), (pl LU, 0.22), (pl RD, 0.20), (pl RU, 0.16), (pw CD, 0.07)]
  , sim "s57_panteam" [(0.3, RepeatOwn)] [(CM, 0.63), (LD, 0.10), (LM, 0.09), (RM, 0.09), (RD, 0.06)]
        []
        [(pl LD, 0.23), (pl LU, 0.21), (pw CD, 0.20), (pl RU, 0.19), (pl RD, 0.10)]
  , sim "s57_bozova" [(0.6, Echo)] [(CM, 0.66), (RM, 0.10), (RD, 0.09), (LD, 0.07), (RU, 0.03)]
        [(0.14, BestReplyPair)]
        [(pl LD, 0.28), (pl RU, 0.21), (pl RD, 0.17), (pl LU, 0.13), (pw CD, 0.12), (pl LM, 0.05)]
  , sim "s57_galatasaray" [(0.4, SideEcho)] [(CM, 0.51), (RM, 0.16), (LD, 0.13), (RD, 0.13), (LM, 0.06)]
        [(0.3, QuietCorner)]
        [(pl RD, 0.23), (pl LD, 0.22), (pl RU, 0.14), (pl LM, 0.12), (pl LU, 0.11), (pl RM, 0.08), (pw CD, 0.04)]
  , sim "s57_catspor" [(0.65, Echo)] [(CM, 0.83), (RD, 0.05), (RM, 0.04), (LD, 0.04), (LM, 0.04)]
        [(0.26, BestReplyPair)]
        [(pl LD, 0.23), (pw CM, 0.19), (pl RD, 0.12), (pl LM, 0.10), (pl RM, 0.09), (pl CD, 0.08), (pl RU, 0.07), (pw CD, 0.04)]
  , sim "s57_sweet" [(0.9, SideEcho)] [(RD, 0.39), (CM, 0.34), (LD, 0.23), (LM, 0.04)]
        [(0.5, QuietCorner), (0.15, AwaySide)]
        [(pl LD, 0.51), (pl LU, 0.18), (pl RD, 0.16), (pl RU, 0.08), (pw CD, 0.04), (pl LM, 0.03)]
  , sim "s57_canolar" [(0.6, BestReplyLeague40), (0.15, RepeatOwn)] [(CM, 0.60), (RD, 0.15), (LD, 0.11), (LM, 0.06), (RM, 0.06)]
        []
        [(pl LD, 0.17), (pl LM, 0.15), (pl RD, 0.13), (pl RU, 0.13), (pw CD, 0.12), (pl RM, 0.11), (pl LU, 0.08), (pw CM, 0.05)]
  , sim "s57_diva" [(0.45, BestReplyLeague40), (0.2, Echo)] [(CM, 0.61), (LM, 0.14), (RM, 0.13), (RD, 0.09), (LD, 0.03)]
        [(0.35, QuietCorner), (0.1, RepeatOwnShot)]
        [(pl LD, 0.33), (pl RD, 0.23), (pw CD, 0.19), (pl RU, 0.13), (pl LU, 0.04)]
  , sim "s57_lightning" [(0.3, BestReplyLeague40)] [(CM, 0.38), (RM, 0.28), (LM, 0.16), (RD, 0.10), (LD, 0.07)]
        []
        [(pw CD, 0.26), (pl LD, 0.20), (pl RD, 0.18), (pl RU, 0.17), (pl LU, 0.15)]
  , sim "s57_finalists" [(0.45, SideEcho)] [(CM, 0.44), (RD, 0.14), (LD, 0.14), (RM, 0.11), (LM, 0.08), (LU, 0.04), (RU, 0.03)]
        [(0.15, BestReplyPair)]
        [ (pl LD, 0.19), (pl LU, 0.15), (pl RD, 0.13), (pl LM, 0.10), (pl RU, 0.09), (pw CM, 0.09), (pw RM, 0.06)
        , (pl RM, 0.03), (pl CD, 0.03), (pw CD, 0.05), (pw LD, 0.04), (pw LM, 0.04) ]
  , sim "s57_03af" [(0.3, BestReplyLeague40)] [(CM, 0.35), (LM, 0.19), (RM, 0.17), (RD, 0.15), (LD, 0.13)]
        []
        [(pl LU, 0.23), (pl LD, 0.21), (pl RU, 0.21), (pl RD, 0.17), (pw CD, 0.14)]
  , sim "s57_banana" [] [(CM, 0.35), (LM, 0.22), (RM, 0.22), (LD, 0.10), (RD, 0.10)]
        []
        [(pw CD, 0.21), (pl LU, 0.19), (pl RU, 0.19), (pl LD, 0.19), (pl RD, 0.18)]
  , sim "s57_pureluck" [] [(CM, 0.39), (LM, 0.27), (RM, 0.20), (LD, 0.07), (RD, 0.06)]
        []
        [(pl RU, 0.25), (pw CD, 0.22), (pl RD, 0.20), (pl LU, 0.17), (pl LD, 0.13)]
  , sim "s57_panenka" [(0.3, RepeatOwn)] [(RD, 0.49), (RM, 0.15), (LD, 0.13), (LM, 0.12), (CM, 0.10)]
        [(0.3, RepeatOwnShot)]
        [(pl RU, 0.33), (pl RD, 0.29), (pl LU, 0.20), (pl LD, 0.09), (pw CD, 0.06)]
  , sim "s57_esa" [] uniformKeeper [] uniformShooter
  , sim "s57_tokyo" [] uniformKeeper [] uniformShooter
  ]
