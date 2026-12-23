"""مسار «الصحراء»: قطع منفصلة في العالم تربطها بوابات سحرية (لا التحام بينها). يولّد scripts/track/DesertPath.gd"""
import math, numpy as np, sys
# id, s0, L, (x,z), heading°, bends[start,len,deg,ease], slope keys, y0
MAIN=[(0,600,(0,0),0,[[40,90,58,24],[150,80,-66,24],[250,110,-74,34],[376,96,96,30],[486,60,-34,18]],[[0,0],[60,.03],[110,0],[170,-.04],[214,0],[250,.05],[290,-.05],[330,.05],[372,-.05],[412,.045],[452,-.045],[480,0],[500,.11],[552,.11],[564,0],[600,0]],0),
 (600,280,(470,-60),20,[[24,84,-96,26],[122,84,104,26],[214,56,-40,20]],[[0,0],[40,-.03],[90,0],[200,.03],[260,.03],[280,0]],6),
 (880,210,(900,-40),0,[[40,50,90,16],[110,50,-90,16]],[[0,0],[160,0],[168,.08],[200,.08],[210,0]],0),
 (1090,220,(60,-560),40,[[30,100,-62,34],[134,76,58,28]],[[0,0],[30,-.03],[200,-.03],[220,0]],24),
 (1310,170,(500,-560),0,[[16,70,-52,26],[92,70,62,26]],[[0,0],[20,.05],[50,-.05],[80,.06],[112,-.06],[140,.03],[170,0]],0),
 (1480,200,(920,-560),0,[[14,60,-46,20]],[[0,0],[200,0]],0)]
BR=[("A",600,880,4,276,(60,-960),0,[[30,90,64,30],[130,110,-88,34]],[[0,0],[40,-.03],[240,-.03],[276,0]],26,-4),
    ("B",600,880,-4,276,(500,-960),0,[[34,46,-86,14],[104,46,86,14],[176,46,86,14]],[[0,0],[276,0]],0,4),
    ("C",1310,1480,4,168,(900,-900),0,[[20,64,60,20],[92,60,-66,20]],[[0,0],[40,.04],[120,.04],[168,0]],0,-4),
    ("D",1310,1480,-4,168,(1150,-560),0,[[16,62,-58,22],[88,64,70,22]],[[0,0],[168,-.02]],4,4)]
def kv(K,s):
    if s<=K[0][0]: return K[0][1]
    for a,b in zip(K,K[1:]):
        if s<=b[0]: t=(s-a[0])/max(b[0]-a[0],1e-4); t=t*t*(3-2*t); return a[1]+(b[1]-a[1])*t
    return K[-1][1]
def piece(L,o,h0,B,S,y0):
    K=[[0,0]]
    for s,l,d,e in B: k=math.radians(d)/(l-e); K+=[[s,0],[s+e,k],[s+l-e,k],[s+l,0]]
    K+=[[L+40,0]]; h=math.radians(h0); p=np.array([o[0],y0,o[1]],float); P=[]
    for i in range(L+1): P.append(p.copy()); h+=kv(K,i); p=p+np.array([math.sin(h),kv(S,i),-math.cos(h)])
    P=np.array(P); d=np.diff(P[:,[0,2]],axis=0); hh=np.unwrap(np.arctan2(d[:,0],-d[:,1])); return P,np.abs(np.diff(hh)).max()
fmt=lambda P:', '.join('%.2f, %.2f, %.2f'%tuple(p) for p in P)
G=['class_name DesertPath','extends RefCounted','## حلبة الصحراء: قطع منفصلة تصل بينها البوابات. من أداة tools/track_design/desert_path.py','const PIECES := [']; E=[]
for s0,L,o,h,B,S,y in MAIN: P,k=piece(L,o,h,B,S,y); G.append('\t{"s0": %d, "len": %d, "pts": [%s]},'%(s0,L,fmt(P))); print("main",s0,"R %.0f"%(1/k),"y",P[0][1],P[-1][1].round(1)); E.append(P)
G+=[']','const PATHS := [']
for n,s0,s1,_,L,o,h,B,S,y,x0 in BR:
    P,k=piece(L,o,h,B,S,y); E.append(P); ix=list(range(0,L+1,3)); ix+=[L] if ix[-1]!=L else []; print(n,"R %.0f"%(1/k),"y",P[-1][1].round(1)); G.append('\t{"id": "%s", "warp": true, "s0": %.1f, "x0": %.1f, "s1": %.1f, "x1": 0.0, "len": %d, "j0": 0, "j1": 0, "pts": [%s]},'%(n,s0,x0,s1,L,fmt(P[ix])))
G+=[']','']; open(sys.argv[1] if len(sys.argv)>1 else '/home/claude/crazy-rush/scripts/track/DesertPath.gd','w').write('\n'.join(G))
for i in range(len(E)):
    for j in range(i): 
        D=np.hypot(E[i][:,None,0]-E[j][None,:,0],E[i][:,None,2]-E[j][None,:,2]).min()
        if D<230: print("close",j,i,int(D))
A=np.concatenate(E); print("bbox",A.min(0).round(),A.max(0).round())
