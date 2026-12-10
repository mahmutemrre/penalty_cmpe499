# Real per-run stats from replay text files: record, goals, expected goals, CM share, repeat rate, per-opponent
import sys, collections
S=__import__('os').path.dirname(__file__)+'/'
P=[list(map(float,l.split())) for l in open(S+'payoff.txt') if l[0] in '0123456789']
Z=['LD','LM','LU','CD','CM','CU','RD','RM','RU']; zi={z:i for i,z in enumerate(Z)}
si=lambda a,t: (0 if t=='Placed' else 9)+zi[a]
me='Real_Necmispor'
def pts(a,b): return 3 if a>b else (1 if a==b else 0)
for path in sys.argv[1:]:
    L=[l.split() for l in open(path)]
    matches=collections.defaultdict(lambda:[0,0]); opp_of={}
    xg=collections.defaultdict(list); xga=collections.defaultdict(list); cm=[]; rep=[]; last={}
    for f in L:
        key=(f[0],f[1]); 
        if f[4]==me:
            o=f[5]; matches[key][0]+= f[13]=='Goal'; xg[o].append(P[si(f[6],f[7])][zi[f[8]]])
            if o in last: rep.append(last[o]==f[6])
            last[o]=f[6]
        else:
            o=f[4]; matches[key][1]+= f[13]=='Goal'; xga[o].append(P[si(f[6],f[7])][zi[f[8]]]); cm.append(f[8]=='CM')
        opp_of[key]=o
    byopp=collections.defaultdict(lambda:[0,0,0,0])
    for k,(a,b) in matches.items():
        r=byopp[opp_of[k]]; r[0 if a>b else (1 if a==b else 2)]+=1; r[3]+=pts(a,b)
    W=sum(r[0] for r in byopp.values()); D=sum(r[1] for r in byopp.values()); Lo=sum(r[2] for r in byopp.values()); n=W+D+Lo
    allxg=[x for v in xg.values() for x in v]; allxga=[x for v in xga.values() for x in v]
    gf=sum(f[13]=='Goal' for f in L if f[4]==me)/len(allxg); ga=sum(f[13]=='Goal' for f in L if f[4]!=me)/len(allxga)
    print(f"== {path}: {W}W {D}D {Lo}L  pts/m {(3*W+D)/n:.2f} | goals/kick {gf:.3f}/{ga:.3f} | expected {sum(allxg)/len(allxg):.3f}/{sum(allxga)/len(allxga):.3f} | keeper CM {sum(cm)/len(cm):.0%} | aim repeat {sum(rep)/len(rep):.0%}")
    for o in sorted(byopp, key=lambda o: byopp[o][3]/sum(byopp[o][:3])):
        r=byopp[o]; m=sum(r[:3])
        print(f"   {o:20s} {r[0]:2d}-{r[1]:2d}-{r[2]:2d}  pts/m {r[3]/m:.2f}  xG {sum(xg[o])/len(xg[o]):.3f}  xGA {sum(xga[o])/len(xga[o]):.3f}")
