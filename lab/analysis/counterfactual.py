# Run 60 as it might look after the other teams optimise: with probability RATE each opponent's real
# choice against us is replaced by the best answer to our last 40 league choices (the rule several
# teams leaned on in run 60). Results are redrawn from the payoff table; everything else stays real.
# Usage: python3 analysis/counterfactual.py real_run60.txt OUT RATE [SEED]
import sys, os, random, collections
S = os.path.dirname(__file__) + '/'
P = [list(map(float, l.split())) for l in open(S + 'payoff.txt') if l[0] in '0123456789']
Z = ['LD','LM','LU','CD','CM','CU','RD','RM','RU']; zi = {z: i for i, z in enumerate(Z)}
SH = [(z, t) for t in ['Placed', 'Power'] for z in Z]
si = lambda a, t: (0 if t == 'Placed' else 9) + zi[a]
me = 'Real_Necmispor'
src, out, rate = sys.argv[1], sys.argv[2], float(sys.argv[3])
rng = random.Random(int(sys.argv[4]) if len(sys.argv) > 4 else 1)
ourShots, ourDives, lines = [], [], []
for line in open(src):
    f = line.split()
    if f[4] == me:  # we shoot; their keeper may switch to the best answer to our recent shots
        if len(ourShots) >= 10 and rng.random() < rate:
            rc = collections.Counter(ourShots[-40:])
            f[8] = Z[min(range(9), key=lambda z: sum(P[s][z] * c for s, c in rc.items()))]
            f[13] = 'Goal' if rng.random() < P[si(f[6], f[7])][zi[f[8]]] else 'Saved'
        ourShots.append(si(f[6], f[7]))
    else:  # they shoot; their shooter may switch to the best answer to our recent dives
        if len(ourDives) >= 10 and rng.random() < rate:
            rc = collections.Counter(ourDives[-40:])
            b = max(range(18), key=lambda s: sum(P[s][z] * c for z, c in rc.items()))
            f[6], f[7] = SH[b]
            f[10] = f[6]
            f[13] = 'Goal' if rng.random() < P[b][zi[f[8]]] else 'Saved'
        ourDives.append(zi[f[8]])
    lines.append(' '.join(f))
open(out, 'w').write('\n'.join(lines) + '\n')
