from sp import *
from br import branch as _b0
import br
def drop(s):
    c=0
    for a,b,d in ((338,362,9.0),(1158,1180,6.0)): c-= d*min(1,max(0,(s-a)/(b-a)))
    return c
def at(s): return P[int(s)]+np.array([0,drop(s),0])
def fw(s): return np.array([math.sin(H[int(s)]),0,-math.cos(H[int(s)])])
def rt(s): f=fw(s); return np.array([-f[2],0,f[0]])
br.at,br.fw,br.rt=at,fw,rt
branch=_b0
import json
def lat(s,x,dy=0): p=at(s)+rt(s)*x; return (p[0],p[1]+dy,p[2])
BR=[("A",576,4,756,-2,[lat(608,26,-4),lat(640,20,-9),lat(668,0,-9.5),lat(690,-24,-8.5),lat(712,-27,-5),lat(734,-15,0)]),
    ("B",758,-4,890,-2,[lat(784,-22,1),lat(812,-34,2.5),lat(842,-30,2),lat(866,-17,.5)]),
    ("C",952,4,1106,2,[lat(980,20,0),lat(1008,29,1),lat(1036,28,0),lat(1064,15,-.5),lat(1084,7,0)]),
    ("D",1384,4,1482,2,[lat(1406,19,1.5),lat(1428,24,3),lat(1452,17,1.5)])]
MU=1.2e-6
def smooth(c,hold=5,MU=MU):
    N=len(c); D2=np.diff(np.eye(N),2,axis=0); D3=np.diff(np.eye(N),3,axis=0); out=c.copy()
    for a,mu in ((0,MU),(2,MU),(1,4e-5)):
        W=np.full(N,mu); W[:hold+1]=1e3; W[-hold-1:]=1e3
        out[:,a]=np.linalg.solve(D2.T@D2+30*D3.T@D3+np.diag(W),W*c[:,a])
    q=out; d=np.r_[0,np.cumsum(np.hypot(np.diff(q[:,0]),np.diff(q[:,2])))]; n=int(round(d[-1])); u=np.linspace(0,d[-1],n+1); return np.stack([np.interp(u,d,q[:,k]) for k in range(3)],1)
CUT={"A":(748,3.0),"B":(884,3.0),"C":(1100,3.0),"D":(1476,3.0)}
def trim(c,n,s0,s1):
    M=CUT[n][0]
    # اقطع حيث يعبر الفرع مستوى s=M على الطريق الرئيسي
    f=fw(M); r=rt(M); al=(c-at(M))@f; near=np.hypot(*(c-at(M))[:,[0,2]].T)<30; i=[i for i in range(1,len(c)) if near[i] and al[i-1]<0<=al[i]][-1]; c=c[:i+1].copy()
    for k in range(len(c)):
        for ra,rb,a,b in ((0,(50 if n=='A' else 999),s0,s0+70),((len(c)-46 if n=='A' else 0),999,M-60,M)):
            if not ra<=k<=rb: continue
            S=np.arange(a,b+1); Q=np.array([at(s) for s in S]); d=np.hypot(Q[:,0]-c[k,0],Q[:,2]-c[k,2]); j=d.argmin()
            if d[j]<17: u=min(1,max(0,(d[j]-10.5)/6.5)); u=u*u*(3-2*u); c[k,1]=Q[j,1]*(1-u)+c[k,1]*u
    y=c[:,1].copy(); K=np.ones(9)/9; pad=np.r_[[y[0]]*4,y,[y[-1]]*4]; c[:,1]=np.convolve(pad,K,'valid'); c[0,1]=y[0]; c[-1,1]=y[-1]
    return c
if __name__=="__main__":
    plt.figure(figsize=(15,12)); plt.plot(P[:,0],-P[:,2],lw=5,c="#bbb"); out=[]
    for s in range(0,L,50): plt.text(P[s,0],-P[s,2],str(s),fontsize=8)
    for n,s0,x0,s1,x1,w in BR:
        c=branch(s0,x0,s1,x1,w,1,1); f0,f1=fw(s0),fw(s1)
        for i in range(6): c[i]=c[0]+f0*i; c[-1-i]=c[-1]-f1*i
        c=smooth(c,5,4e-6)
        c=trim(c,n,s0,s1); plt.plot(c[:,0],-c[:,2],lw=3); plt.text(c[len(c)//2,0],-c[len(c)//2,2],n,fontsize=16)
        d=np.diff(c[:,[0,2]],axis=0); h=np.unwrap(np.arctan2(d[:,0],-d[:,1])); k=np.convolve(np.diff(h),np.ones(5)/5,'same')
        D=np.hypot(c[:,None,0]-P[None,:,0],c[:,None,2]-P[None,:,2]); m=D.min(1)
        print(n,"len",len(c)-1,"main",s1-s0,"Rmin %.0f @%d"%(1/np.abs(k).max(),np.abs(k).argmax()),"slope %.2f"%np.abs(np.diff(c[:,1])).max(),"sep>12 from",int((m>12).argmax()),"to end-",int((m[::-1]>12).argmax()))
        for i in range(0,len(c),15):
            if m[i]<20: j=D[i].argmin(); print("   ",i,"near main",j,"d=%.0f dy=%.1f"%(m[i],c[i,1]-at(min(j,1499))[1]))
        out.append(dict(id=n,s0=s0,x0=x0,s1=CUT[n][0],x1=round(float((c[-1]-at(CUT[n][0]))@rt(CUT[n][0])),2),len=len(c)-1,pts=np.round(c,2).tolist()))
    [print(o["id"],o["s0"],o["s1"],"x1",o["x1"],"len",o["len"]) for o in out]
    json.dump(out,open("sbr.json","w")); plt.axis("equal"); plt.grid(alpha=.3); plt.savefig("sb.png",dpi=62)
