# Mean and standard error per team over the parallel arena jobs
# Usage: python3 stats.py DIR TEAM [TEAM ...]   (DIR = one output file per job)
import math
import sys


def parse(path):
    table, versus, mode = {}, {}, 0
    for line in open(path):
        f = line.split()
        if line.startswith('team'):
            mode = 1
            continue
        if 'vs each opponent' in line:
            mode = 2
            continue
        if mode == 1 and len(f) == 8:
            table[f[0]] = (float(f[1]), float(f[5]) - float(f[6]), float(f[7]))
        elif mode == 2 and len(f) == 3:
            versus[f[0]] = (float(f[1]), float(f[2]))
    return table, versus


def mean_se(xs):
    m = sum(xs) / len(xs)
    if len(xs) < 2:
        return m, float('nan')
    var = sum((x - m) ** 2 for x in xs) / (len(xs) - 1)
    return m, math.sqrt(var / len(xs))


def main():
    folder, teams = sys.argv[1], sys.argv[2:]
    import glob
    runs = [parse(p) for p in sorted(glob.glob(folder + '/*.txt'))]
    print(f'{len(runs)} jobs')
    for t in teams:
        rows = [r[0][t] for r in runs if t in r[0]]
        if not rows:
            continue
        pts, gd, rk = (mean_se([row[i] for row in rows]) for i in range(3))
        print(f'{t:16s} pts/m {pts[0]:.3f} ± {pts[1]:.3f}   gd/m {gd[0]:+.3f} ± {gd[1]:.3f}'
              f'   rank {rk[0]:.2f} ± {rk[1]:.2f}')


if __name__ == '__main__':
    main()
