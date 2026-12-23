import numpy as np, math, json
import br, vp
from vp import C, closed, curv, plt
P=closed(C); n0=len(P)
def gs(A,sig): 
    x=np.arange(-60,61); w=np.exp(-x*x/2/sig**2); w/=w.sum(); return np.stack([np.convolve(np.r_[A[-60:,k],A[:,k],A[:60,k]],w,'valid') for k in range(3)],1)
# تنعيم متكرر موضعي حتى نصف قطر ≥ 21
for it in range(60):
    k=np.abs(curv(P)); 
    if k.max()<1/21.5: break
    w=np.clip((k-1/24)*200,0,1); w=np.convolve(np.r_[w[-30:],w,w[:30]],np.hanning(61)/np.hanning(61).sum()*1.6,'valid').clip(0,1)[:,None]; P=P*(1-w)+gs(P,8)*w
P=gs(P,3); t=np.r_[0,np.cumsum(np.hypot(*np.diff(np.r_[P,P[:1]][:,:2],axis=0).T))]; L=616; Q=np.r_[P,P[:1]]; u=np.linspace(0,t[-1],L+1)[:-1]; P=np.stack([np.interp(u,t,Q[:,k]) for k in range(3)],1)
W=np.stack([P[:,0],P[:,2],P[:,1]],1)          # x,y,z
F=np.roll(W,-1,0)-np.roll(W,1,0); F[:,1]=0; F/=np.linalg.norm(F,axis=1)[:,None]
at=lambda s: W[int(s)%L].copy(); fw=lambda s: F[int(s)%L].copy()
def rt(s): f=fw(s); return np.array([-f[2],0,f[0]])
import sb3; br.at,br.fw,br.rt=at,fw,rt; sb3.at,sb3.fw,sb3.rt=at,fw,rt; from sb3 import smooth
def lat(s,x,dy=0): p=at(s)+rt(s)*x; return (p[0],p[1]+dy,p[2])
BR=[("A",0,112,-4,226,-2,[(6,3.2,-98),(20,4.5,-112),(44,5.5,-114),(68,6,-119),(93,7,-111)],"n"),
    ("B",1,124,4,302,2,[(34,3,-79),(42,4.5,-62),(36,5.5,-46),(50,7,-37),(64,8.5,-50),(76,9.6,-44)],"n"),
    ("C",1,418,-4,598,-2,[(-31,10,-14),(-26,8.5,4),(-38,6.5,20),(-36,4.0,38),(-22,2.0,48)],"n"),
    ("D",2,124,4,302,2,[(30,1.0,-78),(25,-1.0,-60),(34,-1.6,-46),(50,-1.0,-52),(60,2.5,-62),(74,7.5,-52)],"n")]
def relax(c,R=17.):
    for it in range(400):
        d=np.diff(c[:,[0,2]],axis=0); h=np.unwrap(np.arctan2(d[:,0],-d[:,1])); k=np.r_[0,np.convolve(np.diff(h),np.ones(5)/5,'same'),0]; k=np.abs(k)
        if k[7:-7].max()<1/R: break
        w=np.clip((k-.92/R)*120,0,1); w=np.convolve(w,np.hanning(41)/np.hanning(41).sum()*2,'same').clip(0,1); w[:7]=0; w[-7:]=0; N=len(c); x=np.arange(-20,21); g=np.exp(-x*x/2/7**2); g/=g.sum()
        pre=c[0]+(c[0]-c[1])*np.arange(20,0,-1)[:,None]; post=c[-1]+(c[-1]-c[-2])*np.arange(1,21)[:,None]; A=np.r_[pre,c,post]; S=np.stack([np.convolve(A[:,q],g,'valid') for q in range(3)],1); c=c*(1-w[:,None])+S*w[:,None]
        d=np.r_[0,np.cumsum(np.hypot(np.diff(c[:,0]),np.diff(c[:,2])))]; n=int(round(d[-1])); u=np.linspace(0,d[-1],n+1); c=np.stack([np.interp(u,d,c[:,q]) for q in range(3)],1)
    return c
def trim(c,M,s0):
    f=fw(M); r=rt(M); al=(c-at(M))@f; near=np.hypot(*(c-at(M))[:,[0,2]].T)<30; i=[i for i in range(1,len(c)) if near[i] and al[i-1]<0<=al[i]][-1]; c=c[:i+1].copy(); N=len(c)
    for k in range(N):
        for ra,rb,a,b in ((0,56,s0,s0+70),(N-56,999,M-60,M)):
            if not ra<=k<=rb: continue
            S=np.arange(a,b+1); q=np.array([at(s) for s in S]); d=np.hypot(q[:,0]-c[k,0],q[:,2]-c[k,2]); j=d.argmin()
            if d[j]<17: u=min(1,max(0,(d[j]-10.5)/6.5)); u=u*u*(3-2*u); c[k,1]=q[j,1]*(1-u)+c[k,1]*u
    y=c[:,1].copy(); K=np.ones(13)/13; pad=np.r_[[y[0]]*6,y,[y[-1]]*6]; c[:,1]=np.convolve(pad,K,'valid'); c[0,1]=y[0]; c[-1,1]=y[-1]; return c
if __name__=="__main__":
    k=curv(P); print("L",L,"Rmin %.1f @%d"%(1/np.abs(k).max(),np.abs(k).argmax()),"slope %.3f"%np.abs(np.diff(P[:,2])).max())
    plt.figure(figsize=(12,11)); plt.plot(W[:,0],-W[:,2],lw=7,c="#bbb"); out=[]
    for s in range(0,L,20): plt.text(W[s,0],-W[s,2],"%d"%s,fontsize=8)
    vo=json.load(open('/tmp/td/vo.json')); vo['D']=vo['B']
    HP={"A":[3.0,4.6,5.6,6.4],"B":[2.4,4.6,6.2,8.4],"C":[9.6,7.6,5.0,2.2],"D":[1.2,-2.0,-1.8,5.2]}
    for n,lap in (("A",0),("B",1),("C",1),("D",2)):
        s0,x0,s1,x1,xz=vo[n]; xz=np.array(xz); N=len(xz); u=np.arange(N)/(N-1); y0=at(s0)[1]; y1=at(s1-8)[1]; y=np.interp(u,[0,.3,.45,.6,.75,1],[y0]+HP[n]+[y1]); g=np.hanning(35); g/=g.sum(); y=np.convolve(np.r_[[y[0]]*17,y,[y[-1]]*17],g,'valid'); c=np.stack([xz[:,0],y,xz[:,1]],1)
        M=s1-8; c=trim(c,M,s0); plt.plot(c[:,0],-c[:,2],lw=4,label=n)
        d=np.diff(c[:,[0,2]],axis=0); h=np.unwrap(np.arctan2(d[:,0],-d[:,1])); kk=np.convolve(np.diff(h),np.ones(5)/5,'same')
        D=np.hypot(c[:,None,0]-W[None,:,0],c[:,None,2]-W[None,:,2]); m=D.min(1); bad=[(i,int(D[i].argmin()),round(float(m[i]),1),round(float(c[i,1]-W[D[i].argmin(),1]),1)) for i in range(40,len(c)-40,6) if m[i]<14]
        print(n,"len",len(c)-1,"main",M-s0,"Rmin %.0f @%d"%(1/np.abs(kk).max(),np.abs(kk).argmax()),"slope %.2f"%np.abs(np.diff(c[:,1])).max(),bad)
        out.append(dict(id=n,lap=lap,s0=s0,x0=x0,s1=M,x1=round(float((c[-1]-at(M))@rt(M)),2),len=len(c)-1,pts=c))
    plt.legend(); plt.axis("equal"); plt.grid(alpha=.3); plt.savefig("/tmp/td/vb.png",dpi=62)
    g=['class_name VolcPath','extends RefCounted','## حلبة البركان: حلقة مغلقة تعبر فوق نفسها (نقطة كل متر: x, y, z) وطرقها البديلة، لكل لفة طريقها. من أداة التصميم tools/track_design/vb.py','const L := %d'%L,'const LOOP := [%s]'%', '.join('%.2f, %.2f, %.2f'%tuple(p) for p in W),'const PATHS := [']
    for o in out:
        N=o['len']; ix=list(range(0,N+1,3)); ix+=[N] if ix[-1]!=N else []
        g.append('\t{"id": "%s", "lap": %d, "s0": %.1f, "x0": %.1f, "s1": %.1f, "x1": %.2f, "len": %d, "j0": 54, "j1": 54, "pts": [%s]},'%(o['id'],o['lap'],o['s0']+o['lap']*L,o['x0'],o['s1']+o['lap']*L,o['x1'],N,', '.join('%.2f, %.2f, %.2f'%tuple(o['pts'][i]) for i in ix)))
    open('/home/claude/crazy-rush/scripts/track/VolcPath.gd','w').write('\n'.join(g+[']','']))
