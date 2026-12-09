-- | Penalty Shootout League strategy.
--
-- All zones use the SHOOTER's view of the goal:
--     LU CU RU
--     LM CM RM
--     LD CD RD
--
-- The strategy has three layers.
--
--   1. A payoff model. The public physics is re-implemented and the exact
--      goal probability P(goal | shot, keeper zone) is integrated for all
--      18 x 9 pairs. Because the save formula factorises into an x part
--      and a y part, each entry needs only one-dimensional integrals.
--
--   2. A safe baseline: the minimax (Nash) mixed strategies of the
--      zero-sum kick game. Nobody can push our expected result below the
--      game value (about 0.782 goals per kick) while we play them.
--
--   3. Opponent modelling. Several simple "experts" each predict what the
--      current opponent will do next (play a fixed mix, repeat itself,
--      copy our last shot, best-respond to our frequencies, ...). Each
--      expert is scored on everything the opponent did earlier in this
--      league run, against every team. Their predictions are averaged with
--      Bayesian weights, and we lean toward the best reply to that
--      prediction, mixed with the Nash strategy so we stay hard to read.
module Strategy (shoot, keep) where

import Data.List (foldl')
import Penalty.Random
import Penalty.Types

------------------------------------------------------------------------
-- Entry points
------------------------------------------------------------------------

shoot :: State -> Gen -> Shot
shoot = shootWith defaultParams

keep :: State -> Gen -> Zone
keep = keepWith defaultParams

-- | Tunable knobs, kept in one record so experiments can vary them.
data Params = Params
  { pSmoothing   :: Double  -- ^ weight of the uniform mix in every expert
  , pDecay       :: Double  -- ^ per-observation memory factor of the scores
  , pWindow      :: Int     -- ^ how many past observations are scored
  , pTempShoot   :: Double  -- ^ softmax temperature for shot choice
  , pTempKeep    :: Double  -- ^ softmax temperature for keeper choice
  , pNashFloor   :: Double  -- ^ minimum Nash share in the final mix
  , pNashHalf    :: Double  -- ^ evidence at which Nash share is halved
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
  }

------------------------------------------------------------------------
-- 1. Physics and the payoff table
------------------------------------------------------------------------

data Physics = Physics
  { spreadX, spreadY, driftY        :: Double
  , diveCap, diveReach              :: Double
  , stayCap, stayReachX, stayReachY :: Double
  }

physicsOf :: ShotType -> Physics
physicsOf Placed = Physics 0.42 0.29 0.00 0.82 1.30 0.95 1.50 2.20
physicsOf Power  = Physics 0.75 0.45 0.10 0.68 0.95 0.90 1.30 2.00

aimPoint :: Zone -> (Double, Double)
aimPoint z = (colX (column z), rowY (row z))
  where
    colX L = -2.85
    colX C = 0
    colX R = 2.85
    rowY D = 0.30
    rowY M = 1.22
    rowY U = 2.05

halfWidth, crossbar, ballRadius :: Double
halfWidth = 3.66
crossbar = 2.44
ballRadius = 0.11

-- | High balls are harder to save (smoothstep relief above 1.15 m).
heightRelief :: Double -> Double
heightRelief y = 1 - 0.32 * u * u * (3 - 2 * u)
  where u = max 0 (min 1 ((y - 1.15) / (crossbar - 1.15)))

-- | Midpoint grid for a standard normal variable on [-6, 6].
normalGrid :: [(Double, Double)]
normalGrid = [(z, w / total) | (z, w) <- raw]
  where
    n = 1200 :: Int
    h = 12 / fromIntegral n
    raw = [ (z, exp (-(z * z) / 2))
          | i <- [0 .. n - 1], let z = -6 + h * (fromIntegral i + 0.5) ]
    total = sum (map snd raw)

-- | E[f(Z)] for Z ~ N(0,1).
expectNormal :: (Double -> Double) -> Double
expectNormal f = foldl' (\acc (z, w) -> acc + w * f z) 0 normalGrid

indicator :: Bool -> Double
indicator b = if b then 1 else 0

-- | Exact (up to quadrature) probability that a shot beats a keeper zone.
-- The save probability is cap * gx(x) * gy(y) * H(y), so the expectation
-- of on-target * (1 - save) splits into products of 1-D integrals.
goalProbability :: Shot -> Zone -> Double
goalProbability (Shot aim t) keeperZone =
  pOnX * pOnY - cap * saveX * saveY
  where
    p = physicsOf t
    (ax, ay) = aimPoint aim
    (kx, ky) = aimPoint keeperZone
    ballX z = ax + spreadX p * z
    ballY z = max ballRadius (ay + driftY p + spreadY p * z)
    inX x = abs x < halfWidth
    inY y = y < crossbar
    gauss d r = exp (negate ((d / r) * (d / r)))
    (cap, gx, gy)
      | keeperZone == CM =
          (stayCap p, \x -> gauss (x - kx) (stayReachX p), \y -> gauss (y - ky) (stayReachY p))
      | otherwise =
          (diveCap p, \x -> gauss (x - kx) (diveReach p), \y -> gauss (y - ky) (diveReach p))
    pOnX = expectNormal (indicator . inX . ballX)
    pOnY = expectNormal (indicator . inY . ballY)
    saveX = expectNormal (\z -> let x = ballX z in indicator (inX x) * gx x)
    saveY = expectNormal (\z -> let y = ballY z in indicator (inY y) * gy y * heightRelief y)

-- | Rows follow 'allShots', columns follow 'allZones'.
payoffTable :: [[Double]]
payoffTable = [[goalProbability s k | k <- allZones] | s <- allShots]

shotIndex :: Shot -> Int
shotIndex (Shot z t) = fromEnum t * zoneCount + fromEnum z

zoneCount, shotCount :: Int
zoneCount = length allZones
shotCount = length allShots

-- | Expected goals of every shot against a keeper distribution.
shotValues :: Dist -> [Double]
shotValues keeperDist = [dot shotRow keeperDist | shotRow <- payoffTable]

-- | Expected goals conceded for every keeper zone against a shot distribution.
keeperLosses :: Dist -> [Double]
keeperLosses shotDist =
  foldl' (zipWith (+)) (replicate zoneCount 0)
         [map (* ps) shotRow | (ps, shotRow) <- zip shotDist payoffTable]

------------------------------------------------------------------------
-- 2. Distributions and the Nash baseline
------------------------------------------------------------------------

-- | A probability vector over 'allZones' (9) or 'allShots' (18).
type Dist = [Double]

dot :: [Double] -> [Double] -> Double
dot xs ys = sum (zipWith (*) xs ys)

normalise :: Dist -> Dist
normalise xs
  | total > 0 = map (/ total) xs
  | otherwise = uniformDist (length xs)
  where total = sum xs

uniformDist :: Int -> Dist
uniformDist n = replicate n (1 / fromIntegral n)

oneHot :: Int -> Int -> Dist
oneHot n i = [if j == i then 1 else 0 | j <- [0 .. n - 1]]

-- | mixDist a p q = a * p + (1 - a) * q
mixDist :: Double -> Dist -> Dist -> Dist
mixDist a = zipWith (\x y -> a * x + (1 - a) * y)

-- | Uniform over the positions holding the maximum (ties shared).
argmaxDist :: [Double] -> Dist
argmaxDist xs = normalise [if x >= best - 1e-9 then 1 else 0 | x <- xs]
  where best = maximum xs

softmax :: Double -> [Double] -> Dist
softmax temp xs = normalise [exp ((x - best) / temp) | x <- xs]
  where best = maximum xs

-- | Minimax mixes of the kick game, solved offline by linear programming
-- on 'payoffTable' (game value 0.7822 goals per kick).
nashShooter :: Dist
nashShooter = normalise [weightOf s | s <- allShots]
  where
    weightOf (Shot LD Placed) = 0.1947
    weightOf (Shot LU Placed) = 0.1893
    weightOf (Shot RD Placed) = 0.1947
    weightOf (Shot RU Placed) = 0.1893
    weightOf (Shot CD Power)  = 0.2319
    weightOf _                = 0

nashKeeper :: Dist
nashKeeper = normalise (map weightOf allZones)
  where
    weightOf LD = 0.0852
    weightOf LM = 0.2331
    weightOf CM = 0.3634
    weightOf RD = 0.0852
    weightOf RM = 0.2331
    weightOf _  = 0

zoneMarginal :: Dist -> Dist
zoneMarginal shotDist = zipWith (+) placed power
  where (placed, power) = splitAt zoneCount shotDist

mirrorZone :: Zone -> Zone
mirrorZone z = zoneAt (flipCol (column z)) (row z)
  where
    flipCol L = R
    flipCol C = C
    flipCol R = L

mirrorZoneDist :: Dist -> Dist
mirrorZoneDist d = [d !! fromEnum (mirrorZone z) | z <- allZones]

-- | Sample from a distribution over a list of options.
sampleFrom :: [a] -> Dist -> Gen -> a
sampleFrom options dist g = fst (weighted (zip options dist) g)

------------------------------------------------------------------------
-- 3a. Reading the history
------------------------------------------------------------------------

-- | Likelihood of an observed shot under each of the 18 possible shots.
-- When the aim is visible it is exact; when it is hidden we use the
-- scatter model to ask which aims could have produced the ball position.
shotEvidence :: KickRecord -> Maybe Dist
shotEvidence r = case (kind r, aimed r, ballPos r) of
  (Nothing, _, _)           -> Nothing
  (Just t, Just z, _)       -> Just (oneHot shotCount (shotIndex (Shot z t)))
  (Just t, Nothing, Just b) -> Just (normalise [ if st == t then aimDensity t z b else 0
                                               | Shot z st <- allShots ])
  _                         -> Nothing

-- | Density (up to a constant shared by all aims of one shot type) of the
-- ball arriving at (bx, by) when aiming at a zone.
aimDensity :: ShotType -> Zone -> (Double, Double) -> Double
aimDensity t z (bx, by) = densX * densY
  where
    p = physicsOf t
    (ax, ay) = aimPoint z
    meanY = ay + driftY p
    densX = exp (negate (sq ((bx - ax) / spreadX p)) / 2)
    densY
      | by <= ballRadius + 1e-6 = normalCdf ((ballRadius - meanY) / spreadY p)
      | otherwise = exp (negate (sq ((by - meanY) / spreadY p)) / 2) / spreadY p
    sq v = v * v

-- | Standard normal CDF (Abramowitz and Stegun 7.1.26).
normalCdf :: Double -> Double
normalCdf x = if x >= 0 then 1 - tailHalf else tailHalf
  where
    z = abs x / sqrt 2
    t = 1 / (1 + 0.3275911 * z)
    poly = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741
             + t * (-1.453152027 + t * 1.061405429))))
    tailHalf = 0.5 * poly * exp (-(z * z))

-- | One earlier decision of a player: kick number, what was chosen (as a
-- distribution, exact or inferred) and how the kick ended.
data Act = Act
  { actKick   :: Int
  , actDist   :: Dist
  , actResult :: Result
  }

-- | A keeper decision and what the keeper could have known when making it.
data KeeperCtx = KeeperCtx
  { kcKick         :: Int     -- ^ kick number in the match (1..5)
  , kcShooterShots :: [Dist]  -- ^ this shooter's earlier shots at this keeper, newest first
  , kcShooterAll   :: [Dist]  -- ^ the shooter's earlier shots against anyone (see 'leagueView')
  , kcOwnDives     :: [Act]   -- ^ this keeper's earlier dives against anyone, newest first
  }

-- | A shooter decision and what the shooter could have known.
data ShooterCtx = ShooterCtx
  { scKick        :: Int     -- ^ kick number in the match (1..5)
  , scKeeperDives :: [Zone]  -- ^ this keeper's earlier dives against the shooter
  , scKeeperAll   :: [Zone]  -- ^ the keeper's earlier dives against anyone (see 'leagueView')
  , scOwnShots    :: [Act]   -- ^ the shooter's earlier shots against anyone
  }

memory :: Int
memory = 60

zoneHot :: Zone -> Dist
zoneHot z = oneHot zoneCount (fromEnum z)

diveAct :: KickRecord -> Maybe Act
diveAct r = fmap (\d -> Act (atKick r) (zoneHot d) (result r)) (dive r)

shotAct :: KickRecord -> Maybe Act
shotAct r = fmap (\e -> Act (atKick r) e (result r)) (shotEvidence r)

-- | Many bots study their opponent's whole league history, not only the
-- current pairing. For kicks the opponent played against US we can rebuild
-- exactly what our league history looked like at that moment. For kicks
-- against third teams we only see the pairing, which serves as a proxy.
-- @leagueView mine entry@ returns our history older than @entry@ when
-- @entry@ is one of our own kicks (matched by leg, kick and ball position).
leagueView :: [HistoryEntry] -> HistoryEntry -> Maybe [HistoryEntry]
leagueView mine entry = case dropWhile (not . sameKick) mine of
  _ : older -> Just older
  []        -> Nothing
  where
    r = observed entry
    sameKick e = let o = observed e
                  in atLeg o == atLeg r && atKick o == atKick r
                     && ballPos o == ballPos r && fixtureRound e == fixtureRound entry

-- | Replay a keeper's history (newest first) into decisions with contexts.
-- The result is newest first as well. @ourShots@ is our own league history,
-- used for the kicks this keeper faced from us.
keeperEvents :: [HistoryEntry] -> [HistoryEntry] -> [(Dist, KeeperCtx)]
keeperEvents ourShots newestFirst = events
  where
    (_, _, events) = foldl' step ([], [], []) (reverse newestFirst)
    step (byShooter, dives, acc) entry =
      let r = observed entry
          who = against entry
          past = lookupOr [] who byShooter
          leagueAll = maybe past (shotsIn . take memory) (leagueView ourShots entry)
          ctx = KeeperCtx (atKick r) past leagueAll dives
          acc' = maybe acc (\a -> (actDist a, ctx) : acc) (diveAct r)
          byShooter' = case shotEvidence r of
            Just e  -> insertAssoc who (take memory (e : past)) byShooter
            Nothing -> byShooter
          dives' = maybe dives (\a -> take memory (a : dives)) (diveAct r)
       in (byShooter', dives', acc')

-- | Replay a shooter's history (newest first) into decisions with contexts.
shooterEvents :: [HistoryEntry] -> [HistoryEntry] -> [(Dist, ShooterCtx)]
shooterEvents ourFaced newestFirst = events
  where
    (_, _, events) = foldl' step ([], [], []) (reverse newestFirst)
    step (byKeeper, shots, acc) entry =
      let r = observed entry
          who = against entry
          past = lookupOr [] who byKeeper
          leagueAll = maybe past (divesIn . take memory) (leagueView ourFaced entry)
          ctx = ShooterCtx (atKick r) past leagueAll shots
          acc' = maybe acc (\a -> (actDist a, ctx) : acc) (shotAct r)
          byKeeper' = case dive r of
            Just d  -> insertAssoc who (take memory (d : past)) byKeeper
            Nothing -> byKeeper
          shots' = maybe shots (\a -> take memory (a : shots)) (shotAct r)
       in (byKeeper', shots', acc')

shotsIn :: [HistoryEntry] -> [Dist]
shotsIn es = [e | Just e <- map (shotEvidence . observed) es]

divesIn :: [HistoryEntry] -> [Zone]
divesIn es = [d | Just d <- map (dive . observed) es]

lookupOr :: Eq k => v -> k -> [(k, v)] -> v
lookupOr def k = maybe def id . lookup k

insertAssoc :: Eq k => k -> v -> [(k, v)] -> [(k, v)]
insertAssoc k v kvs = (k, v) : filter ((/= k) . fst) kvs

------------------------------------------------------------------------
-- 3b. Experts
------------------------------------------------------------------------

data Expert ctx = Expert
  { expertPrior :: Double
  , expertGuess :: ctx -> Dist
  }

-- | Recency-weighted frequency with a small pseudo-count.
frequency :: Int -> Double -> [Dist] -> Dist
frequency n pseudo xs = weightedSum n pseudo (zip (iterate (* 0.92) 1) xs)

-- | normalise (pseudo + sum of weighted vectors)
weightedSum :: Int -> Double -> [(Double, Dist)] -> Dist
weightedSum n pseudo wxs =
  normalise (foldl' (zipWith (+)) (replicate n pseudo) [map (* w) x | (w, x) <- wxs])

-- | Experts that only look at a player's own habits. They are shared by
-- the keeper and the shooter models. @fallback@ is used without data.
habitExperts :: Int -> Dist -> (ctx -> Int) -> (ctx -> [Act]) -> [Expert ctx]
habitExperts n fallback kickOf actsOf =
  [ Expert 2.0 (\c -> frequency n pseudo (map actDist (actsOf c)))
  , Expert 0.7 (\c -> headOr fallback (map actDist (actsOf c)))
  , Expert 0.7 (\c -> following (actsOf c) (\prev older -> dot (actDist prev) (actDist older)))
  , Expert 0.5 (\c -> following (actsOf c) (\prev older -> sameResult prev older))
  , Expert 0.7 (\c -> weightedSum n pseudo [ (1, actDist a) | a <- actsOf c
                                             , actKick a == kickOf c ])
  ]
  where
    pseudo = 0.3 / fromIntegral n
    -- What did the player do right after situations like the latest one?
    -- Pairs (older, newer) of consecutive decisions are weighted by how
    -- similar the older one is to the most recent decision.
    following acts similarity = case acts of
      prev : _ -> weightedSum n pseudo [ (similarity prev older, actDist newer)
                                       | (older, newer) <- zip (drop 1 acts) acts ]
      []       -> fallback
    sameResult a b = if actResult a == actResult b then 1 else 0

keeperExperts :: [Expert KeeperCtx]
keeperExperts =
  [ Expert 3.0 (const nashKeeper)
  , Expert 1.0 (const (uniformDist zoneCount))
  , Expert 1.0 (\c -> headOr nashKeeper (map zoneMarginal (kcShooterShots c)))
  , Expert 0.5 (\c -> headOr nashKeeper (map (mirrorZoneDist . zoneMarginal) (kcShooterShots c)))
  , Expert 0.7 (\c -> withShots c (zoneMarginal . shooterFreq))
  , Expert 1.0 (\c -> withShots c (argmaxDist . zoneMarginal . shooterFreq))
  , Expert 0.5 (\c -> withShots c (mirrorZoneDist . argmaxDist . zoneMarginal . shooterFreq))
  , Expert 1.0 (\c -> withShots c (argmaxDist . map negate . keeperLosses . shooterFreq))
  , Expert 0.7 (\c -> headOr nashKeeper (map zoneMarginal (kcShooterAll c)))
  , Expert 0.7 (\c -> withAll c (argmaxDist . zoneMarginal . leagueFreq))
  , Expert 0.7 (\c -> withAll c (argmaxDist . map negate . keeperLosses . leagueFreq))
  , Expert 0.7 (\c -> withAll c (softmax 0.03 . map negate . keeperLosses . leagueFreq))
  ] ++ habitExperts zoneCount nashKeeper kcKick kcOwnDives
  where
    shooterFreq c = frequency shotCount 0.05 (kcShooterShots c)
    leagueFreq c = countsOf shotCount (kcShooterAll c)
    withShots c f = if null (kcShooterShots c) then nashKeeper else f c
    withAll c f = if null (kcShooterAll c) then nashKeeper else f c

shooterExperts :: [Expert ShooterCtx]
shooterExperts =
  [ Expert 3.0 (const nashShooter)
  , Expert 1.0 (const (uniformDist shotCount))
  , Expert 0.7 winStayLoseShift
  , Expert 1.0 (\c -> withDives c (argmaxDist . shotValues . keeperFreq))
  , Expert 0.7 (\c -> case scKeeperDives c of
                        d : _ -> argmaxDist (shotValues (zoneHot d))
                        []    -> nashShooter)
  , Expert 0.5 (\c -> case scKeeperDives c of
                        d : _ -> awayFrom d
                        []    -> nashShooter)
  , Expert 0.7 (\c -> withAll c (argmaxDist . shotValues . leagueFreq))
  , Expert 0.7 (\c -> withAll c (softmax 0.03 . shotValues . leagueFreq))
  , Expert 0.5 (\c -> case scKeeperAll c of
                        d : _ -> argmaxDist (shotValues (zoneHot d))
                        []    -> nashShooter)
  ] ++ habitExperts shotCount nashShooter scKick scOwnShots
  where
    keeperFreq c = frequency zoneCount 0.3 (map zoneHot (scKeeperDives c))
    leagueFreq c = countsOf zoneCount (map zoneHot (scKeeperAll c))
    withDives c f = if null (scKeeperDives c) then nashShooter else f c
    withAll c f = if null (scKeeperAll c) then nashShooter else f c
    winStayLoseShift c = case scOwnShots c of
      Act _ s Goal : _ -> s
      Act _ s _ : _    -> normalise (map (\x -> 1 - x) s)
      []               -> nashShooter
    -- Aim anywhere except the zone the keeper dived to last time,
    -- with the shot type split evenly.
    awayFrom d = normalise [if z == d then 0 else 1 | Shot z _ <- allShots]

-- | Plain (undiscounted) frequency with add-one smoothing, the way a
-- simple fictitious-play opponent counts.
countsOf :: Int -> [Dist] -> Dist
countsOf n xs = weightedSum n 1 [(1, x) | x <- xs]

headOr :: a -> [a] -> a
headOr def xs = case xs of
  x : _ -> x
  []    -> def

------------------------------------------------------------------------
-- 3c. Bayesian mixture of experts
------------------------------------------------------------------------

-- | Score every expert on past decisions (newest first) and return the
-- mixed prediction for the current context plus the amount of evidence.
predictWith :: Params -> Int -> [Expert ctx] -> [(Dist, ctx)] -> ctx -> (Dist, Double)
predictWith prm n experts history now = (prediction, evidence)
  where
    recent = take (pWindow prm) history
    discounts = iterate (* pDecay prm) 1
    evidence = sum (zipWith const discounts recent)
    smooth d = mixDist (1 - pSmoothing prm) d (uniformDist n)
    score ex = log (expertPrior ex)
      + sum [ w * log (max 1e-12 (dot obs (smooth (expertGuess ex ctx))))
            | ((obs, ctx), w) <- zip recent discounts ]
    scores = map score experts
    weights = softmax 1 scores
    prediction = normalise (foldl' (zipWith (+)) (replicate n 0)
      [map (* w) (smooth (expertGuess ex now)) | (ex, w) <- zip experts weights])

-- | Share of the Nash mix: high with little evidence, never below the floor.
nashShare :: Params -> Double -> Double
nashShare prm evidence =
  pNashFloor prm + (1 - pNashFloor prm) * pNashHalf prm / (pNashHalf prm + evidence)

------------------------------------------------------------------------
-- 4. Decisions
------------------------------------------------------------------------

-- | Predict the opponent keeper, then favour the shots that beat it.
shootWith :: Params -> State -> Gen -> Shot
shootWith prm st g = sampleFrom allShots policy g
  where
    history = keeperEvents (myAllShots st) (oppAllFaced st)
    now = KeeperCtx
      { kcKick = kick st
      , kcShooterShots = take memory [e | Just e <- map shotEvidence (myShots st)]
      , kcShooterAll = shotsIn (take memory (myAllShots st))
      , kcOwnDives = take memory [a | Just a <- map (diveAct . observed) (oppAllFaced st)]
      }
    (keeperGuess, evidence) = predictWith prm zoneCount keeperExperts history now
    exploit = softmax (pTempShoot prm) (shotValues keeperGuess)
    policy = mixDist (nashShare prm evidence) nashShooter exploit

-- | Predict the opponent shooter, then favour the zones that stop it.
keepWith :: Params -> State -> Gen -> Zone
keepWith prm st g = sampleFrom allZones policy g
  where
    history = shooterEvents (myAllFaced st) (oppAllShots st)
    now = ShooterCtx
      { scKick = kick st
      , scKeeperDives = take memory [d | Just d <- map dive (oppShots st)]
      , scKeeperAll = divesIn (take memory (myAllFaced st))
      , scOwnShots = take memory [a | Just a <- map (shotAct . observed) (oppAllShots st)]
      }
    (shotGuess, evidence) = predictWith prm shotCount shooterExperts history now
    exploit = softmax (pTempKeep prm) (map negate (keeperLosses shotGuess))
    policy = mixDist (nashShare prm evidence) nashKeeper exploit
