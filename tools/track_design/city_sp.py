import math,json,sys
import numpy as np, matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
L=1660
B=[[120,50,90,14],[292,50,-90,14],[472,72,60,22],[556,84,-72,22],[762,50,90,14],[842,92,-104,26],[936,84,84,26],[1056,50,90,14],[1206,112,-92,30],[1400,50,-90,14]]
S=[[0,0],[118,0],[130,.03],[165,.03],[178,0],[345,0],[360,.13],[430,.13],[442,0],[470,0],[486,-.06],[620,-.06],[640,0],[826,0],[842,.03],[930,.03],[950,-.03],[1010,-.03],[1024,0],[1110,0],[1126,.12],[1176,.12],[1188,0],[1210,-.06],[1330,-.06],[1350,0],[1700,0]]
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
