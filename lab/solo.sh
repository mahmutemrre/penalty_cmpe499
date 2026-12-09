#!/bin/sh
# Each candidate plays alone in the same field (pool + v2) with the same seeds
# Usage: ./solo.sh "cand1 cand2 ..." JOBS SEEDS_PER_JOB [arena args...]
cands=$1; shift
for c in $cands; do
  echo "=== $c"
  ./par.sh "$@" --variants "$c v2" --focus "$c" | awk -v c="$c" '$1==c || $1=="v2" || $1=="soft_fictitious" || $1=="nash"'
done
