{-# LANGUAGE Safe #-}
-- | Everything your strategy sees and returns.
--
-- Zones are named FROM THE SHOOTER'S POINT OF VIEW, and the keeper uses the
-- same names: a keeper who dives to 'LD' covers the shooter's left-down
-- corner.
--
-- >   LU  CU  RU        L = left,  C = centre, R = right
-- >   LM  CM  RM        U = up,    M = middle, D = down
-- >   LD  CD  RD
module Penalty.Types
  ( Zone (..)
  , Column (..)
  , Row (..)
  , ShotType (..)
  , Shot (..)
  , Role (..)
  , Result (..)
  , KickRecord (..)
  , HistoryEntry (..)
  , State (..)
  , allZones
  , allShotTypes
  , allShots
  , column
  , row
  , zoneAt
  ) where

data Zone = LD | LM | LU | CD | CM | CU | RD | RM | RU
  deriving (Eq, Ord, Show, Read, Enum, Bounded)

data Column = L | C | R
  deriving (Eq, Ord, Show, Read, Enum, Bounded)

data Row = D | M | U
  deriving (Eq, Ord, Show, Read, Enum, Bounded)

-- | 'Placed' is accurate but slower (easier to save when the keeper guesses
-- right). 'Power' is fast but wild: it misses the frame more often.
data ShotType = Placed | Power
  deriving (Eq, Ord, Show, Read, Enum, Bounded)

-- | What 'shoot' returns: where you aim and how you hit it.
data Shot = Shot Zone ShotType
  deriving (Eq, Ord, Show, Read)

data Role = Shooter | Keeper
  deriving (Eq, Show, Read)

data Result = Goal | Saved | Miss
  deriving (Eq, Ord, Show, Read, Enum, Bounded)

-- | One earlier kick between you and your current opponent.
data KickRecord = KickRecord
  { atLeg    :: Int              -- ^ match number in the series (1..legs)
  , atKick   :: Int              -- ^ kick number in that match (1..5)
  , aimed    :: Maybe Zone       -- ^ intended zone ('Nothing' if hidden or the shot was invalid)
  , kind     :: Maybe ShotType   -- ^ shot type ('Nothing' if the shot was invalid)
  , dive     :: Maybe Zone       -- ^ where the keeper dived ('Nothing' = invalid answer, did not move)
  , onTarget :: Bool             -- ^ did the ball cross the line inside the frame?
  , ballZone :: Maybe Zone       -- ^ zone the ball crossed the line in ('Nothing' = off target)
  , ballPos  :: Maybe (Double, Double)  -- ^ exact (x, y) in metres where the ball ended up
  , result   :: Result
  } deriving (Eq, Show, Read)

-- | An earlier completed kick, annotated with the fixture round and the
-- anonymous ID of the other participant in THAT historical match.
-- All IDs remain stable within one league run, but are different in a later
-- run. In the cross-opponent histories the same fixture can appear from the
-- shooting or goalkeeping perspective. The head is the newest observation.
data HistoryEntry = HistoryEntry
  { against      :: String     -- ^ anonymous ID of the other team in this kick
  , fixtureRound :: Int        -- ^ round within the league leg (0 in a local series)
  , observed     :: KickRecord -- ^ what happened in this kick
  } deriving (Eq, Show, Read)

-- | The situation when your function is called. Every list is NEWEST FIRST.
-- The first two histories are limited to the current pairing, for backwards
-- compatibility. The other four cover every completed kick by or against
-- yourself and the current opponent, including other pairings in THIS run.
-- Nothing from a future kick or a previous league run is available.
data State = State
  { role          :: Role
  , leg           :: Int         -- ^ current match number in the series
  , legs          :: Int         -- ^ matches in the series
  , kick          :: Int         -- ^ current kick number in this match (1..kicksPerMatch)
  , kicksPerMatch :: Int
  , iShootFirst   :: Bool        -- ^ do I take the first kick of each round in this match?
  , myScore       :: Int         -- ^ goals in the current match
  , oppScore      :: Int
  , myKicksTaken  :: Int         -- ^ kicks already taken in the current match
  , oppKicksTaken :: Int
  , opponent      :: String      -- ^ anonymous id of the opponent (stable within one league run)
  , myShots       :: [KickRecord]  -- ^ newest-first my shots against this opponent (their keeper's dives included)
  , oppShots      :: [KickRecord]  -- ^ newest-first their shots against me (my dives included)
  , myAllShots    :: [HistoryEntry] -- ^ all my shots against every team
  , myAllFaced    :: [HistoryEntry] -- ^ all shots I defended against every team
  , oppAllShots   :: [HistoryEntry] -- ^ all shots my current opponent has taken
  , oppAllFaced   :: [HistoryEntry] -- ^ all shots my current opponent has defended
  } deriving (Eq, Show, Read)

allZones :: [Zone]
allZones = [minBound .. maxBound]

allShotTypes :: [ShotType]
allShotTypes = [minBound .. maxBound]

-- | All 18 possible shots.
allShots :: [Shot]
allShots = [Shot z t | t <- allShotTypes, z <- allZones]

column :: Zone -> Column
column z = toEnum (fromEnum z `div` 3)

row :: Zone -> Row
row z = toEnum (fromEnum z `mod` 3)

zoneAt :: Column -> Row -> Zone
zoneAt c r = toEnum (fromEnum c * 3 + fromEnum r)
