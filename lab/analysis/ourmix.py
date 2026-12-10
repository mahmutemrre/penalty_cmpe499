# Our real choice mix per run, and what an opponent best-answering that mix would get
# (shooter: goal rate of their best fixed shot against our dives; keeper: goal rate allowed by their best fixed dive)
import sys, os, collections
S = os.path.dirname(__file__) + '/'
P = [list(map(float, l.split())) for l in open(S + 'payoff.txt') if l[0] in '0123456789']
Z = ['LD','LM','LU','CD','CM','CU','RD','RM','RU']; zi = {z: i for i, z in enumerate(Z)}
SH = [(z, t) for t in ['Placed', 'Power'] for z in Z]
me = 'Real_Necmispor'
for path in sys.argv[1:]:
    L = [l.split() for l in open(path)]
    shots = collections.Counter(Z.index(f[6]) + (9 if f[7] == 'Power' else 0) for f in L if f[4] == me)
    dives = collections.Counter(zi[f[8]] for f in L if f[5] == me)
    ns, nd = sum(shots.values()), sum(dives.values())
    vsDives = max((sum(P[s][z] * c for z, c in dives.items()) / nd, s) for s in range(18))
    vsShots = min((sum(P[s][z] * c for s, c in shots.items()) / ns, z) for z in range(9))
    top = lambda c, n, name: ', '.join(f"{name(k)} {v/n:.0%}" for k, v in c.most_common(6))
    print(f"== {path}")
    print(f"  our dives: {top(dives, nd, lambda k: Z[k])}")
    print(f"  our shots: {top(shots, ns, lambda k: SH[k][0] + ('p' if k >= 9 else ''))}")
    print(f"  best fixed shot against our dives: {SH[vsDives[1]][0]} {SH[vsDives[1]][1]} scores {vsDives[0]:.3f} (Nash value 0.787)")
    print(f"  best fixed dive against our shots: {Z[vsShots[1]]} allows {vsShots[0]:.3f} (Nash value 0.787)")
