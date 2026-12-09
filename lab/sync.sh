#!/bin/sh
# Copies a strategy into gen/ as a module that exports everything
# Usage: ./sync.sh ../Strategy.hs StrategyLab
src=${1:-../Strategy.hs}; name=${2:-StrategyLab}
sed "s/^module Strategy (shoot, keep) where/module $name where/" "$src" > "gen/$name.hs"
