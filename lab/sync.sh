#!/bin/sh
# Copy a strategy file into the lab as an importable module that exports
# its internals:  ./sync.sh ../Strategy.hs StrategyLab
src=${1:-../Strategy.hs}; name=${2:-StrategyLab}
sed "s/^module Strategy (shoot, keep) where/module $name where/" "$src" > "gen/$name.hs"
