"""يقص فوكسي من assets/icon/icon_original_1254.png إلى fox_cut.png (GrabCut). python3 tools/icon_cut.py"""
import cv2, numpy as np
im=cv2.imread('assets/icon/icon_original_1254.png')
H,W=im.shape[:2]
m=np.full((H,W),cv2.GC_BGD,np.uint8)
def poly(p,v): cv2.fillPoly(m,[np.array(p,np.int32)],v)
# منطقة محتملة حول الثعلب كله حتى أعلى الساقين
poly([(395,300),(420,270),(470,270),(640,310),(760,330),(850,360),(945,365),(965,400),(960,560),(935,620),(900,690),(905,770),(960,810),(965,900),(930,960),(860,980),(800,1010),(820,1130),(700,1200),(480,1200),(330,1160),(250,1040),(240,930),(260,820),(300,760),(320,680),(330,620),(400,580),(400,480),(425,420)],cv2.GC_PR_FGD)
# داخل مؤكد
poly([(455,320),(500,340),(560,400),(620,360),(700,380),(760,400),(830,430),(900,400),(925,410),(915,500),(890,560),(860,640),(850,700),(760,790),(640,790),(560,700),(470,650),(450,600),(480,500),(470,420)],cv2.GC_FGD)
poly([(500,740),(620,800),(760,800),(800,900),(700,960),(520,960),(500,850)],cv2.GC_FGD)
poly([(800,810),(900,790),(935,850),(910,920),(830,900)],cv2.GC_FGD)
poly([(310,800),(420,790),(480,760),(500,830),(400,900),(310,880)],cv2.GC_FGD)
def pv(p,v): poly([(x+200,y+230) for x,y in p],v)
pv([(400,118),(430,112),(462,120),(470,138),(440,136),(418,140),(404,134)],cv2.GC_BGD)
pv([(626,166),(640,140),(690,132),(690,166),(660,172),(640,186),(630,200)],cv2.GC_BGD)
pv([(680,372),(700,372),(700,440),(682,438),(674,420),(676,395)],cv2.GC_BGD)
pv([(512,652),(556,642),(600,682),(660,690),(706,662),(740,636),(760,740),(530,716),(506,704)],cv2.GC_BGD)
pv([(30,590),(72,600),(46,640),(58,720),(100,764),(180,772),(240,752),(235,770),(190,800),(180,900),(280,930),(280,960),(30,960)],cv2.GC_BGD)
pv([(232,540),(290,528),(306,540),(314,550),(262,558)],cv2.GC_BGD)
pv([(128,502),(178,484),(188,528),(160,542)],cv2.GC_FGD)
pv([(600,520),(570,510),(588,500)],cv2.GC_BGD)
pv([(674,372),(704,372),(704,428),(686,424),(670,405)],cv2.GC_BGD)
pv([(690,464),(710,470),(704,490),(692,482)],cv2.GC_BGD)
pv([(507,646),(528,636),(560,662),(600,692),(520,735),(478,770),(474,738),(506,698)],cv2.GC_BGD)
b=np.zeros((1,65)); f=np.zeros((1,65))
cv2.grabCut(im,m,None,b,f,6,cv2.GC_INIT_WITH_MASK)
a=((m==1)|(m==3)).astype(np.uint8)
n,l,s,_=cv2.connectedComponentsWithStats(a); a=(l==1+np.argmax(s[1:,4])).astype(np.uint8)

# حافة ناعمة، وألوان الحافة من الداخل كي لا يبقى أثر الخلفية القديمة
a=a*255
a=cv2.morphologyEx(a,cv2.MORPH_OPEN,np.ones((5,5),np.uint8)); a=cv2.morphologyEx(a,cv2.MORPH_CLOSE,np.ones((5,5),np.uint8))
n,l,st,_=cv2.connectedComponentsWithStats((a>0).astype(np.uint8)); a=(l==1+np.argmax(st[1:,4])).astype(np.uint8)*255
core=cv2.erode(a,np.ones((5,5),np.uint8))
d,lab=cv2.distanceTransformWithLabels((core==0).astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
ys,xs=np.nonzero(core); ly=np.zeros(lab.max()+1,np.int32); lx=ly.copy(); ly[lab[ys,xs]]=ys; lx[lab[ys,xs]]=xs
col=im.copy(); e=(core==0); col[e]=im[ly[lab],lx[lab]][e]
soft=cv2.GaussianBlur(cv2.erode(a,np.ones((3,3),np.uint8)),(0,0),1.4)
cv2.imwrite('assets/icon/fox_cut.png',np.dstack([col,soft]))
