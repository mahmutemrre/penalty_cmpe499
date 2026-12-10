# How well each opponent reads us: value of their real choices against ours, compared with
# the value if their choice were independent of ours (same mixes, shuffled pairing)
# Usage: python3 analysis/readus.py real_run60.txt [more files]
import sys, os, collections
S = os.path.dirname(__file__) + '/'
P = [list(map(float, l.split())) for l in open(S + 'payoff.txt') if l[0] in '0123456789']
Z = ['LD','LM','LU','CD','CM','CU','RD','RM','RU']; zi = {z: i for i, z in enumerate(Z)}
si = lambda a, t: (0 if t == 'Placed' else 9) + zi[a]
me = 'Real_Necmispor'
for path in sys.argv[1:]:
    L = [l.split() for l in open(path)]
    print('==', path, '  team: our xG real vs independent (neg = their keeper reads our shots) | xGA real vs independent (pos = their shooter reads our dives)')
    rows = []
    for t in sorted(set(f[5] for f in L if f[4] == me)):
        ours = [(si(f[6], f[7]), zi[f[8]]) for f in L if f[4] == me and f[5] == t]
        theirs = [(si(f[6], f[7]), zi[f[8]]) for f in L if f[4] == t]
        def gap(pairs):
            real = sum(P[s][z] for s, z in pairs) / len(pairs)
            sc = collections.Counter(s for s, _ in pairs); zc = collections.Counter(z for _, z in pairs); n = len(pairs)
            ind = sum(P[s][z] * a * b for s, a in sc.items() for z, b in zc.items()) / n / n
            return real, ind
        a, b = gap(ours); c, d = gap(theirs)
        rows.append((t, a, b, c, d))
    for t, a, b, c, d in sorted(rows, key=lambda r: (r[1] - r[2]) - (r[3] - r[4])):
        print(f"  {t:20s} xG {a:.3f} vs {b:.3f} ({a-b:+.3f}) | xGA {c:.3f} vs {d:.3f} ({c-d:+.3f}) | net {(a-b)-(c-d):+.3f}")
