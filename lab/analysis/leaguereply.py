# Do opponents best-answer our recent league-wide mix? For every kick against us, compute the best
# answer to our last N choices against ALL teams, and how often the opponent's real choice equals it
# (compared with how often their choice equals that zone/shot by chance, from their own mix)
# Usage: python3 analysis/leaguereply.py real_run60.txt [N]
import sys, os, collections
S = os.path.dirname(__file__) + '/'
P = [list(map(float, l.split())) for l in open(S + 'payoff.txt') if l[0] in '0123456789']
Z = ['LD','LM','LU','CD','CM','CU','RD','RM','RU']; zi = {z: i for i, z in enumerate(Z)}
si = lambda a, t: (0 if t == 'Placed' else 9) + zi[a]
me = 'Real_Necmispor'
path = sys.argv[1]; N = int(sys.argv[2]) if len(sys.argv) > 2 else 40
L = [l.split() for l in open(path)]
ourShots, ourDives = [], []
kh = collections.defaultdict(lambda: [0, 0, collections.Counter(), []])  # keeper hits, n, their dives, predicted
shh = collections.defaultdict(lambda: [0, 0, collections.Counter(), []])
for f in L:
    if f[4] == me:  # we shoot, their keeper
        t = f[5]
        if len(ourShots) >= 10:
            recent = collections.Counter(ourShots[-N:])
            best = min(range(9), key=lambda z: sum(P[s][z] * c for s, c in recent.items()))
            r = kh[t]; r[0] += Z[best] == f[8]; r[1] += 1; r[3].append(best)
        kh[t][2][zi[f[8]]] += 1
        ourShots.append(si(f[6], f[7]))
    else:  # they shoot, our keeper
        t = f[4]
        if len(ourDives) >= 10:
            recent = collections.Counter(ourDives[-N:])
            best = max(range(18), key=lambda s: sum(P[s][z] * c for z, c in recent.items()))
            r = shh[t]; r[0] += best == si(f[6], f[7]); r[1] += 1; r[3].append(best)
        shh[t][2][si(f[6], f[7])] += 1
        ourDives.append(zi[f[8]])
print(f"{path}, our last {N} league choices. hit = their choice equals the best answer; chance = same rate if they ignored us")
for t in sorted(kh):
    a = kh[t]; b = shh[t]
    ca = sum(a[2][z] for z in a[3]) / sum(a[2].values()) / max(1, len(a[3])) if a[3] else 0
    cb = sum(b[2][s] for s in b[3]) / sum(b[2].values()) / max(1, len(b[3])) if b[3] else 0
    print(f"  {t:20s} keeper hit {a[0]/a[1]:4.0%} chance {ca:4.0%} | shooter hit {b[0]/b[1]:4.0%} chance {cb:4.0%}")
