-- | The program the server builds around your Strategy module. It talks to
-- the referee over stdin/stdout, one line per request. You never need to
-- edit this file, but you can run it to see the protocol:
--
--   $ cabal run bot
--   READY
--   SHOOT 42 1 2 1 5 1 0 0 0 0 opp_x 0 0 0 0 0 0 <- you type this
--   LD Placed                                     <- your shoot answer
--
-- Request:  SHOOT|KEEP seed leg legs kick kpm first myScore oppScore
--           myTaken oppTaken opponent nMy rec.. nOpp rec..
--           nMyAll historyEntry.. nMyFaced historyEntry..
--           nOppAll historyEntry.. nOppFaced historyEntry.. (newest-first)
-- Record:   leg,kick,aim,type,dive,onTarget,ballZone,x,y,result   ("-" = none)
-- History:  round,anonymousOpponent,record
-- Answer:   "<Zone> <ShotType>" | "<Zone>" | "ERR <message>"
module Main (main) where

import Control.Exception (SomeException, evaluate, try)
import Data.List (intercalate)
import Penalty.Random (Gen, mkGen)
import Penalty.Types
import qualified Strategy
import System.IO
import Text.Read (readMaybe)

main :: IO ()
main = do
  hSetBuffering stdout LineBuffering
  putStrLn "READY"
  loop

loop :: IO ()
loop = do
  eof <- isEOF
  if eof
    then pure ()
    else do
      line <- getLine
      answer <- respond line
      putStrLn answer
      loop

-- If these two lines do not compile, your shoot/keep have the wrong type.
shoot :: State -> Gen -> Shot
shoot = Strategy.shoot

keep :: State -> Gen -> Zone
keep = Strategy.keep

respond :: String -> IO String
respond line = case words line of
  (cmd : rest) | cmd `elem` ["SHOOT", "KEEP"] ->
    case parseRequest cmd rest of
      Nothing -> pure "ERR could not parse request"
      Just (seed, st) -> do
        let g = mkGen seed
            out = case role st of
              Shooter -> let Shot z t = shoot st g in show z ++ " " ++ show t
              Keeper -> show (keep st g)
        r <- try (evaluate (length out `seq` out)) :: IO (Either SomeException String)
        pure $ case r of
          Right s -> s
          Left e -> "ERR " ++ oneLine (show e)
  _ -> pure "ERR unknown command"
  where
    oneLine = take 900 . map (\c -> if c == '\n' then ' ' else c)

parseRequest :: String -> [String] -> Maybe (Int, State)
parseRequest cmd ws = do
  (seed : l : ls : k : kpm : first : ms : os : mt : ot : opp : rest) <- Just ws
  let num = readMaybe :: String -> Maybe Int
  (mine, rest') <- records rest
  (theirs, rest'') <- records rest'
  (myAllS, rest3) <- historyRecords rest''
  (myAllF, rest4) <- historyRecords rest3
  (oppAllS, rest5) <- historyRecords rest4
  (oppAllF, leftover) <- historyRecords rest5
  if not (null leftover) then Nothing else pure ()
  st <- State (if cmd == "SHOOT" then Shooter else Keeper)
          <$> num l <*> num ls <*> num k <*> num kpm <*> fmap (== 1) (num first)
          <*> num ms <*> num os <*> num mt <*> num ot <*> Just opp
          <*> Just mine <*> Just theirs
          <*> Just myAllS <*> Just myAllF <*> Just oppAllS <*> Just oppAllF
  s <- num seed
  pure (s, st)

records :: [String] -> Maybe ([KickRecord], [String])
records (n : rest) = do
  count <- readMaybe n
  let (now, later) = splitAt count rest
  recs <- mapM record now
  if length recs == count then Just (recs, later) else Nothing
records [] = Nothing

historyRecords :: [String] -> Maybe ([HistoryEntry], [String])
historyRecords (n : rest) = do
  count <- readMaybe n
  if count < 0 then Nothing else do
    let (now, later) = splitAt count rest
    recs <- mapM historyRecord now
    if length recs == count then Just (recs, later) else Nothing
historyRecords [] = Nothing

historyRecord :: String -> Maybe HistoryEntry
historyRecord tok = case splitOn ',' tok of
  (rnd : opp : fields) ->
    HistoryEntry opp <$> readMaybe rnd <*> record (intercalate "," fields)
  _ -> Nothing

record :: String -> Maybe KickRecord
record tok = case splitOn ',' tok of
  [l, k, a, t, d, onT, bz, x, y, res] ->
    KickRecord <$> readMaybe l <*> readMaybe k <*> opt a <*> opt t <*> opt d
      <*> Just (onT == "1") <*> opt bz <*> pos x y <*> readMaybe res
  _ -> Nothing
  where
    opt "-" = Just Nothing
    opt s = Just <$> readMaybe s
    pos "-" _ = Just Nothing
    pos _ "-" = Just Nothing
    pos a b = (\p q -> Just (p, q)) <$> readMaybe a <*> readMaybe b

splitOn :: Char -> String -> [String]
splitOn c s = case break (== c) s of
  (a, []) -> [a]
  (a, _ : rest) -> a : splitOn c rest
