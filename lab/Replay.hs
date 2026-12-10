-- Replays the real league kicks (real_run56.txt) through our strategies.
-- For every decision we took, it rebuilds the State we would have seen (our own
-- histories are exact; the opponent's league-wide histories only hold kicks
-- against us, because the download has nothing else) and scores each variant's
-- policy against what the opponent really did, using the exact payoff table.
-- Usage: replay [--file real_run56.txt] [--team NAME] [--hide-aim] [--variants "a b"] [--from-leg N] [--dump VARIANT]
module Main (main) where

import Data.List (foldl', isPrefixOf, sortOn)
import qualified Data.Map.Strict as Map
import Penalty.Types
import System.Environment (getArgs)
import Text.Printf (printf)
import ReplayVariants (replayVariants, payoff, nashS, nashK)

me :: String
me = "Real_Necmispor"

data Line = Line
  { lLeg, lRound, lKick :: Int
  , lOurShot            :: Bool
  , lShooter, lKeeper   :: String
  , lAim                :: Zone
  , lType               :: ShotType
  , lDive               :: Zone
  , lOn                 :: Bool
  , lBall               :: Maybe Zone
  , lX, lY              :: Double
  , lRes                :: Result
  , lWeFirst            :: Bool
  }

parseLine :: String -> Line
parseLine s = case words s of
  [lg, rd, kk, ro, sh, ke, aim, ty, dv, on, bz, x, y, res, fi] ->
    Line (read lg) (read rd) (read kk) (ro == "S") sh ke (read aim) (read ty) (read dv) (read on)
         (if bz == "-" then Nothing else Just (read bz)) (read x) (read y) (read res) (read fi)
  _ -> error ("bad line: " ++ s)

toRecord :: Bool -> Line -> KickRecord
toRecord hide l = KickRecord
  { atLeg = lLeg l, atKick = lKick l
  , aimed = if hide && lShooter l /= me then Nothing else Just (lAim l)
  , kind = Just (lType l), dive = Just (lDive l), onTarget = lOn l, ballZone = lBall l
  , ballPos = Just (lX l, lY l), result = lRes l }

-- History is newest first
-- Quirks rebuild the State the way a server that differs from the kit's documentation might:
--   rev = lists oldest first, both = league lists mix shooting and keeping kicks,
--   match = pairing lists hold only the current match, oppempty = no opponent league lists
stateAt :: Bool -> [Line] -> Line -> State
stateAt = stateWith []

stateWith :: [String] -> Bool -> [Line] -> Line -> State
stateWith quirks hide history now =
  let quirk q = q `elem` quirks
      order = if quirk "rev" then reverse else id
      opp = if lOurShot now then lKeeper now else lShooter now
      rec = toRecord hide
      sameMatch l = lLeg l == lLeg now && lRound l == lRound now
      current = filter sameMatch history
      goals who = length [() | l <- current, lShooter l == who, lRes l == Goal]
      taken who = length [() | l <- current, lShooter l == who]
      entry other l = HistoryEntry other (lRound l) (rec l)
   in State
        { role = if lOurShot now then Shooter else Keeper
        , leg = lLeg now, legs = 20, kick = lKick now, kicksPerMatch = 5
        , iShootFirst = lWeFirst now
        , myScore = goals me, oppScore = goals opp
        , myKicksTaken = taken me, oppKicksTaken = taken opp
        , opponent = opp
        , myShots = order [rec l | l <- pairing, lShooter l == me, lKeeper l == opp]
        , oppShots = order [rec l | l <- pairing, lShooter l == opp]
        , myAllShots = order [entry (other l) l | l <- history, if quirk "both" then involves me l else lShooter l == me]
        , myAllFaced = order [entry (other l) l | l <- history, if quirk "both" then involves me l else lKeeper l == me]
        , oppAllShots = order [entry me l | not (quirk "oppempty"), l <- history, if quirk "both" then involves opp l else lShooter l == opp]
        , oppAllFaced = order [entry me l | not (quirk "oppempty"), l <- history, if quirk "both" then involves opp l else lKeeper l == opp]
        }
  where
    pairing = if "match" `elem` quirks then filter (\l -> lLeg l == lLeg now && lRound l == lRound now) history else history
    involves who l = lShooter l == who || lKeeper l == who
    other l = if lShooter l == me then lKeeper l else lShooter l

data Acc = Acc { aN :: !Int, aSum :: !Double, aLog :: !Double }

addAcc :: Double -> Double -> Acc -> Acc
addAcc v lg (Acc n s l) = Acc (n + 1) (s + v) (l + lg)

main :: IO ()
main = do
  args <- getArgs
  let strOpt name def = case dropWhile (/= name) args of
        (_ : v : _) -> v
        _ -> def
      file = strOpt "--file" "real_run56.txt"
      team = strOpt "--team" ""
      hide = "--hide-aim" `elem` args
      quirks = words (map (\c -> if c == ',' then ' ' else c) (strOpt "--quirk" ""))
      fromLeg = read (strOpt "--from-leg" "1") :: Int
      only = words (strOpt "--variants" "")
      vs = [v | v@(n, _, _) <- replayVariants, null only || n `elem` only]
  ls <- map parseLine . filter (not . ("#" `isPrefixOf`)) . lines <$> readFile file
  -- With --dump NAME print every decision of that variant (policy, opponent action, value)
  let dumpName = strOpt "--dump" ""
  if not (null dumpName)
    then mapM_ (\(l, history) ->
           case [v | v@(n, _, _) <- replayVariants, n == dumpName] of
             (_, shootP, keepP) : _ -> do
               let st = stateWith quirks hide history l
                   showTop names p = unwords [printf "%s:%.2f" (show n) pr | (n, pr) <- take 4 (sortOn (negate . snd) (zip names p)), pr > 0.01]
               if lOurShot l
                 then let p = shootP st
                       in printf "leg %2d kick %d SHOOT their dive %-3s | value %.3f nash %.3f | %s\n" (lLeg l) (lKick l) (show (lDive l))
                            (sum [pr * payoff s (lDive l) | (s, pr) <- zip allShots p])
                            (sum [pr * payoff s (lDive l) | (s, pr) <- zip allShots nashS]) (showTop allShots p)
                 else let q = keepP st
                          shot = Shot (lAim l) (lType l)
                       in printf "leg %2d kick %d KEEP their shot %-12s | value %.3f nash %.3f | %s\n" (lLeg l) (lKick l) (show shot)
                            (sum [pr * payoff shot z | (z, pr) <- zip allZones q])
                            (sum [pr * payoff shot z | (z, pr) <- zip allZones nashK]) (showTop allZones q)
             [] -> pure ())
         [ (l, reverse (take i ls)) | (i, l) <- zip [0 :: Int ..] ls
         , null team || (if lOurShot l then lKeeper l else lShooter l) == team ]
    else pure ()
  -- With --marginal print each variant's average policy over all decisions, next to our real choices
  if "--marginal" `elem` args
    then do
      let mine = [ (l, reverse (take i ls)) | (i, l) <- zip [0 :: Int ..] ls
                 , null team || (if lOurShot l then lKeeper l else lShooter l) == team ]
          shootStates = [stateWith quirks hide h l | (l, h) <- mine, lOurShot l]
          keepStates = [stateWith quirks hide h l | (l, h) <- mine, not (lOurShot l)]
          average :: [[Double]] -> [Double]
          average ps = map (/ fromIntegral (length ps)) (foldl1 (zipWith (+)) ps)
          realShoot = average [[if s == Shot (lAim l) (lType l) then 1 else 0 | s <- allShots] | (l, _) <- mine, lOurShot l]
          realKeep = average [[if z == lDive l then 1 else 0 | z <- allZones] | (l, _) <- mine, not (lOurShot l)]
          showTop names p = unwords [printf "%s:%.2f" (show n) pr | (n, pr) <- take 7 (sortOn (negate . snd) (zip names p))]
      printf "%-8s shoot %s\n" "real" (showTop allShots realShoot :: String)
      printf "%-8s keep  %s\n" "real" (showTop allZones realKeep :: String)
      mapM_ (\(n, shootP, keepP) -> do
               printf "%-8s shoot %s\n" n (showTop allShots (average (map shootP shootStates)) :: String)
               printf "%-8s keep  %s\n" n (showTop allZones (average (map keepP keepStates)) :: String)) vs
    else pure ()
  let opponentOf l = if lOurShot l then lKeeper l else lShooter l
      decisions = [ (l, reverse before) | (i, l) <- zip [0 :: Int ..] ls
                  , null team || opponentOf l == team, lLeg l >= fromLeg
                  , let before = take i ls ]
      -- Key: (variant, opponent, shooting?)
      step acc (l, history) =
        let st = stateWith quirks hide history l
            opp = opponentOf l
            scored = [ (name, value, logLik)
                     | (name, shootP, keepP) <- vs
                     , let (value, logLik) =
                             if lOurShot l
                               then let p = shootP st
                                     in ( sum [pr * payoff s (lDive l) | (s, pr) <- zip allShots p]
                                        , log (max 1e-9 (sum [pr | (s, pr) <- zip allShots p, s == Shot (lAim l) (lType l)])) )
                               else let q = keepP st
                                     in ( sum [pr * payoff (Shot (lAim l) (lType l)) z | (z, pr) <- zip allZones q]
                                        , log (max 1e-9 (sum [pr | (z, pr) <- zip allZones q, z == lDive l])) ) ]
            actual = ("actual", if lRes l == Goal then 1 else 0, 0)
            exact = ("pairXG", payoff (Shot (lAim l) (lType l)) (lDive l), 0)
            ins m (name, value, logLik) =
              foldr (\k -> Map.insertWith (\_ old -> addAcc value logLik old) k (addAcc value logLik (Acc 0 0 0)))
                    m [(name, opp, lOurShot l), (name, "ALL", lOurShot l)]
         in foldl' ins acc (actual : exact : scored)
      result = foldl' step Map.empty decisions
      names = "actual" : "pairXG" : [n | (n, _, _) <- vs]
      opps = "ALL" : Map.keys (Map.fromList [(opponentOf l, ()) | (l, _) <- decisions])
  printf "%-20s %-5s" "opponent" "role"
  mapM_ (printf " %9s") names
  printf "\n"
  mapM_ (\(o, sh) -> do
          printf "%-20s %-5s" o (if sh then "shoot" else "keep")
          mapM_ (\n -> case Map.lookup (n, o, sh) result of
                          Just a -> printf " %9.4f" (aSum a / fromIntegral (aN a))
                          Nothing -> printf " %9s" "-") names
          printf "\n")
        [(o, sh) | o <- opps, sh <- [True, False]]
  printf "\nLog-likelihood of our real actions (per decision), ALL:\n"
  mapM_ (\n -> case (Map.lookup (n, "ALL", True) result, Map.lookup (n, "ALL", False) result) of
                  (Just a, Just b) -> printf "  %-12s shoot %8.4f keep %8.4f\n" n (aLog a / fromIntegral (aN a)) (aLog b / fromIntegral (aN b))
                  _ -> pure ()) [n | (n, _, _) <- vs]
