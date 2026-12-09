import numpy as np
from scipy.optimize import linprog
P={'Placed':(0.42,0.29,0.00,0.82,1.30,0.95,1.50,2.20),'Power':(0.75,0.45,0.10,0.68,0.95,0.90,1.30,2.00)}
Z=['LD','LM','LU','CD','CM','CU','RD','RM','RU']
X={'L':-2.85,'C':0,'R':2.85}; Y={'D':0.30,'M':1.22,'U':2.05}
def pt(z): return X[z[0]],Y[z[1]]
gx,gw=np.polynomial.hermite_e.hermegauss(80); gw=gw/gw.sum()
def pgoal(z,t,k):
    sx,sy,by,ad,rd,ast,rx,ry=P[t]; tx,ty=pt(z); kx,ky=pt(k)
    x=tx+sx*gx[:,None]; y=np.maximum(0.11,ty+by+sy*gx[None,:])
    on=(np.abs(x)<3.66)&(y<2.44)
    dx=x-kx; dy=y-ky
    if k=='CM': p0=ast*np.exp(-(dx/rx)**2-(dy/ry)**2)
    else: p0=ad*np.exp(-(dx*dx+dy*dy)/rd**2)
    u=np.clip((y-1.15)/(2.44-1.15),0,1); H=1-0.32*u*u*(3-2*u)
    ps=np.clip(p0*H,0,1)
    return float((gw[:,None]*gw[None,:]*on*(1-ps)).sum())
shots=[(z,t) for t in ['Placed','Power'] for z in Z]
M=np.array([[pgoal(z,t,k) for k in Z] for z,t in shots])
np.save('M.npy',M)
np.set_printoptions(precision=3,suppress=True,linewidth=200)
print('keeper:',Z)
for (z,t),r in zip(shots,M): print(f'{z} {t:6s}',r, ' min %.3f mean %.3f'%(r.min(),r.mean()))
# shooter maximin
n,m=M.shape
c=np.zeros(n+1);c[-1]=-1
A=np.hstack([-M.T,np.ones((m,1))]);b=np.zeros(m)
Aeq=np.hstack([np.ones((1,n)),np.zeros((1,1))])
r=linprog(c,A_ub=A,b_ub=b,A_eq=Aeq,b_eq=[1],bounds=[(0,None)]*n+[(None,None)])
v=r.x[-1];ps=r.x[:-1]
print('value',v)
for s,p in zip(shots,ps):
    if p>1e-4: print(s,round(p,4))
# keeper minimax
c=np.zeros(m+1);c[-1]=1
A=np.hstack([M,-np.ones((n,1))])
Aeq=np.hstack([np.ones((1,m)),np.zeros((1,1))])
r=linprog(c,A_ub=A,b_ub=np.zeros(n),A_eq=Aeq,b_eq=[1],bounds=[(0,None)]*m+[(None,None)])
print('keeper value',r.x[-1])
for k,p in zip(Z,r.x[:-1]):
    if p>1e-4: print(k,round(p,4))
