#!/bin/sh
# Runs the replay for every opponent in parallel and prints one table plus averages
# Usage: [FILE=real_run57.txt] [TOP="team1 team2"] ./replay_all.sh "nash v5 new" [extra replay args]
variants=$1; shift
file=${FILE:-real_run56.txt}
top=${TOP:-"Sweet_Bounza Canolar Catspor Bozova_SK Lightning_Praise"}
bin=$(cabal list-bin replay)
out=${TMPDIR:-/tmp}/replay_all.$$
mkdir -p "$out"
for team in $(cut -d' ' -f5,6 "$file" | tr ' ' '\n' | sort -u | grep -v Real_Necmispor); do
  "$bin" --file "$file" --team "$team" --variants "$variants" "$@" > "$out/$team.txt" &
done
wait
head -1 "$out/Bozova_SK.txt"
for f in "$out"/*.txt; do sed -n 4,5p "$f"; done | sort -k2,2 -k1,1 > "$out/all"
cat "$out/all"
python3 -I - "$out/all" "$top" <<'PY'
import sys
rows=[l.split() for l in open(sys.argv[1])]
top=sys.argv[2].split()
for role in ['shoot','keep']:
    r=[x for x in rows if x[1]==role]
    rt=[x for x in r if x[0] in top]
    avg=[sum(float(x[i]) for x in r)/len(r) for i in range(2,len(r[0]))]
    print(f"{'AVG':20s} {role:5s} "+' '.join(f"{v:9.4f}" for v in avg))
    if rt:
        avgt=[sum(float(x[i]) for x in rt)/len(rt) for i in range(2,len(r[0]))]
        print(f"{'AVG top':20s} {role:5s} "+' '.join(f"{v:9.4f}" for v in avgt))
PY
rm -r "$out"
