import math,json,sys
import numpy as np, matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
L=1660
B=[[40,64,52,22],[112,60,-58,22],[190,96,30,34],[304,74,-88,24],[386,60,64,22],[462,96,96,34],[566,90,-104,32],[676,150,190,26],[850,96,-26,40],[968,60,-70,20],[1036,56,62,20],[1112,92,-34,36],[1214,56,-60,20],[1278,84,96,30],[1370,72,-84,28],[1462,50,40,20]]
S=[[0,0],[40,0],[60,.04],[130,.04],[150,0],[300,0],[320,-.04],[430,-.04],[446,0],[560,-.012],[650,0],[668,.05],[690,.085],[812,.085],[828,0],[952,0],[970,-.05],[1080,-.05],[1096,0],[1206,0],[1222,-.045],[1260,-.045],[1274,0],[1440,-.01],[1460,.03],[1500,0],[1700,0]]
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
