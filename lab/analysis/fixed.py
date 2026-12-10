import sys, collections
S = __import__('os').path.dirname(__file__) + '/'
lines = [l for l in open(S+'payoff.txt') if l[0] in '0123456789']
P = [list(map(float, l.split())) for l in lines]
zones = ['LD','LM','LU','CD','CM','CU','RD','RM','RU']
shots = [(z,t) for t in ['Placed','Power'] for z in zones]
si = {s:i for i,s in enumerate(shots)}; zi = {z:i for i,z in enumerate(zones)}
me = 'Real_Necmispor'
for path in sys.argv[1:]:
    dives = collections.defaultdict(list); shotsAt = collections.defaultdict(list)
    for l in open(path):
        f = l.split()
        if f[4] == me: dives[f[5]].append(f[8])      # we shoot, opponent dives
        else: shotsAt[f[4]].append((f[6], f[7]))      # they shoot at us
    print(path)
    print(f"{'team':20s} {'bestShot':>14s} {'val':>6s} | {'bestZone':>8s} {'conc':>6s}")
    for t in sorted(dives):
        n = len(dives[t]); c = collections.Counter(dives[t])
        vals = [sum(P[i][zi[z]]*k for z,k in c.items())/n for i in range(18)]
        b = max(range(18), key=lambda i: vals[i])
        m = len(shotsAt[t]); cs = collections.Counter(shotsAt[t])
        conc = [sum(P[si[s]][j]*k for s,k in cs.items())/m for j in range(9)]
        bz = min(range(9), key=lambda j: conc[j])
        print(f"{t:20s} {' '.join(shots[b]):>14s} {vals[b]:6.3f} | {zones[bz]:>8s} {conc[bz]:6.3f}")
