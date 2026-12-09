#!/bin/sh
# Runs the arena on several cores (different seeds per job) and merges the tables
# Usage: ./par.sh JOBS SEEDS_PER_JOB [arena args...]
jobs=$1; per=$2; shift 2
bin=$(cabal list-bin arena)
out=$(mktemp -d)
i=0
while [ $i -lt $jobs ]; do
  "$bin" --seeds "$per" --seed $((1 + i * per + ${SEEDBASE:-0})) "$@" > "$out/$i.txt" &
  i=$((i + 1))
done
wait
python3 merge.py "$out"/*.txt
