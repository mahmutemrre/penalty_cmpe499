# Hit rates of simple rules for selected teams' keepers and shooters against us, per run
import sys, collections
me='Real_Necmispor'
col=lambda z: z[0]
side={'L':'LD','C':'CM','R':'RD'}
other={'L':'RD','R':'LD','C':None}
teams=sys.argv[1].split(','); files=sys.argv[2:]
for path in files:
    L=[l.split() for l in open(path)]
    print('==',path)
    for t in teams:
        ours=[f for f in L if f[4]==me and f[5]==t]; theirs=[f for f in L if f[4]==t]
        # keeper: copy our last shot zone (within all our shots vs them), side copy, mode
        c=s=m=n=0; hist=[]
        for f in ours:
            if hist:
                n+=1; c+= f[8]==hist[-1]; s+= f[8]==side[col(hist[-1])]
                m+= f[8]==collections.Counter(hist).most_common(1)[0][0]
            hist.append(f[6])
        dv=collections.Counter(f[8] for f in ours); k=len(ours)
        # shooter: away from our last dive, repeat own, mix
        a=r=n2=0; lastd=None; lasts=None
        for f in theirs:
            if lastd:
                n2+=1; a+= other[col(lastd)] is not None and f[6]==other[col(lastd)] and f[7]=='Placed'
                r+= f[6]==lasts
            lastd=f[8]; lasts=f[6]
        sh=collections.Counter(f[6]+('p' if f[7]=='Power' else '') for f in theirs)
        print(f"  {t:20s} keeper: copy {c/n:.0%} side {s/n:.0%} ourMode {m/n:.0%} | dives {', '.join(f'{z} {v/k:.0%}' for z,v in dv.most_common(4))}")
        print(f"  {'':20s} shooter: away {a/n2:.0%} repeat {r/n2:.0%} | shots {', '.join(f'{z} {v/len(theirs):.0%}' for z,v in sh.most_common(5))}")
