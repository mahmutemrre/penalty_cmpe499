# Expected points per match from replay_all.sh output (goal rates per opponent and role, 5 kicks each,
# kicks independent, draws allowed). Reads the replay table on stdin; columns after actual and pairXG are variants
# Column names come from the table's header line (the replay prints variants in its own order)
# Usage: FILE=real_run60.txt ./replay_all.sh "nash new" | python3 analysis/exppoints.py "nash new"
import sys
from math import comb
names = ['actual', 'pairXG'] + sys.argv[1].split()
rows = {}
for line in sys.stdin:
    f = line.split()
    if f and f[0] == 'opponent': names = f[2:]; continue  # the replay's own column order
    if len(f) != len(names) + 2 or f[0] in ('AVG', 'opponent'): continue
    rows[(f[0], f[1])] = list(map(float, f[2:]))
def points(p, q, n=5):
    a = [comb(n, k) * p**k * (1-p)**(n-k) for k in range(n+1)]
    b = [comb(n, k) * q**k * (1-q)**(n-k) for k in range(n+1)]
    win = sum(a[i] * b[j] for i in range(n+1) for j in range(n+1) if i > j)
    draw = sum(a[i] * b[i] for i in range(n+1))
    return 3 * win + draw
teams = sorted({t for t, _ in rows})
for skip in ([], ['Bozova_SK']):
    ts = [t for t in teams if t not in skip and (t, 'shoot') in rows and (t, 'keep') in rows]
    out = [sum(points(rows[(t, 'shoot')][i], rows[(t, 'keep')][i]) for t in ts) / len(ts) for i in range(len(names))]
    print(('all teams' if not skip else 'without ' + ','.join(skip)).ljust(20), '  '.join(f'{n} {v:.3f}' for n, v in zip(names, out)))
