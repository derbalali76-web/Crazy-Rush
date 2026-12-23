import numpy as np, math, json, vb
from scipy.optimize import minimize
from scipy.interpolate import CubicSpline
at,fw,rt,W,L=vb.at,vb.fw,vb.rt,vb.W,vb.L
def curve(s0,x0,s1,x1,w,N=220):
    a=at(s0)+rt(s0)*x0; b=at(s1)+rt(s1)*x1; f0,f1=fw(s0),fw(s1); pts=np.array([a[[0,2]],(a+f0*7)[[0,2]],*w,(b-f1*7)[[0,2]],b[[0,2]]]); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]
    sp=CubicSpline(d,pts,bc_type=((1,f0[[0,2]]),(1,f1[[0,2]]))); return sp(np.linspace(0,d[-1],N))
def cost(v,s0,x0,s1,x1,T,R,far):
    w=v.reshape(-1,2); c=curve(s0,x0,s1,x1,w); dd=np.diff(c,axis=0); l=np.linalg.norm(dd,axis=1); h=np.unwrap(np.arctan2(dd[:,0],-dd[:,1])); k=np.abs(np.diff(h))/((l[1:]+l[:-1])/2); s=np.cumsum(l); LL=s[-1]
    D=np.min(np.hypot(c[:,None,0]-W[None,::3,0],c[:,None,1]-W[None,::3,2]),1); mid=(np.r_[0,s]>34)&(np.r_[0,s]<LL-34)
    return np.sum(np.clip(k-1/R,0,None)**2)*4e4+(LL-T)**2*.02+np.sum(np.clip(far-D[mid],0,None)**2)*.05+np.sum(np.diff(k)**2)*400
SPEC={"A":(112,-4,226,-2,140,20,15,[(6,-98),(20,-112),(44,-114),(68,-119),(93,-111)]),
"B":(112,4,306,2,150,16.5,14,[(24,-72),(40,-62),(38,-44),(56,-36),(70,-48),(78,-40)]),
"C":(412,-4,600,-2,140,16.5,14,[(-34,-16),(-26,-2),(-34,14),(-46,28),(-38,42),(-24,48)]),
"D":(108,4,306,2,152,16.5,14,[(18,-66),(28,-50),(44,-52),(52,-66),(68,-62),(78,-44)])}
out={}
for n,(s0,x0,s1,x1,T,R,far,w) in SPEC.items():
    best=None
    for ds0 in (0,-8,8):
        for ds1 in (0,8):
            r=minimize(cost,np.array(w,float).ravel(),args=(s0+ds0,x0,s1+ds1,x1,T,R,far),method="Powell",options=dict(maxiter=14,ftol=1e-3))
            if best is None or r.fun<best[0]: best=(r.fun,s0+ds0,s1+ds1,r.x)
    f,a,b,v=best; c=curve(a,x0,b,x1,v.reshape(-1,2),1500); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]; N=int(round(d[-1])); u=np.linspace(0,d[-1],N+1); c=np.stack([np.interp(u,d,c[:,q]) for q in range(2)],1); print(n,a,b,"cost %.2f len %d"%(f,N),flush=True); out[n]=(a,x0,b,x1,c.tolist())
json.dump(out,open("vo.json","w"))
