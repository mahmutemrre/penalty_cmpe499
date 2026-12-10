# Writes Haskell for realSims60: each team's real mixes against us in run 60, plus the rate at which it
# best-answers our last 40 league choices (hit rate above chance, from leaguereply.py logic), times SCALE
# Usage: python3 analysis/gensims60.py real_run60.txt [SCALE]
import sys, os, collections
S = os.path.dirname(__file__) + '/'
P = [list(map(float, l.split())) for l in open(S + 'payoff.txt') if l[0] in '0123456789']
Z = ['LD','LM','LU','CD','CM','CU','RD','RM','RU']; zi = {z: i for i, z in enumerate(Z)}
SH = [(z, t) for t in ['Placed', 'Power'] for z in Z]
si = lambda a, t: (0 if t == 'Placed' else 9) + zi[a]
me = 'Real_Necmispor'
path = sys.argv[1]; scale = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
L = [l.split() for l in open(path)]
ourShots, ourDives = [], []
kh = collections.defaultdict(lambda: [0, 0, collections.Counter(), []]); sh = collections.defaultdict(lambda: [0, 0, collections.Counter(), []])
for f in L:
    if f[4] == me:
        t = f[5]
        if len(ourShots) >= 10:
            rc = collections.Counter(ourShots[-40:]); best = min(range(9), key=lambda z: sum(P[s][z] * c for s, c in rc.items()))
            kh[t][0] += best == zi[f[8]]; kh[t][1] += 1; kh[t][3].append(best)
        kh[t][2][zi[f[8]]] += 1; ourShots.append(si(f[6], f[7]))
    else:
        t = f[4]
        if len(ourDives) >= 10:
            rc = collections.Counter(ourDives[-40:]); best = max(range(18), key=lambda s: sum(P[s][z] * c for z, c in rc.items()))
            sh[t][0] += best == si(f[6], f[7]); sh[t][1] += 1; sh[t][3].append(best)
        sh[t][2][si(f[6], f[7])] += 1; ourDives.append(zi[f[8]])
def rate(r):
    chance = sum(r[2][x] for x in r[3]) / sum(r[2].values()) / len(r[3])
    return max(0.0, min(0.6, scale * (r[0] / r[1] - chance) / (1 - chance)))
out = []
for t in sorted(kh):
    name = 's60_' + t.lower().replace('-', '').replace('_', '')[:14]
    k, s = kh[t], sh[t]; nk, ns = sum(k[2].values()), sum(s[2].values())
    kmix = ', '.join(f'({Z[z]}, {c/nk:.3f})' for z, c in k[2].most_common())
    smix = ', '.join(f'({"pl" if i < 9 else "pw"} {SH[i][0]}, {c/ns:.3f})' for i, c in s[2].most_common())
    kr, sr = rate(k), rate(s)
    out.append(f'  , sim "{name}" [{f"({kr:.2f}, BestReplyLeague40)" if kr > 0 else ""}] [{kmix}]\n'
               f'        [{f"({sr:.2f}, BestReplyLeagueDives40)" if sr > 0 else ""}]\n        [{smix}]')
out[0] = out[0].replace('  , ', '  [ ', 1)
print('\n'.join(out) + '\n  ]')
