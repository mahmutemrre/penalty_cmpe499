#!/bin/sh
# Like solo.sh but you choose the field and it prints the whole table
# Usage: ./compare.sh "cand1 cand2" "other bots in the field" JOBS SEEDS_PER_JOB [arena args...]
cands=$1; field=$2; shift 2
for c in $cands; do
  echo "=== $c"
  ./par.sh "$@" --variants "$c $field" --focus "$c"
  echo
done
