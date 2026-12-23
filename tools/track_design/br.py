import numpy as np, math
from path import *
P,H,K=build()
def drop(s): # هبوط القفزات المشترك
    c=0
    for a,b,d in ((216,231,.4),(606,621,2.5),(650,666,3),(694,709,1),(1146,1163,2.5),(1342,1364,5)): c-= d*min(1,max(0,(s-a)/(b-a)))
    return c
def at(s): i=int(s); return P[i]+np.array([0,drop(s),0])
def fw(s): return np.array([math.sin(H[int(s)]),0,-math.cos(H[int(s)])])
def rt(s): f=fw(s); return np.array([-f[2],0,f[0]])
def branch(s0,x0,s1,x1,way,k0=.9,k1=.9):
    """منحنى كاتمول-هيرمت يمر بنقاط الطريق، أول 6 م وآخر 6 م ملاصقة للطريق الرئيسي"""
    a=at(s0)+rt(s0)*x0; b=at(s1)+rt(s1)*x1; pts=[a]+[np.array(w,float) for w in way]+[b]; n=len(pts); T=[]
    for i in range(n):
        if i==0: T.append(fw(s0)*np.linalg.norm(pts[1]-pts[0])*k0)
        elif i==n-1: T.append(fw(s1)*np.linalg.norm(pts[-1]-pts[-2])*k1)
        else: T.append((pts[i+1]-pts[i-1])*.5)
    C=[]
    for i in range(n-1):
        for t in np.linspace(0,1,400,endpoint=False): t2,t3=t*t,t**3; C.append((2*t3-3*t2+1)*pts[i]+(t3-2*t2+t)*T[i]+(-2*t3+3*t2)*pts[i+1]+(t3-t2)*T[i+1])
    C.append(b); C=np.array(C); d=np.r_[0,np.cumsum(np.hypot(np.diff(C[:,0]),np.diff(C[:,2])))]; L=int(round(d[-1])); q=np.linspace(0,d[-1],L+1); return np.stack([np.interp(q,d,C[:,k]) for k in range(3)],1)
if __name__=="__main__":
    for s in (50,100,150,205,330,336,560,600,640,722,760,790,820,868,995,1040,1080,1120,1150,1165,1240,1320): print(s,np.round(at(s),0),"hd %.0f"%math.degrees(H[s]))
