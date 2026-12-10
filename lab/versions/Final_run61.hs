-- Penalty league strategy, zones are always from the shooter's view:
--   LU CU RU
--   LM CM RM
--   LD CD RD
module Strategy (shoot, keep) where

import Data.List (foldl')
import Data.Maybe (isJust)
import Penalty.Random
import Penalty.Types

shoot :: State -> Gen -> Shot
shoot = shootWith defaultParams

keep :: State -> Gen -> Zone
keep = keepWith defaultParams

data Params = Params
  { pSmoothing   :: Double  -- Uniform mixed into each expert
  , pDecay       :: Double  -- Older observations count less
  , pWindow      :: Int     -- Past observations to score
  , pTempShoot   :: Double  -- Softmax temperature when shooting
  , pTempKeep    :: Double  -- Softmax temperature when keeping
  , pNashFloor   :: Double  -- Minimum nash share
  , pNashHalf    :: Double  -- Nash share is halved at this much evidence
  , pCheckSteps  :: Int     -- Past decisions the check looks at
  , pCheckDecay  :: Double  -- Decay inside the check
  , pCheckVsUs   :: Double  -- Extra weight for decisions made against us
  , pCheckRate   :: Double  -- How fast the check reacts
  , pCheckBias   :: Double  -- Default lean towards exploiting
  , pBalance     :: Double  -- How hard we steer our league-wide mix back to Nash
  , pBalanceSize :: Int     -- Our own recent league choices the balance looks at
  }

defaultParams :: Params
defaultParams = Params
  { pSmoothing = 0.06
  , pDecay = 0.90
  , pWindow = 120
  , pTempShoot = 0.003
  , pTempKeep = 0.003
  , pNashFloor = 0.0
  , pNashHalf = 0.5
  , pCheckSteps = 60
  , pCheckDecay = 0.95
  , pCheckVsUs = 3
  , pCheckRate = 4
  , pCheckBias = -1
  , pBalance = 3
  , pBalanceSize = 40
  }


{-
    Physics Part
-}


data Physics = Physics
  { spreadX, spreadY, driftY        :: Double
  , diveCap, diveReach              :: Double
  , stayCap, stayReachX, stayReachY :: Double
  }

physicsOf :: ShotType -> Physics
physicsOf Placed = Physics 0.42 0.29 0.00 0.82 1.30 0.95 1.50 2.20
physicsOf Power  = Physics 0.75 0.45 0.10 0.68 0.95 0.90 1.30 2.00

aimPoint :: Zone -> (Double, Double)
aimPoint zone = (xOfColumn (column zone), yOfRow (row zone))
  where
    xOfColumn L = -2.85
    xOfColumn C = 0
    xOfColumn R = 2.85
    yOfRow D = 0.30
    yOfRow M = 1.22
    yOfRow U = 2.05

halfWidth, crossbar, ballRadius :: Double
halfWidth = 3.66
crossbar = 2.44
ballRadius = 0.11

-- High balls are harder to save
heightRelief :: Double -> Double
heightRelief height = 1 - 0.32 * scaled * scaled * (3 - 2 * scaled)
  where scaled = max 0 (min 1 ((height - 1.15) / (crossbar - 1.15)))

-- Points and weights of a standard normal, used for the integrals
normalGrid :: [(Double, Double)]
normalGrid = [(point, weight / totalWeight) | (point, weight) <- rawPoints]
  where
    gridSize = 1200 :: Int
    stepSize = 12 / fromIntegral gridSize
    rawPoints = [ (point, exp (-(point * point) / 2))
                | index <- [0 .. gridSize - 1]
                , let point = -6 + stepSize * (fromIntegral index + 0.5) ]
    totalWeight = sum (map snd rawPoints)

-- Average of f(Z) for a standard normal Z
expectNormal :: (Double -> Double) -> Double
expectNormal function =
  foldl' (\runningSum (point, weight) -> runningSum + weight * function point) 0 normalGrid

indicator :: Bool -> Double
indicator condition = if condition then 1 else 0

-- Chance that a shot scores against a keeper zone
-- Save chance = cap * (x part) * (y part) and x, y are independent,
-- so we only need 1D integrals instead of a 2D one
goalProbability :: Shot -> Zone -> Double
goalProbability (Shot aimZone shotType) keeperZone =
  onTargetX * onTargetY - saveCap * saveTermX * saveTermY
  where
    physics = physicsOf shotType
    (aimX, aimY) = aimPoint aimZone
    (keeperX, keeperY) = aimPoint keeperZone
    ballXFor noise = aimX + spreadX physics * noise
    ballYFor noise = max ballRadius (aimY + driftY physics + spreadY physics * noise)
    insidePosts ballX = abs ballX < halfWidth
    underBar ballY = ballY < crossbar
    reachFactor distance reach = exp (negate ((distance / reach) * (distance / reach)))
    -- CM = keeper stays (ellipse), any other zone = dive (circle)
    (saveCap, saveFactorX, saveFactorY)
      | keeperZone == CM =
          ( stayCap physics
          , \ballX -> reachFactor (ballX - keeperX) (stayReachX physics)
          , \ballY -> reachFactor (ballY - keeperY) (stayReachY physics) )
      | otherwise =
          ( diveCap physics
          , \ballX -> reachFactor (ballX - keeperX) (diveReach physics)
          , \ballY -> reachFactor (ballY - keeperY) (diveReach physics) )
    onTargetX = expectNormal (indicator . insidePosts . ballXFor)
    onTargetY = expectNormal (indicator . underBar . ballYFor)
    saveTermX = expectNormal (\noise -> let ballX = ballXFor noise
                                        in indicator (insidePosts ballX) * saveFactorX ballX)
    saveTermY = expectNormal (\noise -> let ballY = ballYFor noise
                                        in indicator (underBar ballY) * saveFactorY ballY * heightRelief ballY)

-- Rows = allShots, columns = allZones
payoffTable :: [[Double]]
payoffTable = [[goalProbability shot keeperZone | keeperZone <- allZones] | shot <- allShots]

shotIndex :: Shot -> Int
shotIndex (Shot zone shotType) = fromEnum shotType * zoneCount + fromEnum zone

zoneCount, shotCount :: Int
zoneCount = length allZones
shotCount = length allShots

-- Expected goals of each shot against a keeper distribution
shotValues :: Dist -> [Double]
shotValues keeperDist = [dot shotRow keeperDist | shotRow <- payoffTable]

-- Expected goals conceded in each zone against a shot distribution
keeperLosses :: Dist -> [Double]
keeperLosses shotDist =
  foldl' (zipWith (+)) (replicate zoneCount 0)
         [map (* shotProb) shotRow | (shotProb, shotRow) <- zip shotDist payoffTable]


{-
    Distributions And Nash Part
-}


-- Probabilities over the 9 zones or the 18 shots
type Dist = [Double]

dot :: [Double] -> [Double] -> Double
dot xs ys = sum (zipWith (*) xs ys)

normalise :: Dist -> Dist
normalise values
  | total > 0 = map (/ total) values
  | otherwise = uniformDist (length values)
  where total = sum values

uniformDist :: Int -> Dist
uniformDist size = replicate size (1 / fromIntegral size)

oneHot :: Int -> Int -> Dist
oneHot size hotIndex = [if position == hotIndex then 1 else 0 | position <- [0 .. size - 1]]

-- weight * first + (1 - weight) * second
mixDist :: Double -> Dist -> Dist -> Dist
mixDist weight = zipWith (\fromFirst fromSecond -> weight * fromFirst + (1 - weight) * fromSecond)

-- Ties share the weight
argmaxDist :: [Double] -> Dist
argmaxDist scores = normalise [if score >= bestScore - 1e-9 then 1 else 0 | score <- scores]
  where bestScore = maximum scores

softmax :: Double -> [Double] -> Dist
softmax temperature scores = normalise [exp ((score - bestScore) / temperature) | score <- scores]
  where bestScore = maximum scores

nashShooter :: Dist
nashShooter = normalise [weightOf shot | shot <- allShots]
  where
    weightOf (Shot LD Placed) = 0.1937
    weightOf (Shot LU Placed) = 0.1897
    weightOf (Shot RD Placed) = 0.1937
    weightOf (Shot RU Placed) = 0.1897
    weightOf (Shot CD Power)  = 0.2333
    weightOf _                = 0

nashKeeper :: Dist
nashKeeper = normalise (map weightOf allZones)
  where
    weightOf LD = 0.1035
    weightOf LM = 0.2187
    weightOf CM = 0.3557
    weightOf RD = 0.1035
    weightOf RM = 0.2187
    weightOf _  = 0

-- Placed + power, gives a distribution over zones
zoneMarginal :: Dist -> Dist
zoneMarginal shotDist = zipWith (+) placedPart powerPart
  where (placedPart, powerPart) = splitAt zoneCount shotDist

mirrorZone :: Zone -> Zone
mirrorZone zone = zoneAt (flipColumn (column zone)) (row zone)
  where
    flipColumn L = R
    flipColumn C = C
    flipColumn R = L

mirrorZoneDist :: Dist -> Dist
mirrorZoneDist zoneDist = [zoneDist !! fromEnum (mirrorZone zone) | zone <- allZones]

sampleFrom :: [a] -> Dist -> Gen -> a
sampleFrom options dist generator = fst (weighted (zip options dist) generator)


{-
    Reading The History Part
-}


-- Which shot it was; if the aim is hidden we guess from the ball position
shotEvidence :: KickRecord -> Maybe Dist
shotEvidence record = case (kind record, aimed record, ballPos record) of
  (Nothing, _, _) -> Nothing
  (Just shotType, Just zone, _) -> Just (oneHot shotCount (shotIndex (Shot zone shotType)))
  (Just shotType, Nothing, Just ballPosition) ->
    Just (normalise [ if candidateType == shotType then aimDensity shotType candidateZone ballPosition else 0
                    | Shot candidateZone candidateType <- allShots ])
  _ -> Nothing

-- How likely the ball lands at (ballX, ballY) when aiming at the zone, not normalised
aimDensity :: ShotType -> Zone -> (Double, Double) -> Double
aimDensity shotType zone (ballX, ballY) = densityX * densityY
  where
    physics = physicsOf shotType
    (aimX, aimY) = aimPoint zone
    meanY = aimY + driftY physics
    densityX = exp (negate (square ((ballX - aimX) / spreadX physics)) / 2)
    -- Low balls are clamped to 0.11 so we need the cdf there
    densityY
      | ballY <= ballRadius + 1e-6 = normalCdf ((ballRadius - meanY) / spreadY physics)
      | otherwise = exp (negate (square ((ballY - meanY) / spreadY physics)) / 2) / spreadY physics
    square value = value * value

-- Abramowitz-Stegun approximation
normalCdf :: Double -> Double
normalCdf x = if x >= 0 then 1 - tailProb else tailProb
  where
    scaledX = abs x / sqrt 2
    rationalTerm = 1 / (1 + 0.3275911 * scaledX)
    polynomial = rationalTerm * (0.254829592 + rationalTerm * (-0.284496736 + rationalTerm * (1.421413741
                   + rationalTerm * (-1.453152027 + rationalTerm * 1.061405429))))
    tailProb = 0.5 * polynomial * exp (-(scaledX * scaledX))

data Act = Act
  { actKick   :: Int
  , actDist   :: Dist
  , actResult :: Result
  }

-- What a keeper knew when it chose a zone
data KeeperCtx = KeeperCtx
  { kcKick         :: Int
  , kcShooterShots :: [Dist]  -- That shooter's shots at this keeper
  , kcShooterAll   :: [Dist]  -- That shooter's shots against everyone
  , kcOwnDives     :: [Act]
  , kcReactions    :: [(Dist, Dist)]  -- (That shooter's shot zone, the dive right after it)
  , kcVsUs         :: Bool
  }

-- What a shooter knew when it chose a shot
data ShooterCtx = ShooterCtx
  { scKick        :: Int
  , scKeeperDives :: [Zone]  -- That keeper's dives against this shooter
  , scKeeperAll   :: [Zone]  -- That keeper's dives against everyone
  , scOwnShots    :: [Act]
  , scReactions   :: [(Dist, Dist)]  -- (That keeper's dive, the shot right after it)
  , scVsUs        :: Bool
  }

historyLimit :: Int
historyLimit = 60

zoneHot :: Zone -> Dist
zoneHot zone = oneHot zoneCount (fromEnum zone)

diveAct :: KickRecord -> Maybe Act
diveAct record = fmap (\divedZone -> Act (atKick record) (zoneHot divedZone) (result record)) (dive record)

shotAct :: KickRecord -> Maybe Act
shotAct record = fmap (\evidence -> Act (atKick record) evidence (result record)) (shotEvidence record)

-- If the kick was against us, return our history from before that kick
leagueView :: [HistoryEntry] -> HistoryEntry -> Maybe [HistoryEntry]
leagueView ourHistory entry = case dropWhile (not . sameKick) ourHistory of
  _ : olderEntries -> Just olderEntries
  []               -> Nothing
  where
    record = observed entry
    sameKick candidate =
      let candidateRecord = observed candidate
       in atLeg candidateRecord == atLeg record && atKick candidateRecord == atKick record
          && ballPos candidateRecord == ballPos record
          && fixtureRound candidate == fixtureRound entry

-- Walk the keeper's history from oldest to newest and save what it knew at each dive
keeperEvents :: [HistoryEntry] -> [HistoryEntry] -> [(Dist, KeeperCtx)]
keeperEvents ourShots keeperHistory = events
  where
    (_, _, _, events) = foldl' step ([], [], [], []) (reverse keeperHistory)
    step (shotsByShooter, reactionsByShooter, ownDives, collected) entry =
      let record = observed entry
          shooterId = against entry
          shooterPast = lookupOr [] shooterId shotsByShooter
          reactionsPast = lookupOr [] shooterId reactionsByShooter
          ourHistoryThen = leagueView ourShots entry
          shooterLeagueShots = maybe shooterPast (shotsIn . take historyLimit) ourHistoryThen  -- Third teams: use the pairing instead
          context = KeeperCtx (atKick record) shooterPast shooterLeagueShots ownDives reactionsPast (isJust ourHistoryThen)
          collected' = maybe collected (\act -> (actDist act, context) : collected) (diveAct record)
          shotsByShooter' = case shotEvidence record of
            Just evidence -> insertAssoc shooterId (take historyLimit (evidence : shooterPast)) shotsByShooter
            Nothing       -> shotsByShooter
          reactionsByShooter' = case (shooterPast, dive record) of
            (previousShot : _, Just divedZone) ->
              insertAssoc shooterId (take historyLimit ((zoneMarginal previousShot, zoneHot divedZone) : reactionsPast))
                          reactionsByShooter
            _ -> reactionsByShooter
          ownDives' = maybe ownDives (\act -> take historyLimit (act : ownDives)) (diveAct record)
       in (shotsByShooter', reactionsByShooter', ownDives', collected')

-- Same as keeperEvents but for shots
shooterEvents :: [HistoryEntry] -> [HistoryEntry] -> [(Dist, ShooterCtx)]
shooterEvents ourFaced shooterHistory = events
  where
    (_, _, _, events) = foldl' step ([], [], [], []) (reverse shooterHistory)
    step (divesByKeeper, reactionsByKeeper, ownShots, collected) entry =
      let record = observed entry
          keeperId = against entry
          keeperPast = lookupOr [] keeperId divesByKeeper
          reactionsPast = lookupOr [] keeperId reactionsByKeeper
          ourHistoryThen = leagueView ourFaced entry
          keeperLeagueDives = maybe keeperPast (divesIn . take historyLimit) ourHistoryThen
          context = ShooterCtx (atKick record) keeperPast keeperLeagueDives ownShots reactionsPast (isJust ourHistoryThen)
          collected' = maybe collected (\act -> (actDist act, context) : collected) (shotAct record)
          divesByKeeper' = case dive record of
            Just divedZone -> insertAssoc keeperId (take historyLimit (divedZone : keeperPast)) divesByKeeper
            Nothing        -> divesByKeeper
          reactionsByKeeper' = case (keeperPast, shotEvidence record) of
            (previousDive : _, Just evidence) ->
              insertAssoc keeperId (take historyLimit ((zoneHot previousDive, evidence) : reactionsPast)) reactionsByKeeper
            _ -> reactionsByKeeper
          ownShots' = maybe ownShots (\act -> take historyLimit (act : ownShots)) (shotAct record)
       in (divesByKeeper', reactionsByKeeper', ownShots', collected')

-- Same reactions as in keeperEvents, for the kick we are about to take
keeperReactions :: [KickRecord] -> [(Dist, Dist)]
keeperReactions records =
  take historyLimit [ (zoneMarginal previousShot, zoneHot divedZone)
                    | (record, olderRecord) <- zip records (drop 1 records)
                    , Just previousShot <- [shotEvidence olderRecord]
                    , Just divedZone <- [dive record] ]

-- Same reactions as in shooterEvents, for the kick we are about to face
shooterReactions :: [KickRecord] -> [(Dist, Dist)]
shooterReactions records =
  take historyLimit [ (zoneHot previousDive, evidence)
                    | (record, olderRecord) <- zip records (drop 1 records)
                    , Just previousDive <- [dive olderRecord]
                    , Just evidence <- [shotEvidence record] ]

shotsIn :: [HistoryEntry] -> [Dist]
shotsIn entries = [evidence | Just evidence <- map (shotEvidence . observed) entries]

divesIn :: [HistoryEntry] -> [Zone]
divesIn entries = [divedZone | Just divedZone <- map (dive . observed) entries]

lookupOr :: Eq k => v -> k -> [(k, v)] -> v
lookupOr defaultValue key = maybe defaultValue id . lookup key

insertAssoc :: Eq k => k -> v -> [(k, v)] -> [(k, v)]
insertAssoc key value pairs = (key, value) : filter ((/= key) . fst) pairs


{-
    Experts Part
-}


data Expert ctx = Expert
  { expertPrior :: Double
  , expertGuess :: ctx -> Dist
  }

-- Recent choices count more
frequency :: Int -> Double -> [Dist] -> Dist
frequency size pseudoCount choices = weightedSum size pseudoCount (zip (iterate (* 0.92) 1) choices)

weightedSum :: Int -> Double -> [(Double, Dist)] -> Dist
weightedSum size pseudoCount weightedVectors =
  normalise (foldl' (zipWith (+)) (replicate size pseudoCount)
                    [map (* weight) vector | (weight, vector) <- weightedVectors])

-- Experts that only look at the player's own past choices
habitExperts :: Int -> Dist -> (ctx -> Int) -> (ctx -> [Act]) -> [Expert ctx]
habitExperts size fallback kickOf actsOf =
  [ Expert 2.0 (\ctx -> frequency size pseudoCount (map actDist (actsOf ctx)))
  , Expert 1.0 (\ctx -> weightedSum size pseudoCount [(1, actDist act) | act <- actsOf ctx])  -- Long memory
  , Expert 0.7 (\ctx -> headOr fallback (map actDist (actsOf ctx)))  -- Repeats last choice
  , Expert 0.7 (\ctx -> following (actsOf ctx) (\lastAct olderAct -> dot (actDist lastAct) (actDist olderAct)))
  , Expert 0.5 (\ctx -> following (actsOf ctx) sameResult)
  , Expert 0.7 (\ctx -> weightedSum size pseudoCount [ (1, actDist act) | act <- actsOf ctx
                                                     , actKick act == kickOf ctx ])  -- Same kick number
  ]
  where
    pseudoCount = 0.3 / fromIntegral size
    -- What it usually did after a move similar to its last one
    following acts similarity = case acts of
      lastAct : _ -> weightedSum size pseudoCount [ (similarity lastAct olderAct, actDist newerAct)
                                                  | (olderAct, newerAct) <- zip (drop 1 acts) acts ]
      []          -> fallback
    sameResult firstAct secondAct = if actResult firstAct == actResult secondAct then 1 else 0

-- What it did before right after a kick like our last one
reactionGuess :: Int -> Dist -> (Dist -> Dist -> Double) -> Maybe Dist -> [(Dist, Dist)] -> Dist
reactionGuess size fallback similarity latestKick reactions = case latestKick of
  Just lastKick -> weightedSum size (0.3 / fromIntegral size)
                     [ (recency * similarity lastKick earlierKick, response)
                     | (recency, (earlierKick, response)) <- zip (iterate (* 0.97) 1) reactions ]
  Nothing -> fallback

-- How much of a zone distribution is on the left, centre or right
columnShare :: Dist -> Column -> Double
columnShare zoneDist wanted = sum [prob | (zone, prob) <- zip allZones zoneDist, column zone == wanted]

sameSide :: Dist -> Dist -> Double
sameSide first second = sum [columnShare first side * columnShare second side | side <- [L, C, R]]

-- Dives low on the side of our last shot, or stays if it was central
sideEcho :: Dist -> Dist
sideEcho zoneDist = map weightOf allZones
  where
    weightOf LD = columnShare zoneDist L
    weightOf CM = columnShare zoneDist C
    weightOf RD = columnShare zoneDist R
    weightOf _  = 0

shotHot :: Shot -> Dist
shotHot shot = oneHot shotCount (shotIndex shot)

-- Guesses for the opponent keeper
keeperExperts :: [Expert KeeperCtx]
keeperExperts =
  [ Expert 3.0 (const nashKeeper)
  , Expert 1.0 (\ctx -> headOr nashKeeper (map zoneMarginal (kcShooterShots ctx)))  -- Dives to our last shot
  , Expert 0.5 (\ctx -> headOr nashKeeper (map (mirrorZoneDist . zoneMarginal) (kcShooterShots ctx)))
  , Expert 0.7 (\ctx -> withShots ctx (zoneMarginal . shooterFreq))
  , Expert 1.0 (\ctx -> withShots ctx (argmaxDist . zoneMarginal . shooterFreq))
  , Expert 0.5 (\ctx -> withShots ctx (mirrorZoneDist . argmaxDist . zoneMarginal . shooterFreq))
  , Expert 1.0 (\ctx -> withShots ctx (argmaxDist . map negate . keeperLosses . shooterFreq))
  , Expert 0.7 (\ctx -> headOr nashKeeper (map zoneMarginal (kcShooterAll ctx)))
  , Expert 0.7 (\ctx -> withAll ctx (argmaxDist . zoneMarginal . leagueFreq))
  , Expert 0.7 (\ctx -> withAll ctx (argmaxDist . map negate . keeperLosses . leagueFreq))
  , Expert 0.7 (\ctx -> withAll ctx (softmax 0.03 . map negate . keeperLosses . leagueFreq))
  , Expert 0.7 (\ctx -> headOr nashKeeper (map (sideEcho . zoneMarginal) (kcShooterShots ctx)))
  , Expert 0.7 (\ctx -> reactionGuess zoneCount nashKeeper dot (lastShotZone ctx) (kcReactions ctx))
  , Expert 0.7 (\ctx -> reactionGuess zoneCount nashKeeper sameSide (lastShotZone ctx) (kcReactions ctx))
  , Expert 0.7 (\ctx -> withShots ctx (argmaxDist . zoneMarginal . countsOf shotCount . kcShooterShots))
  , Expert 0.5 (\ctx -> withAll ctx (argmaxDist . zoneMarginal . countsOf shotCount . take 10 . kcShooterAll))
  , Expert 0.5 (\ctx -> withAll ctx (argmaxDist . map negate . keeperLosses . recentShare 40 . kcShooterAll))
  , Expert 0.5 (\ctx -> withAll ctx (argmaxDist . map negate . keeperLosses . recentShare 20 . kcShooterAll))
  ] ++ habitExperts zoneCount nashKeeper kcKick kcOwnDives
  where
    lastShotZone ctx = fmap zoneMarginal (headMaybe (kcShooterShots ctx))
    shooterFreq ctx = frequency shotCount 0.05 (kcShooterShots ctx)
    leagueFreq ctx = countsOf shotCount (kcShooterAll ctx)
    withShots ctx guess = if null (kcShooterShots ctx) then nashKeeper else guess ctx
    withAll ctx guess = if null (kcShooterAll ctx) then nashKeeper else guess ctx

-- Guesses for the opponent shooter
shooterExperts :: [Expert ShooterCtx]
shooterExperts =
  [ Expert 3.0 (const nashShooter)
  , Expert 0.7 winStayLoseShift
  , Expert 1.0 (\ctx -> withDives ctx (argmaxDist . shotValues . keeperFreq))
  , Expert 0.7 (\ctx -> case scKeeperDives ctx of
                          lastDive : _ -> argmaxDist (shotValues (zoneHot lastDive))
                          []           -> nashShooter)
  , Expert 0.5 (\ctx -> case scKeeperDives ctx of
                          lastDive : _ -> awayFrom lastDive
                          []           -> nashShooter)
  , Expert 0.7 (\ctx -> withAll ctx (argmaxDist . shotValues . leagueFreq))
  , Expert 0.7 (\ctx -> withAll ctx (softmax 0.03 . shotValues . leagueFreq))
  , Expert 0.5 (\ctx -> case scKeeperAll ctx of
                          lastDive : _ -> argmaxDist (shotValues (zoneHot lastDive))
                          []           -> nashShooter)
  , Expert 0.7 (\ctx -> reactionGuess shotCount nashShooter dot (lastDiveZone ctx) (scReactions ctx))
  , Expert 0.7 (\ctx -> reactionGuess shotCount nashShooter sameSide (lastDiveZone ctx) (scReactions ctx))
  , Expert 0.7 (\ctx -> case scKeeperDives ctx of
                          lastDive : _ -> awaySide lastDive
                          []           -> nashShooter)
  , Expert 0.7 (\ctx -> withAll ctx (quietCorner . take 10 . scKeeperAll))
  , Expert 0.5 (\ctx -> withAll ctx (argmaxDist . shotValues . recentShare 40 . map zoneHot . scKeeperAll))
  , Expert 0.5 (\ctx -> withAll ctx (argmaxDist . shotValues . recentShare 20 . map zoneHot . scKeeperAll))
  ] ++ habitExperts shotCount nashShooter scKick scOwnShots
  where
    lastDiveZone ctx = fmap zoneHot (headMaybe (scKeeperDives ctx))
    -- Placed shot into the low corner away from the keeper's last dive
    awaySide lastDive = case column lastDive of
      L -> shotHot (Shot RD Placed)
      R -> shotHot (Shot LD Placed)
      C -> normalise (zipWith (+) (shotHot (Shot LD Placed)) (shotHot (Shot RD Placed)))
    -- Placed shot into the low corner the keeper went to least lately
    quietCorner recentDives = argmaxDist (map cornerScore allShots)
      where
        timesDived zone = fromIntegral (length (filter (== zone) recentDives))
        cornerScore (Shot LD Placed) = negate (timesDived LD)
        cornerScore (Shot RD Placed) = negate (timesDived RD)
        cornerScore _                = -1000
    keeperFreq ctx = frequency zoneCount 0.3 (map zoneHot (scKeeperDives ctx))
    leagueFreq ctx = countsOf zoneCount (map zoneHot (scKeeperAll ctx))
    withDives ctx guess = if null (scKeeperDives ctx) then nashShooter else guess ctx
    withAll ctx guess = if null (scKeeperAll ctx) then nashShooter else guess ctx
    winStayLoseShift ctx = case scOwnShots ctx of
      Act _ lastShot Goal : _ -> lastShot
      Act _ lastShot _ : _    -> normalise (map (\prob -> 1 - prob) lastShot)
      []                      -> nashShooter
    awayFrom avoidedZone = normalise [if zone == avoidedZone then 0 else 1 | Shot zone _ <- allShots]

-- Plain share of each option in our last few choices
recentShare :: Int -> [Dist] -> Dist
recentShare size = normalise . foldr1 (zipWith (+)) . take size

-- Plain counts with +1 smoothing
countsOf :: Int -> [Dist] -> Dist
countsOf size choices = weightedSum size 1 [(1, choice) | choice <- choices]

headMaybe :: [a] -> Maybe a
headMaybe list = case list of
  first : _ -> Just first
  []        -> Nothing

headOr :: a -> [a] -> a
headOr defaultValue list = case list of
  first : _ -> first
  []        -> defaultValue


{-
    Mixing The Experts Part
-}


data Forecast = Forecast
  { fcPrediction :: Dist
  , fcEvidence   :: Double
  }

-- Bayes-weighted mix of the experts, now and right before each past decision
forecastWith :: Params -> Int -> [Expert ctx] -> [(Dist, ctx)] -> ctx
             -> (Forecast, [(Dist, ctx, Forecast)])
forecastWith params actionCount experts history currentCtx = (currentForecast, pastForecasts)
  where
    recent = take (pWindow params) history
    smooth dist = mixDist (1 - pSmoothing params) dist (uniformDist actionCount)
    guessesFor ctx = [smooth (expertGuess expert ctx) | expert <- experts]
    logPriors = map (log . expertPrior) experts
    pastGuesses = map (guessesFor . snd) recent
    logLikelihoods = [ [log (max 1e-12 (dot opponentAction guess)) | guess <- guesses]
                     | ((opponentAction, _), guesses) <- zip recent pastGuesses ]
    -- Element k = scores from decisions k and older, so k+1 is what we knew before k
    accumulate newLogLiks (scores, evidence) =
      ( zipWith (\logLik score -> logLik + pDecay params * score) newLogLiks scores
      , 1 + pDecay params * evidence )
    summaries = scanr accumulate (map (const 0) experts, 0) logLikelihoods
    forecastFrom guesses (scores, evidence) =
      Forecast (mixture (softmax 1 (zipWith (+) logPriors scores)) guesses) evidence
    mixture expertWeights guesses = normalise (foldl' (zipWith (+)) (replicate actionCount 0)
      [map (* weight) guess | (weight, guess) <- zip expertWeights guesses])
    currentForecast = forecastFrom (guessesFor currentCtx) (headOr (map (const 0) experts, 0) summaries)
    pastForecasts = [ (opponentAction, ctx, forecastFrom guesses summary)
                    | ((opponentAction, ctx), guesses, summary) <- zip3 recent pastGuesses (drop 1 summaries) ]

-- More nash when we have little data
nashShare :: Params -> Double -> Double
nashShare params evidence =
  pNashFloor params + (1 - pNashFloor params) * pNashHalf params / (pNashHalf params + evidence)


{-
    Decisions Part
-}


-- Exploit = best reply to the forecast. We replay the opponent's recent decisions and
-- check whether exploit would have beaten nash on them; the more it would have,
-- the more we exploit now
decide :: Params -> Double -> Dist -> (Dist -> [Double]) -> (ctx -> Bool)
       -> (Forecast, [(Dist, ctx, Forecast)]) -> Dist
decide params temperature nashDist payoffs wasVsUs (currentForecast, pastForecasts) =
  mixDist exploitShare (exploitPolicy currentForecast) nashDist
  where
    -- Options outside the Nash mix lose against near-Nash play, so the best reply uses only the others
    exploitPolicy forecast = mixDist (nashShare params (fcEvidence forecast)) nashDist
                                     (normalise (zipWith (\nashWeight prob -> if nashWeight > 0 then prob else 0) nashDist
                                                (softmax temperature (payoffs (fcPrediction forecast)))))
    expectedPayoff policy opponentAction = dot policy (payoffs opponentAction)  -- Expected value from the table, no luck involved
    stepWeight ctx weight = if wasVsUs ctx then weight * pCheckVsUs params else weight
    advantage = sum [ stepWeight ctx weight * ( expectedPayoff (exploitPolicy forecast) opponentAction
                                              - expectedPayoff nashDist opponentAction )
                    | ((opponentAction, ctx, forecast), weight) <- zip (take (pCheckSteps params) pastForecasts)
                                                                       (iterate (* pCheckDecay params) 1) ]
    exploitShare = logistic (pCheckBias params + pCheckRate params * advantage)

-- Clamped so it never returns NaN
logistic :: Double -> Double
logistic x
  | isNaN x   = 0
  | otherwise = 1 / (1 + exp (negate (max (-50) (min 50 x))))

-- Options we used more than Nash recently get less weight, ones we used less get more
balance :: Params -> Dist -> [Dist] -> Dist -> Dist
balance params nashDist recentChoices policy
  | pBalance params <= 0 || length recentChoices < 10 = policy
  | otherwise = normalise (zipWith3 tilt nashDist recentMix policy)
  where
    recentMix = map (/ fromIntegral (length recentChoices)) (foldr1 (zipWith (+)) recentChoices)
    tilt target used prob = prob * ((target + 0.02) / (used + 0.02)) ** pBalance params

shootWith :: Params -> State -> Gen -> Shot
shootWith params state = sampleFrom allShots (shootPolicy params state)

keepWith :: Params -> State -> Gen -> Zone
keepWith params state = sampleFrom allZones (keepPolicy params state)

-- The opponent is judged only on its kicks against us. In the real league its kicks
-- against other teams made our forecasts worse, not better
headToHead :: State -> [KickRecord] -> [HistoryEntry] -> [HistoryEntry]
headToHead state pairing entries =
  [entry | entry <- entries, against entry == opponent state || observed entry `elem` pairing]

shootPolicy :: Params -> State -> Dist
shootPolicy params state =
  balance params nashShooter (shotsIn (take (pBalanceSize params) (myAllShots state))) $
  decide params (pTempShoot params) nashShooter shotValues kcVsUs
         (forecastWith params zoneCount keeperExperts keeperHistory currentCtx)
  where
    ourShotsAtThem = headToHead state (myShots state) (myAllShots state)
    keeperHistory = keeperEvents (myAllShots state) ourShotsAtThem
    currentCtx = KeeperCtx
      { kcKick = kick state
      , kcShooterShots = take historyLimit [evidence | Just evidence <- map shotEvidence (myShots state)]
      , kcShooterAll = shotsIn (take historyLimit (myAllShots state))
      , kcOwnDives = take historyLimit [act | Just act <- map (diveAct . observed) ourShotsAtThem]
      , kcReactions = keeperReactions (myShots state)
      , kcVsUs = True
      }

keepPolicy :: Params -> State -> Dist
keepPolicy params state =
  balance params nashKeeper (map zoneHot (divesIn (take (pBalanceSize params) (myAllFaced state)))) $
  decide params (pTempKeep params) nashKeeper (map negate . keeperLosses) scVsUs
         (forecastWith params shotCount shooterExperts shooterHistory currentCtx)
  where
    theirShotsAtUs = headToHead state (oppShots state) (myAllFaced state)
    shooterHistory = shooterEvents (myAllFaced state) theirShotsAtUs
    currentCtx = ShooterCtx
      { scKick = kick state
      , scKeeperDives = take historyLimit [divedZone | Just divedZone <- map dive (oppShots state)]
      , scKeeperAll = divesIn (take historyLimit (myAllFaced state))
      , scOwnShots = take historyLimit [act | Just act <- map (shotAct . observed) theirShotsAtUs]
      , scReactions = shooterReactions (oppShots state)
      , scVsUs = True
      }
