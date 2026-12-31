"""The plants' texture array: leaf sprays, fronds, flowers and grass put together from single photographed leaves, and bark.
   python3 tools/real/plants/fetch.py ; python3 tools/real/plants/leaves.py [src=/tmp/plants_src] [out=assets/real/models/plants] [preview.jpg] [layer ...: only these new, the rest as it is]
Writes leaves_albedo.png (RGB, A = cut-out) and leaves_normal.png (RGB = normal, OpenGL, A = shade between the leaves), each a
5 x 4 grid of 512 px layers imported as Texture2DArrays. LAYERS below is the order; trees.py uses the names.
A spray's stem comes in from the middle of the lower edge; fronds stand in the left and right half of their layer."""
import sys,os,math
import numpy as np
from PIL import Image,ImageFilter
from scipy import ndimage as nd
SRC='/tmp/plants_src/'; N=1024; OUT=512
LAYERS=['bark_palm','bark_pine','bark_plane','bark_olive','frond_date','fan','pine','plane','dark','olive','cypress','oleander','bougain','hedge','blade','flowers','grass','scrub','feather','light']
GRID=(5,4)
# single leaves: source, stem and tip in 640ths of the picture (read off a contact sheet)
LEAF={
 'peri_a':('periwinkle',(205,618),(388,512)),'peri_b':('periwinkle',(390,618),(560,512)),'peri_c':('periwinkle',(132,100),(235,105)),'peri_d':('periwinkle',(355,452),(475,450)),
 'pink_a':('periwinkle',(260,308),(260,157)),'pink_b':('periwinkle',(560,495),(560,385)),
 'lance_a':('shrub2',(363,542),(360,205)),'lance_b':('shrub2',(495,523),(440,263)),'lance_c':('shrub2',(590,522),(532,235)),'lance_d':('shrub2',(236,500),(247,268)),
 'grey_a':('shrub4',(192,585),(183,411)),'grey_b':('shrub4',(290,590),(270,450)),'grey_c':('shrub4',(392,562),(370,440)),'grey_d':('shrub4',(87,203),(138,66)),
 'fir_a':('fir',(195,198),(185,32)),'fir_b':('fir',(520,235),(532,25)),'fir_c':('fir',(310,495),(317,257)),'fir_d':('fir',(505,530),(540,290)),
 'pine_a':('pine',(87,280),(85,28)),'pine_b':('pine',(418,295),(598,250)),
 'heart_a':('shrub3',(120,410),(105,202)),'heart_b':('shrub3',(270,220),(243,80)),'heart_c':('shrub3',(342,368),(335,245)),
 'orange_a':('gazania',(117,627),(117,423)),'orange_b':('gazania',(327,623),(327,467)),'lobe':('gazania',(475,420),(182,400)),
 'tuft_a':('bermuda',(410,348),(410,232)),'tuft_b':('bermuda',(235,342),(235,260)),'tuft_c':('bermuda',(70,345),(70,270)),'tuft_d':('bermuda',(250,197),(255,22)),
 'tuft_e':('bermuda',(500,632),(490,428)),'tuft_f':('bermuda',(340,630),(328,440)),'tuft_g':('bermuda',(570,350),(565,208)),
 'blade_a':('grass2',(237,462),(258,165)),'blade_b':('grass2',(607,635),(600,80)),'blade_c':('grass2',(495,610),(195,593)),
 'plane_a':('pot1',(101,600),(120,452)),'point_a':('shrub1',(382,255),(370,12)),'point_b':('shrub1',(520,490),(550,253)),'point_c':('shrub1',(233,512),(215,263)),'point_d':('shrub1',(527,222),(505,85)),
 'isl_a':('island',(176,250),(176,14)),'isl_b':('island',(382,230),(378,35)),'isl_c':('island',(55,620),(52,405)),'isl_d':('island',(62,255),(57,14)),
 'sea_a':('searsia_l',(105,245),(28,135)),'sea_b':('searsia_l',(198,250),(120,152)),'sea_c':('searsia_l',(240,238),(310,150)),'sea_d':('searsia_l',(335,125),(363,20)),
 'jac':('jacaranda',(105,145),(625,140)),'oth_a':('othonna',(205,24),(355,24)),'daisy':('ursinia',(400,310),(400,125)),
 'fern_a':('fern',(247,480),(238,18)),'fern_b':('fern',(385,310),(388,20)),
}
_src={}; _spr={}
def lin(a): return np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
def srgb(a): a=np.clip(a,0,1); return np.where(a<=.0031308,a*12.92,1.055*a**(1/2.4)-.055)
def source(n):
    if n not in _src:
        d=lin(np.asarray(Image.open(SRC+n+'_d.jpg').convert('RGB')).astype(np.float32)/255); m=np.asarray(Image.open(SRC+n+'_n.jpg').convert('RGB')).astype(np.float32)/127.5-1
        a=np.asarray(Image.open(SRC+n+'_a.png')).astype(np.float32); a=a[...,0] if a.ndim==3 else a; a/=65535. if a.max()>255 else 255.
        _src[n]=(d,m,a,nd.label(a>.5)[0])
    return _src[n]
def sprite(k):
    """The leaf upright: rgb linear, normal, alpha; stem at the bottom middle, tip at the top middle, as (h, w, 7) and its stem and tip rows."""
    if k in _spr: return _spr[k]
    n,s,t=LEAF[k]; d,m,a,L=source(n); q=d.shape[0]/640; s=np.array(s)*q; t=np.array(t)*q
    ids=[L[int(np.clip(y,0,L.shape[0]-1)),int(np.clip(x,0,L.shape[1]-1))] for x,y in (s+(t-s)*f for f in np.linspace(.03,.97,60))]; ids=[i for i in ids if i]
    i=max(set(ids),key=ids.count); mask=(L==i)
    ys,xs=np.nonzero(mask); pad=6; y0,y1,x0,x1=max(ys.min()-pad,0),min(ys.max()+pad,L.shape[0]),max(xs.min()-pad,0),min(xs.max()+pad,L.shape[1])
    A=np.where(nd.binary_dilation(mask,iterations=2),a,0)[y0:y1,x0:x1]; rgb=d[y0:y1,x0:x1]; nor=m[y0:y1,x0:x1]
    # colour bled outwards, so that no background shows at the edge
    solid=A>.75; ix=nd.distance_transform_edt(~solid,return_indices=True)[1]; rgb=rgb[ix[0],ix[1]]; nor=nor[ix[0],ix[1]]
    p=np.dstack([rgb*A[...,None],nor*A[...,None],A]); s=s-(x0,y0); t=t-(x0,y0)
    _spr[k]=(p,s,t); return _spr[k]
class Canvas:
    def __init__(self,seed): self.rgb=np.zeros((N,N,3),np.float32); self.nor=np.zeros((N,N,3),np.float32); self.nor[...,2]=1; self.a=np.zeros((N,N),np.float32); self.ao=np.ones((N,N),np.float32); self.r=np.random.default_rng(seed)
    def put(self,k,x,y,ang,length,width=1.0,tint=(1,1,1),tilt=(0,0),flip=False,shadow=.45,recolor=None):
        """Leaf k with its stem at (x, y), pointing at ang (0 = up, clockwise), `length` px long, `width` its foreshortening."""
        p,s,t=sprite(k); v=t-s; L0=np.hypot(*v); th=math.atan2(v[0],-v[1]) # the way it points in the picture
        sc=length/L0
        # canvas -> leaf's own axes (u across, w along) -> picture
        R=int(max(p.shape[:2])*sc*1.5)+4; cx0,cx1,cy0,cy1=max(int(x-R),0),min(int(x+R),N),max(int(y-R),0),min(int(y+R),N)
        if cx1<=cx0 or cy1<=cy0: return
        X,Y=np.meshgrid(np.arange(cx0,cx1)+.5-x,np.arange(cy0,cy1)+.5-y); ca,sa=math.cos(ang),math.sin(ang)
        u=(X*ca+Y*sa)/(sc*width)*(-1 if flip else 1); w=(X*sa-Y*ca)/sc
        ct,st=math.cos(th),math.sin(th); PX=s[0]+u*ct+w*st; PY=s[1]+u*st-w*ct
        blur=max(.5/sc-.5,0); q=p if blur<.2 else np.dstack([nd.gaussian_filter(p[...,c],blur) for c in range(7)])
        o=np.stack([nd.map_coordinates(q[...,c],[PY-.5,PX-.5],order=1,mode='constant') for c in range(7)],-1)
        A=np.clip(o[...,6],0,1); e=np.maximum(o[...,6],1e-4)[...,None]; rgb=o[...,:3]/e; nor=o[...,3:6]/e
        # normal: picture -> leaf axes -> canvas (y up)
        nx,ny=nor[...,0]*ct-nor[...,1]*st*-1*-1,nor[...,1]*ct+nor[...,0]*st
        if flip: nx=-nx
        cx,cy=nx*ca+ny*sa,-nx*sa+ny*ca; M=np.dstack([cx+tilt[0],cy+tilt[1],np.maximum(nor[...,2],.2)]); M/=np.linalg.norm(M,axis=2,keepdims=True)
        if recolor is not None: lum=rgb@np.array([.3,.6,.1]); rgb=lum[...,None]/max(float(np.average(lum,weights=A+1e-6)),1e-4)*np.array(recolor)
        S=np.s_[cy0:cy1,cx0:cx1]
        if shadow>0:
            sh=nd.gaussian_filter(np.roll(A,(int(length*.05)+2,int(length*.03)+1),(0,1)),max(length*.05,2)); self.ao[S]*=1-shadow*sh*(1-A)
        self.ao[S]=self.ao[S]*(1-A)+A
        B=A[...,None]; self.rgb[S]=self.rgb[S]*(1-B)+rgb*np.array(tint)*B; self.nor[S]=self.nor[S]*(1-B)+M*B; self.a[S]=np.maximum(self.a[S],A)
    def twig(self,pts,w0,w1,col):
        P=np.array(pts,float); X,Y=np.meshgrid(np.arange(N)+.5,np.arange(N)+.5); L=np.cumsum([0]+[np.hypot(*(b-a)) for a,b in zip(P,P[1:])])
        for i,(a,b) in enumerate(zip(P,P[1:])):
            r0=w0+(w1-w0)*L[i]/L[-1]; lo=np.minimum(a,b)-r0-3; hi=np.maximum(a,b)+r0+3; S=np.s_[max(int(lo[1]),0):max(int(hi[1]),0),max(int(lo[0]),0):max(int(hi[0]),0)]
            x,y=X[S],Y[S]
            if x.size==0: continue
            d=b-a; f=np.clip(((x-a[0])*d[0]+(y-a[1])*d[1])/max(d@d,1e-6),0,1); r=w0+(w1-w0)*(L[i]+f*(L[i+1]-L[i]))/L[-1]; dx=x-a[0]-f*d[0]; dy=y-a[1]-f*d[1]; q=np.hypot(dx,dy)
            A=np.clip(r-q+.5,0,1); B=A[...,None]; nn=np.dstack([dx/np.maximum(r,1),-dy/np.maximum(r,1),np.full(x.shape,.8)]); nn/=np.linalg.norm(nn,axis=2,keepdims=True)
            self.rgb[S]=self.rgb[S]*(1-B)+np.array(col)*B; self.nor[S]=self.nor[S]*(1-B)+nn*B; self.a[S]=np.maximum(self.a[S],A); self.ao[S]=self.ao[S]*(1-A)+A
    def done(self,cover=None):
        rgb=self.rgb*(0.55+0.45*self.ao[...,None])
        solid=self.a>.6
        if solid.any() and not solid.all(): ix=nd.distance_transform_edt(~solid,return_indices=True)[1]; rgb=rgb[ix[0],ix[1]]; nor=self.nor[ix[0],ix[1]]; ao=self.ao[ix[0],ix[1]]
        else: nor,ao=self.nor,self.ao
        def down(x,mode=Image.BOX):
            x=x.reshape(N,N,-1); return x.reshape(OUT,N//OUT,OUT,N//OUT,-1).mean((1,3))
        n=down(nor); n/=np.maximum(np.linalg.norm(n,axis=2,keepdims=True),1e-4); al=down(self.a)[...,0]
        return np.dstack([srgb(down(rgb)),al]),np.dstack([n*.5+.5,down(ao)[...,0]])

def jitter(r,base,s=.12): return tuple(np.array(base)*(1+r.normal(0,s)+r.normal(0,s*.35,3)))
def spray(seed,leaves,n,size,tint=(1,1,1),bark=(.16,.12,.08),width=(.55,1),spread=1.0,fill=.44,twigs=7,droop=0.0,flowers=None,recolor=None,js=.14):
    """A branch end seen from the side: twigs fanning out of the stem, leaves along them, some towards the eye."""
    c=Canvas(seed); r=c.r; tips=[]
    for k in range(twigs):
        a=(k/(max(twigs-1,1))-.5)*2.5*spread+r.normal(0,.12); L=N*(fill+.12*r.random())*(1-.22*abs(a)/1.4); p=np.array([N*.5,N*.985]); d=a*.35; pts=[p.copy()]
        for q in range(9):
            d+=(a-d)*.35+r.normal(0,.05); p=p+np.array([math.sin(d),-math.cos(d)+droop*q*.08])*L*1.9/9; pts.append(p.copy())
        tips.append(pts)
    for pts in tips: c.twig(pts,6,1.6,bark)
    order=[]
    for pts in tips:
        for q in range(n):
            f=(q+r.random())/n; f=.12+.88*f; i=min(int(f*9),8); g=f*9-i; p=pts[i]*(1-g)+pts[i+1]*g; d=pts[i+1]-pts[i]; order.append((f+r.random()*.5,p,math.atan2(d[0],-d[1]),q))
    order.sort(key=lambda o:o[0])
    for z,p,a,q in order:
        k=leaves[r.integers(len(leaves))]; s=size*(.75+.5*r.random()); side=(1 if q%2 else -1)*(.35+.9*r.random())
        c.put(k,p[0],p[1],a+side,s,width[0]+(width[1]-width[0])*r.random(),jitter(r,tint,js),(r.normal(0,.28),r.normal(0,.28)+.1),bool(r.integers(2)),recolor=recolor if recolor is None else tuple(np.array(recolor)*(1+r.normal(0,.12,3)*.6)))
    if flowers:
        kinds,nf,sf,rc=flowers
        for q in range(nf):
            pts=tips[r.integers(len(tips))]; p=pts[r.integers(4,10)]+r.normal(0,N*.05,2); c.put(kinds[r.integers(len(kinds))],p[0],p[1]+sf*.5,r.random()*6.28,sf*(.8+.4*r.random()),.6+.4*r.random(),jitter(r,(1,1,1),.08),(r.normal(0,.3),r.normal(0,.3)),recolor=rc[r.integers(len(rc))] if rc else None)
    return c.done()
def bark(n,tint=(1,1,1),sat=1.0,rot=False,span=1.0):
    d=Image.open(SRC+n+'_d.jpg').convert('RGB'); m=Image.open(SRC+n+'_n.jpg').convert('RGB'); a=Image.open(SRC+n+'_r.jpg').convert('RGB')
    D=lin(np.asarray(d.resize((OUT,OUT),Image.LANCZOS)).astype(np.float32)/255); l=(D@np.array([.2126,.7152,.0722]))[...,None]; D=(l+(D-l)*sat)*np.array(tint)
    return np.dstack([srgb(D),np.ones((OUT,OUT))]),np.dstack([np.asarray(m.resize((OUT,OUT),Image.LANCZOS)).astype(np.float32)/255,np.asarray(a.resize((OUT,OUT),Image.LANCZOS)).astype(np.float32)[...,0]/255])
def fronds():
    """Two date palm fronds, stem at the lower edge: leaflets like blades of grass on both sides of the rib, longest in the middle."""
    c=Canvas(41); r=c.r
    for h,(x,tint) in enumerate([(N*.25,(.62,.78,.55)),(N*.75,(.80,.88,.55))]):
        items=[]
        for q in range(66):
            f=q/65; y=N*(.985-.93*f); env=(min(f/.10,1)*.55+.45)*(1-.62*max(f-.55,0)/.45)
            for s in (-1,1):
                a=s*(1.15-.85*f+r.normal(0,.05)); items.append((r.random(),x,y,a,N*.225*env*(.92+.16*r.random()),s))
        items.sort(key=lambda o:o[0])
        for _,x0,y,a,L,s in items: c.put(['blade_a','blade_a','blade_b'][r.integers(3)],x0,y,a,min(L,N*.245/max(abs(math.sin(a)),.3)),1.05,jitter(r,tint,.13),(s*.25+r.normal(0,.12),r.normal(0,.1)),shadow=.3)
        c.twig([(x,N*.999),(x,N*.5),(x,N*.06)],7,1.5,(.30,.30,.12))
    return c.done()
def fan():
    c=Canvas(42); r=c.r; o=(N*.5,N*.60)
    c.twig([(N*.5,N*.999),(N*.5,N*.6)],8,7,(.22,.26,.09))
    it=[(abs(k)*.001+r.random()*.3,k) for k in range(-23,24)]; it.sort()
    for _,k in it:
        a=k/23*2.55; L=N*(.50-.10*abs(a)/2.55)*(.95+.1*r.random()); L=min(L,N*.485/max(abs(math.sin(a)),.4)) if abs(a)<1.6 else L*.86
        c.put(['blade_a','blade_a','blade_b'][r.integers(3)],o[0]+math.sin(a)*8,o[1]-math.cos(a)*8,a+r.normal(0,.02),L,2.9,jitter(r,(.60,.80,.45),.10),(math.cos(a)*.35*(1 if k%2 else -1),math.sin(a)*.2),shadow=.35)
    return c.done()
def pine():
    c=Canvas(43); r=c.r; tips=[]
    for k in range(9):
        a=(k/8-.5)*2.3; L=N*(.68-.16*abs(a)); p=np.array([N*.5,N*.98]); pts=[p+(np.array([math.sin(a*f**.7),-math.cos(a*f**.7)])*L*f*1.25) for f in np.linspace(0,1,7)]; c.twig(pts,6,3,(.11,.08,.055)); tips.append(pts)
    it=[]
    for pts in tips:
        for q in range(9): i=r.uniform(1.0,6.0); j=min(int(i),5); p=pts[j]*(1-(i-j))+pts[j+1]*(i-j); d=pts[j+1]-pts[j]; it.append((i+r.random(),p,math.atan2(d[0],-d[1])))
    it.sort(key=lambda o:o[0])
    for z,p,a in it: c.put(['pine_a','pine_b'][r.integers(2)],p[0],p[1],a+r.normal(0,.55),N*(.24+.08*r.random()),.9+.3*r.random(),jitter(r,(.75,1.12,.62),.14),(r.normal(0,.3),r.normal(0,.3)+.15),bool(r.integers(2)),recolor=None)
    return c.done()
def cypress():
    c=Canvas(44); r=c.r; it=[(r.random(),r.uniform(.12,.88),r.uniform(.25,1.0)) for _ in range(90)]; it.sort(key=lambda o:-o[2]+o[0]*.3)
    for z,x,y in it: c.put(['fir_c','fir_b','fir_d'][r.integers(3)],x*N,y*N,(x-.5)*.7+r.normal(0,.22),N*(.26+.1*r.random()),.55+.2*r.random(),jitter(r,(.62,.85,.6),.15),(r.normal(0,.3),r.normal(0,.2)+.1),bool(r.integers(2)))
    return c.done()
def hedge():
    c=Canvas(45); r=c.r
    for q in range(1500):
        k=['isl_a','isl_b','peri_c','peri_d'][r.integers(4)]; c.put(k,r.uniform(.02,.98)*N,r.uniform(.02,.98)*N,r.random()*6.28,N*(.055+.03*r.random()),.6+.4*r.random(),jitter(r,(.62,.85,.6),.2),(r.normal(0,.4),r.normal(0,.4)),shadow=.5)
    return c.done()
def blade():
    """An agave's leaf, upright: grey-green, paler edges with small dark teeth, a dark thorn; fills the layer's width."""
    c=Canvas(46); y,x=np.mgrid[0:N,0:N]/N; r=c.r; u=np.abs(x-.5)*2; n=nd.gaussian_filter(r.random((N,N)),(60,5)); n=(n-n.mean())/n.std()
    base=np.array([.155,.235,.165])*(1+.10*n[...,None]); edge=np.clip((u-.80)/.2,0,1)[...,None]; base=base*(1-edge)+np.array([.36,.36,.17])*edge
    tip=np.clip((.04-y)/.04,0,1)[...,None]; base=base*(1-tip)+np.array([.05,.03,.02])*tip; c.rgb[:]=base; c.a[:]=1
    c.nor[...,0]=(x-.5)*.9; c.nor[...,1]=0; c.nor/=np.linalg.norm(c.nor,axis=2,keepdims=True); return c.done()
def flowers():
    """Four little beds, one a quarter: orange, pink, red and white-yellow, over their leaves."""
    c=Canvas(47); r=c.r; h=N/2
    for q,(fl,rc,ls) in enumerate([(['orange_a','daisy'],None,['lobe']),(['pink_a','pink_b'],None,['peri_a','peri_b']),(['pink_a','heart_c'],(.55,.02,.02),['heart_b','point_d']),(['daisy','orange_b'],(.85,.80,.55),['peri_c','peri_d'])]):
        ox,oy=(q%2)*h,(q//2)*h; it=sorted([(r.uniform(.45,1.0),r.uniform(.12,.88)) for _ in range(120)])
        for y,x in it: c.put(ls[r.integers(len(ls))],ox+x*h,oy+min(y,.99)*h,r.normal(0,.7),h*(.16+.08*r.random()),.7+.3*r.random(),jitter(r,(.8,.95,.7),.18),(r.normal(0,.3),r.normal(0,.3)+.2))
        for k in range(34):
            x,y=r.uniform(.14,.86),r.uniform(.16,.74); s=h*(.10+.05*r.random()); c.twig([(ox+x*h,oy+y*h),(ox+x*h+r.normal(0,6),oy+min(y+.25,.98)*h)],2,2,(.10,.16,.05))
            c.put(fl[r.integers(len(fl))],ox+x*h,oy+y*h+s*.5,r.normal(0,.5),s,.75+.25*r.random(),jitter(r,(1,1,1),.07),(r.normal(0,.25),.35+r.normal(0,.2)),recolor=rc,shadow=.3)
    # keep the quarters apart
    g=N//64
    for a in (0,N//2-g): c.a[a:a+g*(1 if a==0 else 2)]=0; c.a[:,a:a+g*(1 if a==0 else 2)]=0
    c.a[-g:]=0; c.a[N//2-g:N//2]=0; c.a[:,-g:]=0
    return c.done()
def grass():
    """Upper half: a lawn's edge, short; lower half: tall wild grass, half dry. Both the layer's full width, standing on their lower edge."""
    c=Canvas(48); r=c.r; h=N/2
    for k in range(230): c.put('tuft_'+'abcdefg'[r.integers(7)],r.uniform(.03,.97)*N,h-4,r.normal(0,.22),h*(.35+.5*r.random()**1.5),1.0,jitter(r,(.80,1.10,.55),.18),(r.normal(0,.25),.3),bool(r.integers(2)),shadow=.35)
    for k in range(260):
        dry=r.random()<.5; c.put(['blade_a','blade_b','blade_c','tuft_d','tuft_e'][r.integers(5)],r.uniform(.05,.95)*N,N-3,r.normal(0,.25),h*(.45+.5*r.random()),1.1,jitter(r,(1.5,1.15,.55) if dry else (.95,1.0,.6),.16),(r.normal(0,.25),.25),bool(r.integers(2)),shadow=.3)
    c.a[:4]=0; c.a[int(h)-3:int(h)+6]=0; return c.done()
def make(name):
    return {'bark_palm':lambda:bark('bark_palm',(.50,.43,.36),.8),'bark_pine':lambda:bark('bark_pine',(1.05,.98,.92),.8),'bark_plane':lambda:bark('bark_plane',(1.9,1.9,1.75),.75),'bark_olive':lambda:bark('bark_olive',(.85,.85,.92),.45),
     'frond_date':fronds,'fan':fan,'pine':pine,'cypress':cypress,'hedge':hedge,'blade':blade,'flowers':flowers,'grass':grass,
     'plane':lambda:spray(51,['plane_a'],7,N*.17,(.66,.95,.60),(.20,.17,.11),(.6,1),fill=.42),
     'dark':lambda:spray(52,['isl_a','isl_b','isl_c','peri_a','peri_b'],13,N*.15,(.55,.80,.55),(.13,.10,.07),(.45,.95),twigs=9),
     'olive':lambda:spray(53,['lance_a','lance_b','lance_c','grey_a','grey_d'],17,N*.135,(.62,.72,.58),(.17,.14,.10),(.4,.85),twigs=10),
     'oleander':lambda:spray(54,['lance_a','lance_b','lance_c'],13,N*.20,(.36,.60,.34),(.16,.15,.08),(.45,.8),twigs=8,flowers=(['pink_a','pink_b'],44,N*.085,[(.80,.16,.30),(.85,.28,.42),(.80,.55,.60)])),
     'bougain':lambda:spray(55,['heart_a','heart_b','heart_c'],22,N*.105,(1,1,1),(.13,.10,.06),(.5,1),twigs=9,recolor=(.46,.025,.20)),
     'scrub':lambda:spray(56,['sea_a','sea_b','sea_c','sea_d','grey_b'],19,N*.09,(.62,.78,.52),(.17,.13,.10),(.45,.95),twigs=10),
     'feather':lambda:spray(57,['jac'],3,N*.46,(.85,1.0,.7),(.2,.17,.1),(.8,1),twigs=6),
     'light':lambda:spray(58,['point_a','point_b','point_c','point_d'],11,N*.13,(.75,.9,.7),(.18,.14,.09),(.5,1),twigs=9)}[name]()
def main(out,prev=None,only=()):
    os.makedirs(out,exist_ok=True); W,H=GRID; A=np.zeros((H*OUT,W*OUT,4),np.float32); M=np.zeros_like(A)
    if only: A,M=[np.asarray(Image.open(f'{out}/leaves_{n}.png').resize((W*OUT,H*OUT),Image.BICUBIC)).astype(np.float32)/255 for n in('albedo','normal')]
    A,M=A.copy(),M.copy()
    for k,n in enumerate(LAYERS):
        if only and n not in only: continue
        a,m=make(n); y,x=(k//W)*OUT,(k%W)*OUT; A[y:y+OUT,x:x+OUT]=a; M[y:y+OUT,x:x+OUT]=m; s=a[...,3]>.5; print(k,n,'covers %.0f%%'%(s.mean()*100),'colour',lin(a[...,:3][s]).mean(0).round(3),flush=True)
    for n,d in(('albedo',A),('normal',M)):
        p=f'{out}/leaves_{n}.png'; i=Image.fromarray((np.clip(d,0,1)*255+.5).astype(np.uint8)); (i if n=='albedo' else i.resize((W*OUT//2,H*OUT//2),Image.BOX)).save(p,optimize=True)  # (v8.3: the normals at half the size)
        print(p,os.path.getsize(p)//1024,'KB')
        open(p+'.import','w').write(f'''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://{os.path.relpath(p,'.')}"

[params]

compress/mode=2
compress/high_quality=true
compress/channel_pack=0
mipmaps/generate=true
slices/horizontal={W}
slices/vertical={H}
''')
    if prev:
        bg=np.array([.45,.55,.72]); rgb=A[...,:3]*A[...,3:]+bg*(1-A[...,3:]); Image.fromarray((np.hstack([rgb,M[...,:3]])[::2,::2]*255).astype(np.uint8)).save(prev,quality=90)
if __name__=='__main__':
    a=sys.argv[1:]; SRC=(a[0].rstrip('/')+'/') if a else SRC; main(a[1] if len(a)>1 else 'assets/real/models/plants',a[2] if len(a)>2 else None,a[3:])
