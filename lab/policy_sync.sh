#!/bin/sh
# Copies a strategy into gen/ so that shootWith/keepWith return the policy (a Dist) instead of a sample
# Usage: ./policy_sync.sh ../lab/versions/V4_final.hs PolicyV4
src=$1; name=$2
sed -e "s/^module Strategy (shoot, keep) where/module $name where/" \
    -e 's/^shootWith :: Params -> State -> Gen -> Shot/shootWith :: Params -> State -> Gen -> Dist/' \
    -e 's/^keepWith :: Params -> State -> Gen -> Zone/keepWith :: Params -> State -> Gen -> Dist/' \
    -e 's/= sampleFrom allShots policy [a-z]*$/= policy/' \
    -e 's/= sampleFrom allZones policy [a-z]*$/= policy/' \
    -e 's/^shoot :: State -> Gen -> Shot/shoot :: State -> Gen -> Dist/' \
    -e 's/^keep :: State -> Gen -> Zone/keep :: State -> Gen -> Dist/' \
    "$src" > "gen/$name.hs"
