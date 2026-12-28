"""타이틀 화면 그림: 절벽에 선 영웅 여섯과, 구름 위에서 눈빛만 드러난 신 열.
하늘·구름·절벽·빛은 여기서 그리고, 인물의 윤곽은 배경을 지운 그림(tools/pixel/cut)에서 가져온다.
python3 tools/pixel/title.py  →  assets/pixel/art/title.png (960×540, 화면에서 2배)
"""
import math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
HERE=Path(__file__).resolve().parent; CUT=HERE/'cut'; OUT=HERE.parent.parent/'assets/pixel/art/title.png'
W,H=960,540
yy,xx=np.mgrid[0:H,0:W].astype(float)
B=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16+1/32
bay=np.tile(B,(H//4,W//4))-.5
def hexs(*h): return np.array([[int(x[i:i+2],16) for i in(0,2,4)] for x in h],float)
def ramp(t,cols,d=1.0):
    n=len(cols); k=np.clip(np.floor(np.clip(t,0,.9999)*n+bay*d),0,n-1).astype(int); return cols[k]
def noise(rng,sy,sx):
    g=rng.uniform(-1,1,(int(H/sy)+3,int(W/sx)+3)); return nd.map_coordinates(g,[yy/sy,xx/sx],order=3,mode='nearest')
def fbm(seed,s,o=4,ax=1.8):
    r=np.random.default_rng(seed); return sum(noise(r,s/2**i,s*ax/2**i)*.5**i for i in range(o))
CX=640; SUN=(CX,262); HALO=(CX-5,122)
def load(n,h,flip=False):
    im=Image.open(next(CUT.glob(n+'.*'))).convert('RGBA'); 
    if flip: im=im.transpose(0)
    a=np.asarray(im,float); a=a.copy(); a[...,:3]*=a[...,3:]/255
    im=[Image.fromarray(a[...,i].astype(np.float32)).resize((round(im.width*h/im.height),h),Image.LANCZOS) for i in range(4)]
    a=np.dstack([np.asarray(i) for i in im]); al=np.clip(a[...,3]/255,0,1); a[...,:3]/=np.maximum(al,.02)[...,None]
    return a[...,:3].clip(0,255),al
def put(a,al,cx,top):
    o=np.zeros((H,W,3)); m=np.zeros((H,W)); h,w=al.shape; x=round(cx-w/2)
    x0,x1=max(0,x),min(W,x+w); y0,y1=max(0,top),min(H,top+h)
    o[y0:y1,x0:x1]=a[y0-top:y1-top,x0-x:x1-x]; m[y0:y1,x0:x1]=al[y0-top:y1-top,x0-x:x1-x]; return o,m
# 하늘
d=np.hypot((xx-SUN[0])/1.5,yy-SUN[1])
d2=np.hypot((xx-HALO[0])/1.12,yy-HALO[1]); glow=np.maximum(np.exp(-(d/175)**1.25),1.02*np.exp(-(d2/150)**1.5))
sky=hexs('0d0a1c','141029','1d1638','2a1d49','3e2759','5b3263','82435f','ad5f55','d38a55','edbb6c','f8dd98')
t=.10+.80*glow+.05*fbm(3,70)*(1-glow)+.10*(yy/H)*np.clip((xx-250)/400,0,1)
ang=np.arctan2(yy-HALO[1],xx-HALO[0]); r=np.random.default_rng(5); ph=r.uniform(0,6.28,6)
rays=sum(np.cos(ang*k+p) for k,p in zip((7,11,17,23,31,5),ph))/6
t+=.13*rays*np.exp(-d2/230)*np.clip(d2/60,0,1)
t+=.27*np.exp(-((yy-285)/150)**2)*(1-glow)*np.clip(.62+xx/1500,0,1)
C=ramp(t,sky,.9)
st=np.random.default_rng(8)
for _ in range(150):
    x,y=int(st.integers(0,W)),int(st.integers(0,300))
    if glow[y,x]<.10: C[y,x]=[(120,108,160),(180,170,205),(238,226,214)][int(st.integers(0,3))]
# 신: 눈의 자리(왼쪽 x, 오른쪽 x, y — 높이 640으로 지운 그림에서)와 눈빛 색
EYES={'norse_surtr_p2':(162,187,64,'ff9040'),'greek_hades_p2':(145,170,117,'9fd8ff'),'egyptian_isis_phantom':(192,208,104,'9dffc0'),'greek_hades':(181,199,138,'9fd8ff'),'buddhist_mahavairocana':(173,204,130,'ffe39a'),'japanese_shuten_doji':(146,165,106,'ff6a4a'),
'egyptian_osiris':(102,137,72,'9dffb0'),'norse_surtr':(154,179,44,'ff8a3a'),'buddhist_guanyin_p2':(173,192,105,'fff3c8'),
'daoist_jade_emperor_p1':(167,189,144,'ffd870'),'egyptian_ra_horakhty':(96,132,113,'ffd24a'),'japanese_raijin':(164,184,134,'8fc4ff'),'greek_kronos':(152,177,92,'ffd98a')}
def titan(n,h,cx,top,cols,rim='ffd58a',rr=250,s=3.4,flip=False):
    """검은 몸, 빛을 받는 가장자리, 눈빛만 그린다. cols: 몸 위쪽에서 구름 쪽으로 옅어지는 색."""
    global C
    a,al=load(n,h,flip); o,m=put(a,al,cx,top); on=nd.binary_opening(m>.5)|(m>.8)
    C=np.where(on[...,None],ramp(np.clip((yy-top-60)/330,0,1),cols,.9),C)
    k=np.clip(1.25-np.minimum(d,d2)/rr,0,1); R1=hexs(rim)[0]
    edge=on&~nd.binary_erosion(on,border_value=1); e2=on&~nd.binary_erosion(on,iterations=2,border_value=1)
    lit=edge&(k+bay*.5>.42); C[lit]=R1; mid_=edge&~lit; u=np.interp(xx[mid_],[330,430],[.20,.36])[:,None]; C[mid_]=C[mid_]*(1-u*1.4)+R1*u
    C[e2&~edge&(k+bay>.75)]=R1*.8
    x1,x2,ey,col=EYES[n]; w0=al.shape[1]; q=h/640; e=hexs(col)[0]
    s=min(s,(x2-x1)*q*.235)
    for x,side in ((x1,1),(x2,-1)):
        if flip: x,side=w0/q-x,-side
        X,Y=cx-w0/2+x*q,top+ey*q; g=np.exp(-(np.hypot((xx-X)/1.7,yy-Y-(xx-X)*side*.28)/s)**1.2)
        z=g+bay*.10>.10; C[z]=C[z]*.62+e*.30
        z=g+bay*.10>.32; C[z]=e*.80
        z=g>.55; C[z]=e
        z=g>.78; C[z]=e*.25+np.array([255,253,240.])*.75
L1=hexs('0b0818','0d0a1c','120d24','1a1230','261839','3a2145'); L2=hexs('110d24','150f2b','1b1434','251a40','36234c','4c2c56')
L3=hexs('171230','1b1537','221a40','2d204c','3f2958','56345f'); L4=hexs('1d173a','211a41','281f49','342555','462e60','5b3866')
titan('norse_surtr_p2',450,846,36,L4,'d08c74',420,3,True)
for a in [('greek_hades_p2',345,30,182,L4,'8a6a92'),('buddhist_mahavairocana',372,114,148,L4,'8a6a92'),('buddhist_guanyin_p2',390,316,156,L4,'9a7490'),
          ('egyptian_isis_phantom',330,206,182,L3,'8a6a92'),('daoist_jade_emperor_p1',440,412,76,L3,'b87e7c'),('japanese_shuten_doji',360,912,168,L3,'d08c74')]: titan(*a,rr=420,s=3)
titan('egyptian_ra_horakhty',470,502,48,L2,'e0a47a',360,3.2)
titan('japanese_raijin',440,786,54,L2,'e0a47a',360,3.2)
titan('greek_kronos',610,CX,14,L1,s=3.8)
# 구름: 봉우리마다 공처럼 칠한 뭉게구름을 뒤에서 앞으로 겹친다
def bank(seed,base,amp,size,cols,n,dip=0,x0=-60,x1=1020):
    global C
    r=np.random.default_rng(seed); z=np.full((H,W),-1.); top=np.zeros((H,W)); on=np.zeros((H,W),bool)
    xs=np.sort(r.uniform(x0,x1,n)); prof=noise(np.random.default_rng(seed+9),9999,110)[0]
    items=[]
    for x in xs:
        p=prof[int(np.clip(x,0,W-1))]; s=size*r.uniform(.55,1.25); y=base-amp*p+dip*math.exp(-((x-SUN[0])/170)**2)+r.uniform(0,size*.5)
        items.append((y,x,s))
        for _ in range(9): items.append((y+r.uniform(-.62,.8)*s,x+r.uniform(-1.25,1.25)*s,s*r.uniform(.16,.5)))
    wx,wy=fbm(seed+5,13,3,1.1)*size*.17,fbm(seed+6,11,3,1.1)*size*.17; fine=fbm(seed+7,7,2,1.2)
    for y,x,s in sorted(items):
        dx,dy=(xx-x+wx)/1.25,(yy-y+wy); q=np.hypot(dx,dy)/s*(1+.05*fine); m=q<1
        nz=np.sqrt(np.clip(1-q*q,0,1)); lx,ly=SUN[0]-x,SUN[1]-40-y; l=math.hypot(lx,ly)+1
        v=.40*nz+.60*((dx*lx+dy*ly)/(l*s)); top[m]=v[m]; on|=m
    solid=on.copy(); on=nd.binary_closing(np.pad(on,20,mode='edge'),np.hypot(*np.mgrid[-6:7,-6:7])<6.3)[20:-20,20:-20]|on
    hole=(np.cumsum(on,0)>0)&~on|((yy>base+size)&~on)|(on&~solid); top[hole]=.1; on|=hole
    top=np.where(hole,nd.gaussian_filter(top,6),top)+.07*fine
    dep=np.clip((yy-base)/130,0,1); near_l=np.exp(-(np.hypot((xx-SUN[0])/1.7,yy-SUN[1]-60)/190)**2)
    tt=.16-.20*np.clip(1-xx/430,0,1)+.34*top+.46*near_l-.30*dep+.05*fbm(seed+3,22)
    c=ramp(tt,cols,.55); C=np.where(on[...,None],c,C)
cl1=hexs('2a1d49','3e2759','5b3263','82435f','ad5f55','d38a55','edbb6c','f8dd98')
cl2=hexs('1b1434','281b45','3e2759','5b3263','82435f','b3664f','dc9a58','f3cb7e')
cl3=hexs('110c22','19122f','241a42','36234f','512d58','78405a','a65b50')
bank(21,352,22,34,cl1,34,dip=16)
bank(33,398,18,40,cl2,30,dip=18)
bank(47,452,14,44,cl3,26,dip=10)
# 절벽
r=np.random.default_rng(3); jag=noise(np.random.default_rng(12),9999,26)[0]*4+noise(np.random.default_rng(13),9999,7)[0]*1.8
x=np.arange(W); edge_y=np.interp(x,[0,262,350,400,440,520,660,800,890,959],[545,545,520,486,462,452,447,450,440,428])+jag
edge_y=np.round(edge_y); cliff=yy>=edge_y[None]
rk=np.abs(fbm(60,34,4,.55)); gy,gx=np.gradient(nd.gaussian_filter(rk,.8)); rock=.40-3.2*gy-1.6*gx*np.sign(SUN[0]-xx)-.42*np.clip((yy-edge_y[None])/75,0,1)
C=np.where(cliff[...,None],ramp(rock,hexs('07060f','0b0917','110d21','19122d','251938'),.6),C)
lip=cliff&(yy<edge_y[None]+1)&(np.abs(xx-SUN[0])<330); C[lip]=hexs('e6a45c')[0]
lip2=cliff&(yy==edge_y[None]+1)&(np.abs(xx-SUN[0])<190)&(bay>0); C[lip2]=hexs('9a5a4a')[0]
# 풀
for _ in range(170):
    gx=int(r.integers(392,W-1)); gh=int(r.integers(2,7)); y0=int(edge_y[gx]); lean=r.choice([-1,0,1])
    for k in range(gh):
        X=min(W-1,max(0,gx+(lean if k>gh/2 else 0))); C[y0-k,X]=hexs('0b0917')[0] if k<gh-1 else hexs('b5704e')[0]
# 영웅
def hero(n,h,cx,flip=False,sink=2):
    global C
    a,al=load(n,h,flip); w=al.shape[1]; foot=int(edge_y[int(cx)])+sink
    o,m=put(a,al,cx,foot-h); on=m>.5
    L=(o@[.3,.59,.11])/255
    c=ramp(.05+L*.62,hexs('0a0815','120d22','1c1430','2b1c40','43294c'),.35); C=np.where(on[...,None],c,C)
    up=on&~np.roll(on,1,0); side=on&~np.roll(on,-1 if cx<SUN[0] else 1,1)
    C[side|up]=hexs('f0b468')[0]
    s2=on&~side&np.roll(side,-0+(-1 if cx<SUN[0] else 1),1); C[s2&(bay>-.2)]=hexs('a4604c')[0]
for a in [('genghis_khan',112,478),('cleopatra',104,538),('musashi',108,596),('joan_of_arc',120,664),('napoleon',108,728),('yi_sun_sin',112,790,True)]: hero(*a)
img=C.clip(0,255).astype(np.uint8)
Image.fromarray(img).save(OUT,optimize=True)
