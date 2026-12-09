# Head to head table from arena runs made with --matrix
# Usage: python3 matrix.py DIR TEAM [TEAM ...]   (rows/columns in that order)
import collections
import glob
import sys

folder, teams = sys.argv[1], sys.argv[2:]
tot = collections.defaultdict(lambda: [0, 0, 0])
for path in glob.glob(folder + '/*.txt'):
    for line in open(path):
        f = line.split()
        if f and f[0] == 'pair':
            t = tot[(f[1], f[2])]
            for i in range(3):
                t[i] += int(f[3 + i])
names = teams or sorted({a for a, _ in tot})
print('goal difference per match (row vs column)')
print(' ' * 16 + ''.join(f'{n[:9]:>10s}' for n in names) + '      total pts/m')
for a in names:
    cells = []
    for b in names:
        m, p, d = tot.get((a, b), (0, 0, 0))
        cells.append(f'{d / m:+10.3f}' if m else f'{"-":>10s}')
    m_all = sum(v[0] for (x, _), v in tot.items() if x == a)
    p_all = sum(v[1] for (x, _), v in tot.items() if x == a)
    print(f'{a[:15]:16s}' + ''.join(cells) + f'   {p_all / max(1, m_all):8.3f}')
