import math,json,sys
import numpy as np, matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
L=1570
B=[[40,56,-42,20],[98,52,38,18],[160,78,150,18],[242,88,-172,18],[404,130,28,40],[592,130,-100,26],[770,44,48,16],[818,46,-56,16],[892,60,62,20],[960,70,-88,22],[1038,60,74,20],[1104,44,-36,16],[1200,74,-138,18],[1280,82,152,18],[1394,56,-34,20]]
S=[[0,-.02],[40,-.05],[140,-.05],[156,-.13],[330,-.13],[342,-.02],[380,0],[560,0],[590,-.02],[730,-.02],[760,-.06],[870,-.06],[890,-.105],[1150,-.105],[1165,-.02],[1190,-.05],[1204,-.13],[1366,-.13],[1382,-.03],[1610,-.02]]
def kv(K,s):
    if s<=K[0][0]: return K[0][1]
    for a,b in zip(K,K[1:]):
        if s<=b[0]: t=(s-a[0])/max(b[0]-a[0],1e-4); t=t*t*(3-2*t); return a[1]+(b[1]-a[1])*t
    return K[-1][1]
K=[[0,0]]
for s,l,d,e in B: k=math.radians(d)/(l-e); K+=[[s,0],[s+e,k],[s+l-e,k],[s+l,0]]
K+=[[L+40,0]]
h=0; p=np.zeros(3); P=[]; H=[]
for i in range(L+41): P.append(p.copy()); H.append(h); h+=kv(K,i); p=p+np.array([math.sin(h),kv(S,i),-math.cos(h)])
P=np.array(P)
if __name__=="__main__":
    fig=plt.figure(figsize=(11,11)); plt.scatter(P[:,0],-P[:,2],c=P[:,1],s=14,cmap="turbo"); plt.colorbar()
    for s in range(0,L,50): plt.text(P[s,0],-P[s,2],str(s),fontsize=9)
    plt.axis("equal"); plt.grid(alpha=.3); plt.savefig("sp.png",dpi=70)
    D=np.hypot(P[:,None,0]-P[None,:,0],P[:,None,2]-P[None,:,2]); I=np.arange(len(P)); D[np.abs(I[:,None]-I[None])<60]=999
    for i in range(0,L,10):
        j=int(D[i].argmin())
        if D[i,j]<34 and j>i: print(i,j,"d=%.0f dy=%.1f"%(D[i,j],P[j,1]-P[i,1]))
