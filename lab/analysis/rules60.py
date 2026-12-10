# Which generic rules did each opponent follow against us? Hit rate of each rule minus the rate expected
# from the opponent's own mix (chance). Rules use only what every team can see: our league-wide and
# head-to-head history. Usage: python3 analysis/rules60.py real_run60.txt
import sys, os, collections
S = os.path.dirname(__file__) + '/'
P = [list(map(float, l.split())) for l in open(S + 'payoff.txt') if l[0] in '0123456789']
Z = ['LD','LM','LU','CD','CM','CU','RD','RM','RU']; zi = {z: i for i, z in enumerate(Z)}
si = lambda a, t: (0 if t == 'Placed' else 9) + zi[a]
low = {'L': 0, 'C': 4, 'R': 6}
me = 'Real_Necmispor'
L = [l.split() for l in open(sys.argv[1])]
lshots, ldives = [], []                     # our league-wide history
hshots, hdives = collections.defaultdict(list), collections.defaultdict(list)  # per opponent
K = collections.defaultdict(lambda: collections.defaultdict(lambda: [0, 0.0, 0]))
Sh = collections.defaultdict(lambda: collections.defaultdict(lambda: [0, 0.0, 0]))
kmix = collections.defaultdict(collections.Counter); smix = collections.defaultdict(collections.Counter)
for f in L:
    if f[4] == me: kmix[f[5]][zi[f[8]]] += 1
    else: smix[f[4]][si(f[6], f[7])] += 1
br_zone = lambda shots: min(range(9), key=lambda z: sum(P[s][z] for s in shots))
br_shot = lambda dives: max(range(18), key=lambda s: sum(P[s][z] for z in dives))
for f in L:
    if f[4] == me:
        t = f[5]; d = zi[f[8]]; pred = {}
        if lshots:
            pred['copy our last league shot'] = lshots[-1] % 9
            pred['side of our last league shot'] = low[Z[lshots[-1] % 9][0]]
            pred['best vs our last 10 league'] = br_zone(lshots[-10:])
        if hshots[t]:
            pred['copy our last shot vs them'] = hshots[t][-1] % 9
            pred['best vs our shots vs them'] = br_zone(hshots[t])
        n = sum(kmix[t].values())
        for r, z in pred.items():
            a = K[t][r]; a[0] += z == d; a[1] += kmix[t][z] / n; a[2] += 1
        s = si(f[6], f[7]); lshots.append(s); hshots[t].append(s)
    else:
        t = f[4]; s = si(f[6], f[7]); pred = {}
        if ldives:
            pred['best vs our last league dive'] = br_shot(ldives[-1:])
            pred['best vs our last 10 league dives'] = br_shot(ldives[-10:])
        if hdives[t]:
            pred['best vs our last dive vs them'] = br_shot(hdives[t][-1:])
            pred['best vs our dives vs them'] = br_shot(hdives[t])
        n = sum(smix[t].values())
        for r, b in pred.items():
            a = Sh[t][r]; a[0] += b == s; a[1] += smix[t][b] / n; a[2] += 1
        d = zi[f[8]]; ldives.append(d); hdives[t].append(d)
print('Rule hit rate minus chance (percentage points); only rules at least 5 points above chance are shown')
for t in sorted(K):
    out = [f"K:{r} {100*(a[0]-a[1])/a[2]:+.0f}" for r, a in K[t].items() if (a[0]-a[1])/a[2] >= 0.05]
    out += [f"S:{r} {100*(a[0]-a[1])/a[2]:+.0f}" for r, a in Sh[t].items() if (a[0]-a[1])/a[2] >= 0.05]
    print(f"  {t:20s} " + ('; '.join(out) if out else '-'))
