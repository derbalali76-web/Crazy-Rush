import numpy as np, math, json, sys
from scipy.interpolate import CubicSpline
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
# نقاط تحكم الحلقة (x, z, y): حلقة على شكل 8 تعبر فوق نفسها. المفتاح: السرعة إلى -z عند البداية
C=[(0,30,0),(0,4,0),(0,-24,0),(-3,-50,.2),(4,-78,1.6),(30,-94,3.2),(54,-84,4.4),(78,-98,5.6),(104,-88,7.2),(108,-58,8.8),(86,-42,9.8),(74,-16,10.4),(44,-14,10.8),(14,-26,11),(-14,-32,11),(-42,-22,10.4),(-52,4,8.8),(-78,14,6.8),(-86,42,4.4),(-60,60,2.2),(-26,58,.6)]
def closed(C,step=1.0):
    C=np.array(C,float); Q=np.r_[C,C[:1]]; t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q[:,:2],axis=0),axis=1)**.5)]
    sp=CubicSpline(t,Q,bc_type='periodic'); u=np.linspace(0,t[-1],20001); P=sp(u); d=np.r_[0,np.cumsum(np.hypot(*np.diff(P[:,:2],axis=0).T))]; n=int(round(d[-1])); q=np.linspace(0,d[-1],n+1)[:-1]; return np.stack([np.interp(q,d,P[:,k]) for k in range(3)],1)
def curv(P,closed=True):
    d=np.roll(P,-1,0)-P; h=np.arctan2(d[:,0],-d[:,1]); k=(np.diff(np.r_[h,h[:1]])+math.pi)%(2*math.pi)-math.pi; return np.convolve(np.r_[k[-4:],k,k[:4]],np.ones(9)/9,'valid')
if __name__=="__main__":
    P=closed(C); n=len(P); k=curv(P); print("L",n,"Rmin %.1f @%d"%(1/np.abs(k).max(),np.abs(k).argmax()),"slope",np.abs(np.diff(P[:,2])).max())
    D=np.hypot(P[:,None,0]-P[None,:,0],P[:,None,1]-P[None,:,1]); I=np.arange(n); g=np.abs(I[:,None]-I[None]); g=np.minimum(g,n-g); D[g<60]=999
    for i in range(0,n,8):
        j=D[i].argmin()
        if D[i,j]<28 and j>i: print(i,j,"d=%.0f dy=%.1f"%(D[i,j],P[j,2]-P[i,2]))
    plt.figure(figsize=(9,8)); plt.scatter(P[:,0],-P[:,1],c=P[:,2],s=20,cmap="turbo"); plt.colorbar()
    for s in range(0,n,20): plt.text(P[s,0],-P[s,1],str(s),fontsize=9)
    plt.axis("equal"); plt.grid(alpha=.3); plt.savefig("/tmp/td/vp.png",dpi=75)
