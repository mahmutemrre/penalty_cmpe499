"""Average the league tables printed by several arena runs."""
import sys, re, collections
pts = collections.defaultdict(list); gd = collections.defaultdict(list); rk = collections.defaultdict(list)
vs = collections.defaultdict(list); header = None
for path in sys.argv[1:]:
    mode = 0
    for line in open(path):
        if line.startswith('team'): mode = 1; continue
        if ' teams, ' in line: header = line.strip(); continue
        if 'vs each opponent' in line: mode = 2; focus = line.split()[0]; continue
        f = line.split()
        if mode == 1 and len(f) == 8:
            pts[f[0]].append(float(f[1])); gd[f[0]].append(float(f[5]) - float(f[6])); rk[f[0]].append(float(f[7]))
        elif mode == 2 and len(f) == 3:
            vs[f[0]].append((float(f[1]), float(f[2])))
mean = lambda xs: sum(xs) / len(xs)
print(header.split(',')[0], f'x {len(sys.argv)-1} runs')
print(f"{'team':22s} {'pts/m':>7s} {'gd/m':>7s} {'rank':>6s}")
for n in sorted(pts, key=lambda n: -mean(pts[n])):
    print(f"{n:22s} {mean(pts[n]):7.3f} {mean(gd[n]):+7.3f} {mean(rk[n]):6.2f}")
if vs:
    print(f"\n{focus} vs:")
    for n in sorted(vs):
        print(f"  {n:22s} {mean([a for a,_ in vs[n]]):6.3f} {mean([b for _,b in vs[n]]):+7.3f}")
