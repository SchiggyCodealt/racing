"""The landmarks' materials: one texture array, so that a whole building (or yacht) is a single surface.
   python3 tools/real/landmarks/textures.py <folder for the downloads>       (from the project's root)
Writes assets/real/tex/tr_landmarks/: albedo.png and nr.png, 5 x 5 layers of 512 px each (nr: R, G = normal,
B = roughness), and cut.png (railings, alpha). The layers' names and numbers are in kit.py (LAYERS).
Photos: Poly Haven (CC0), see assets/real/CREDITS.landmarks.md; the rest is drawn here."""
import os,sys,math,random
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
from scipy import ndimage as nd
sys.path.insert(0,'tools/site'); sys.path.insert(0,os.path.dirname(__file__))
from polyhaven import get,api
from kit import LAYERS,TILE
N=512; SRC=sys.argv[1] if len(sys.argv)>1 else '/tmp/landmarks_src'; OUT='assets/real/tex/tr_landmarks/'
os.makedirs(SRC,exist_ok=True); os.makedirs(OUT,exist_ok=True)
rng=np.random.default_rng(7); random.seed(7)

def photo(i):
    """albedo (0..1, 1024 px), normal, roughness of a Poly Haven texture"""
    r=[]
    for key,n in(('Diffuse','albedo'),('nor_gl','normal'),('arm','arm')):
        p='%s/%s_%s.jpg'%(SRC,i,n)
        if not os.path.exists(p): open(p,'wb').write(get(api('files/'+i)[key]['1k']['jpg']['url']))
        r.append(np.asarray(Image.open(p).convert('RGB').resize((1024,1024)),dtype=np.float32)/255)
    return r[0],r[1],r[2][...,1]
def small(a): return np.asarray(Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).resize((N,N),Image.LANCZOS),dtype=np.float32)/255
def neutral(a,mean,sat=0.0,contrast=1.0):
    """an albedo brought to a mean brightness, with less colour: the tint of the vertices gives the colour"""
    g=a.mean(2,keepdims=True); a=g+(a-g)*sat; m=a.mean((0,1),keepdims=True); m=m.mean()*(1-(1 if sat<1 else 0))+m.mean()
    return np.clip(a.mean()*0+ (a-a.mean())*contrast*(mean/max(a.mean(),1e-3))+mean,0,1)
def noise(size=N,octaves=5,first=4):
    """tileable noise 0..1"""
    o=np.zeros((size,size)); amp=1.0
    for k in range(octaves):
        n=first*2**k
        if n>size: break
        g=rng.random((n,n)); g=np.pad(g,((2,2),(2,2)),mode='wrap')
        z=nd.zoom(g,size/n,order=3,mode='grid-wrap',grid_mode=True); c=int(2*size/n); o+=amp*z[c:c+size,c:c+size]; amp*=0.5
    return (o-o.min())/(o.max()-o.min())
def from_height(h,strength=2.0):
    gx=(np.roll(h,-1,1)-np.roll(h,1,1))*strength; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*strength
    n=np.dstack([-gx,gy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True); return n*0.5+0.5
def flat(): return np.dstack([np.full((N,N),0.5),np.full((N,N),0.5),np.ones((N,N))])
def rgb(c,s=1.0): return np.ones((N,N,3))*np.array(c)*s
def add_normal(a,b): return np.clip(np.dstack([a[...,0]+b[...,0]-0.5,a[...,1]+b[...,1]-0.5,a[...,2]]),0,1)
A={};NR={}
def put(name,al,nm,ro): A[name]=np.clip(al,0,1); NR[name]=np.dstack([np.clip(nm[...,0],0,1),np.clip(nm[...,1],0,1),np.clip(ro if isinstance(ro,np.ndarray) else np.full((N,N),ro),0,1)])
def put_photo(name,i,mean,sat=0.0,contrast=1.0,rough=1.0):
    a,n,r=photo(i); put(name,neutral(small(a),mean,sat,contrast),small(n),small(np.dstack([r]*3))[...,0]*rough)

put_photo('plaster','painted_plaster_wall',0.80,0.0,1.1)
put_photo('stone','plastered_wall',0.80,0.0,1.2)
a,n,r=photo('roof_slates_03'); put('slate',neutral(small(a[130:]),0.50,0.5,1.15),small(n[130:]),0.8)      # without the ridge at its top
put_photo('concrete','concrete_wall_008',0.78,0.0,1.2)
put_photo('gravel','gravel_floor_02',0.62,0.3,0.8)
put_photo('blocks','sandstone_blocks_05',0.66,0.5,0.9)
put_photo('rubble','castle_wall_varriation',0.56,0.5,0.9)
a,n,r=photo('clay_roof_tiles_02'); a=small(a); g=a.mean(2,keepdims=True); a=g+(a-g)*0.62; put('clay',a*(0.42/a.mean())*np.array([1.06,1.0,0.95]),small(n),0.9)
a,n,r=photo('leafy_grass'); a=small(a); g=a.mean(2,keepdims=True); put('grass',np.clip(g/g.mean()*np.array([0.17,0.24,0.075])*1.0+(a-g)*0.3,0,1),small(n),0.95)
# ashlar: four courses of blocks with recessed joints, 2.4 m a tile, over a sandstone photo
a,n,r=photo('sandstone_blocks_04'); h=np.ones((N,N)); shade=np.ones((N,N))
for c in range(4):
    y=c*128; h[(y-3)%N:(y-3)%N+6 if (y-3)%N+6<=N else N]=0; h[:3]=0
    off=128 if c%2 else 0
    for k in range(2):
        x=(off+k*256)%N; h[y:y+128,max(x-3,0):x+3]=0
        if x==0: h[y:y+128,-3:]=0
        s=1+0.10*(random.random()-0.5)*2; xs=np.arange(x,x+256)%N; shade[y:y+128][:,xs]*=s
h=nd.gaussian_filter(h,1.2,mode='wrap'); al=neutral(small(a),0.78,0.15,0.55)*shade[...,None]*(0.62+0.38*h[...,None])
put('ashlar',al,add_normal(small(n),from_height(h,2.6)),0.88)
# copper patina: seams every 0.5 m, streaks, brown where the rain doesn't wash
s=noise(first=8); st=nd.gaussian_filter(rng.random((N,N)),(60,1.2),mode='wrap'); st=(st-st.min())/(st.max()-st.min()); x=np.arange(N)
seam=np.minimum(np.abs((x%128)-64),64); hs=np.tile(np.exp(-(seam/3.0)**2),(N,1)); k=np.clip(0.55*s+0.6*st-0.15,0,1)[...,None]
al=np.array([0.27,0.46,0.38])*(1-k)+np.array([0.52,0.70,0.60])*k; al=al*(1-0.25*nd.shift(hs,(0,4),mode='wrap'))[...,None]
put('copper',al,from_height(hs*1.2+0.15*s,2.2),0.62+0.2*(1-k[...,0]))
# gelcoat and paint: nearly nothing, a little waviness
w=noise(first=3,octaves=3); put('gelcoat',rgb([1,1,1],0.86)*(0.985+0.03*w[...,None]),from_height(w,0.8),0.16+0.08*noise())
# teak deck: planks of 60 mm with black caulking, 1 m a tile (16 planks along x)
a,n,r=photo('teak_veneer'); t=small(a); al=np.zeros((N,N,3)); hh=np.ones((N,N))
for p in range(16):
    y=p*32; src=np.roll(t,(random.randrange(N),random.randrange(N)),(0,1))[y:y+32]; f=0.9+0.22*random.random(); al[y:y+32]=src*f
    al[y:y+3]=0.05; hh[y:y+3]=0
g=al.mean(2,keepdims=True); al=g+(al-g)*0.75; al=al*(0.40/al.mean()); put('teak',al,from_height(hh,1.0),0.65)
# dark glass strips of yachts: 3 m a tile, three panes
v=np.linspace(0,1,N)[:,None]; al=rgb([0.018,0.024,0.03])*(1.6-v[...,None]); hh=np.ones((N,N)); ro=np.full((N,N),0.05)
for x0 in (0,171,341): al[:,x0:x0+4]=0.02; hh[:,x0:x0+4]=0.4; ro[:,x0:x0+4]=0.4
put('ship_glass',al,from_height(nd.gaussian_filter(hh,1),0.7),ro)

FONT='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
def room(d,x,y,w,h,curtain,warm=0.0,seed=0):
    """what is seen through a pane: a dark room, its ceiling, curtains at the sides"""
    r=random.Random(seed); im=np.zeros((h,w,3)); yy=np.linspace(0,1,h)[:,None]
    base=np.array([0.055,0.062,0.072])*(1.35-0.7*yy); im[:]=base[:,None,:] if base.ndim==2 else base
    im+=np.array([0.05,0.035,0.018])*warm
    if curtain>0:
        cw=int(w*curtain); xs=np.arange(w)
        for side in(0,1):
            m=(xs<cw) if side==0 else (xs>=w-cw); fold=0.5+0.5*np.sin(xs*0.55+r.random()*6)+0.25*np.sin(xs*1.3+r.random()*6)
            c=np.array([0.60,0.57,0.50])*(0.45+0.42*fold)[:,None]; im[:,m]=(im[:,m]*0.15+c[m][None]*0.85*(0.75+0.25*yy[...,None]))
    d[y:y+h,x:x+w]=im
def window_cell(al,hh,ro,x0,y0,w,h,kind,seed):
    """one French window: frame, two leaves, glazing bars, fanlight; kind picks the variant"""
    r=random.Random(seed); fr=np.array([0.80,0.78,0.72]); al[y0:y0+h,x0:x0+w]=fr*0.9; hh[y0:y0+h,x0:x0+w]=1.0; ro[y0:y0+h,x0:x0+w]=0.55
    m=int(w*0.055); top=int(h*0.22); leaf=(w-3*m)//2
    def pane(px,py,pw,ph,cur):
        room(al,px,py,pw,ph,cur,0.6 if kind==1 else 0.1,seed+px); hh[py:py+ph,px:px+pw]=0.0; ro[py:py+ph,px:px+pw]=0.06
    cur={0:0.55,1:0.25,2:0.8,3:0.0}[kind]
    for i in(0,1):
        px=x0+m+i*(leaf+m); pane(px,y0+top+m//2,leaf,h-top-m-int(h*0.10),0)
        rx=px; cw=int(leaf*cur)
        if cw>0:                                             # one curtain at the outer side of each leaf
            xs=np.arange(cw); f=0.5+0.5*np.sin(xs*0.42+r.random()*6); c=np.array([0.66,0.62,0.54])*(0.42+0.45*f)[:,None]
            a0=rx if i==0 else rx+leaf-cw; al[y0+top+m//2:y0+h-m//2-int(h*0.10),a0:a0+cw]=c[None]*np.linspace(0.75,1,h-top-m-int(h*0.10))[:,None,None]
        for b in range(1,3):                                 # glazing bars
            by=y0+top+int((h-top-int(h*0.1))*b/3); al[by-1:by+2,px:px+leaf]=fr*0.85; hh[by-1:by+2,px:px+leaf]=0.8; ro[by-1:by+2,px:px+leaf]=0.55
    for i in(0,1): pane(x0+m+i*(leaf+m),y0+m,leaf,top-m-m//2,0)
# windows A: 2 x 2 French windows of the Belle Epoque (drawn at double size)
def cells(name,fn):
    M=N*2; al=np.zeros((M,M,3)); hh=np.zeros((M,M)); ro=np.full((M,M),0.3)
    for i in range(4): fn(al,hh,ro,(i%2)*N,(i//2)*N,N,N,i,31+i)
    put(name,small(al),from_height(small(np.dstack([nd.gaussian_filter(hh,1.0)]*3))[...,0],1.6),small(np.dstack([ro]*3))[...,0])
cells('win_a',window_cell)
def modern_cell(al,hh,ro,x0,y0,w,h,kind,seed):
    """sliding balcony doors: two wide panes in slim frames; curtains, blinds or a lit room behind"""
    r=random.Random(seed); fr=np.array([0.62,0.62,0.60]) if kind%2==0 else np.array([0.16,0.15,0.14]); al[y0:y0+h,x0:x0+w]=fr; hh[y0:y0+h,x0:x0+w]=1; ro[y0:y0+h,x0:x0+w]=0.45
    m=11; half=(w-3*m)//2
    for i in(0,1):
        px=x0+m+i*(half+m); room(al,px,y0+m,half,h-2*m,[0.0,0.35,0.9,0.0][(kind+i)%4],0.5*(kind==3),seed*7+i); hh[y0+m:y0+h-m,px:px+half]=0; ro[y0+m:y0+h-m,px:px+half]=0.05
        if kind==3 and i==0:
            for b in range(y0+m,y0+m+int(h*0.55),9): al[b:b+6,px:px+half]=np.array([0.55,0.53,0.48])*(0.8+0.2*r.random())
cells('win_b',modern_cell)
def tall_cell(al,hh,ro,x0,y0,w,h,kind,seed):
    """big arched windows and doors: 0, 1: an arched window's glazing (the wall cuts the arch), 2: glazed doors, 3: shop window"""
    r=random.Random(seed); fr=np.array([0.42,0.33,0.20]) if kind!=3 else np.array([0.10,0.12,0.10]); al[y0:y0+h,x0:x0+w]=fr; hh[y0:y0+h,x0:x0+w]=1; ro[y0:y0+h,x0:x0+w]=0.45
    cols=[4,6,4,2][kind]; rows=[6,9,3,1][kind]; m=[10,7,16,14][kind]
    for i in range(cols):
        for j in range(rows):
            a=x0+m+i*(w-m)//cols; b=y0+m+j*(h-m)//rows; ww=(w-m)//cols-m; hh2=(h-m)//rows-m
            if kind==2 and j==rows-1: continue
            t=np.array([0.05,0.055,0.06])*(1.5-1.0*j/rows)*(0.85+0.3*r.random())+np.array([0.10,0.065,0.03])*(0.7 if kind in(2,3) else 0.18)*r.random()
            al[b:b+hh2,a:a+ww]=t; hh[b:b+hh2,a:a+ww]=0; ro[b:b+hh2,a:a+ww]=0.05
cells('win_c',tall_cell)
# curtain wall: 3 m a tile, two panels wide, one floor high with its spandrel
al=np.zeros((N,N,3)); hh=np.zeros((N,N)); ro=np.full((N,N),0.05)
for i in(0,1): room(al,i*256,0,256,N,0.0 if i else 0.18,0.25,70+i)
al*=np.array([0.8,1.0,1.08]); al[:60]=np.array([0.50,0.52,0.53]); ro[:60]=0.4; hh[:60]=0.6
for x0 in(0,256): al[:,x0:x0+8]=np.array([0.72,0.73,0.73]); hh[:,x0:x0+8]=1; ro[:,x0:x0+8]=0.35
al[60:66]=0.3; put('curtain',al,from_height(nd.gaussian_filter(hh,1),1.5),ro)
# ornament: four friezes of 128 px: 0 dentils, 1 garlands, 2 egg and dart, 3 panels
h=np.zeros((N,N)); yy,xx=np.mgrid[0:128,0:N]
h[0:128]=np.where((xx%32<20)&(yy>40)&(yy<104),1.0,0.15); h[0:12]=1.1; h[110:128]=0.7
fx=(xx%128-64)/64.0; sag=30+46*(1-fx**2); d=np.abs(yy-sag); g=np.clip(1-d/(8+9*(1-fx**2)),0,1)**0.6; flower=np.hypot((xx+64)%128-64,yy-34)
g=np.maximum(g,np.clip(1-flower/20,0,1)**0.5); g*=0.75+0.25*np.sin(xx*0.9)*np.sin(yy*0.8+xx*0.3); g=np.maximum(g,np.where((yy<7)|(yy>120),0.9,0)); h[128:256]=g
ex=(xx%64-32)/22.0; ey=(yy-64)/44.0; e=np.sqrt(np.clip(1-ex**2-ey**2,0,1)); h[256:384]=np.maximum(e,np.where(np.abs(xx%64-0)<3,0.6,0)); h[256:268]=1; h[372:384]=1
p=np.minimum(np.minimum(xx%128,127-xx%128),np.minimum(yy,127-yy)); h[384:512]=np.where(p<12,1.0,np.where(p<20,0.35,0.6)); r2=np.hypot((xx%128)-64,yy-64); h[384:512]=np.maximum(h[384:512],np.clip(1.25-r2/26,0,1))
h=nd.gaussian_filter(h,1.1); al=rgb([1,1,1],0.80)*(0.62+0.38*np.clip(h/np.maximum(nd.uniform_filter(h,25),0.25)*0.8,0,1))[...,None]; put('ornament',al,from_height(h,3.2),0.85)
# gilt and bronze
w=noise(first=8); put('gold',np.array([0.86,0.62,0.26])*(0.75+0.35*w[...,None]),from_height(w,0.5),0.32+0.15*w)
# louvred shutters, 1 m a tile (16 slats)
y=(np.arange(N)%32)/32.0; sl=np.tile((1-y)[:,None],(1,N)); fx=np.minimum(np.arange(N)%256,255-np.arange(N)%256)<20; al=rgb([1,1,1],0.80)*(0.45+0.55*sl[...,None]); al[:,fx]=0.78; hh=sl*0.8; hh[:,fx]=1.0
put('shutter',al*(0.92+0.1*noise()[...,None]),from_height(hh,1.6),0.6)
# pool mosaic, 2 m a tile
al=np.zeros((N,N,3))
for i in range(32):
    for j in range(32): al[i*16:i*16+16,j*16:j*16+16]=np.array([0.10,0.46,0.66])*(0.85+0.3*random.random())
al[::16]=0.55; al[:,::16]=0.55; put('mosaic',al,flat(),0.25)
# canvas of awnings and sun shades
wv=0.5+0.25*np.sin(np.arange(N)*np.pi/4)[None]+0.25*np.sin(np.arange(N)*np.pi/4)[:,None]; w=noise(first=4,octaves=3); put('canvas',rgb([1,1,1],0.80)*(0.90+0.08*wv+0.10*w)[...,None],from_height(wv*0.3+w*2,1.2),0.85)
# grime: a large, soft noise in R and rain streaks in G, used by the shader over everything
w=noise(first=3,octaves=6); st=nd.gaussian_filter(rng.random((N,N)),(45,1.5),mode='wrap'); st=(st-st.min())/(st.max()-st.min()); put('grime',np.dstack([w,st,noise(first=16)]),flat(),1.0)
# signs: clock (0,0), CASINO, HOTEL, CAFE, YACHT CLUB..., flag, numbers
im=Image.new('RGB',(N*2,N*2),(205,196,172)); d=ImageDraw.Draw(im); C=N//2
d.ellipse((6,6,N-6,N-6),fill=(238,234,220),outline=(60,48,30),width=16); f=ImageFont.truetype(FONT,58)
for i,t in enumerate(['XII','I','II','III','IIII','V','VI','VII','VIII','IX','X','XI']):
    a=math.radians(i*30-90); d.text((C+math.cos(a)*180,C+math.sin(a)*180),t,fill=(30,28,26),font=f,anchor='mm')
for a,l,w in((math.radians(30*(4+10/60)-90),112,18),(math.radians(10*6-90),165,11)): d.line((C,C,C+math.cos(a)*l,C+math.sin(a)*l),fill=(25,22,20),width=w)
def plate(x,y,w,h,t,bg,fg,size,sp=0):
    d.rectangle((x,y,x+w,y+h),fill=bg); f=ImageFont.truetype(FONT,size); t=(' '*0).join(t) if not sp else t
    tw=sum(d.textlength(c,font=f)+sp for c in t)-sp; cx=x+w/2-tw/2
    for c in t: d.text((cx,y+h/2),c,fill=fg,font=f,anchor='lm'); cx+=d.textlength(c,font=f)+sp
plate(N,0,N,128,'CASINO',(205,196,172),(150,108,38),82,10); plate(N,128,N,128,'HOTEL',(205,196,172),(150,108,38),84,18); plate(N,256,N,128,'CAFE',(28,52,40),(224,190,110),88,24); plate(N,384,N,128,'YACHT CLUB',(236,238,238),(24,40,70),58,3)
plate(0,N,N,128,'RESTAURANT',(236,232,222),(120,24,24),50,3); plate(0,N+128,N,128,'STADE NAUTIQUE',(236,238,238),(20,70,120),42,2); plate(0,N+256,N,128,'MUSEE',(205,196,172),(90,80,60),90,18); plate(0,N+384,N,128,'THEATRE',(205,196,172),(90,80,60),66,6)
d.rectangle((N,N,2*N,N+C),fill=(196,22,40)); d.rectangle((N,N+C,2*N,2*N),fill=(240,240,238))
put('signs',np.asarray(im.resize((N,N),Image.LANCZOS),dtype=np.float32)/255,flat(),0.5)

cols,rows=5,5; ga=np.zeros((rows*N,cols*N,3)); gn=np.zeros((rows*N,cols*N,3))
assert set(A)==set(LAYERS),(set(A)^set(LAYERS))
for n,i in LAYERS.items():
    x,y=(i%cols)*N,(i//cols)*N; ga[y:y+N,x:x+N]=A[n]; gn[y:y+N,x:x+N]=NR[n]
Image.fromarray((ga*255+0.5).astype(np.uint8)).save(OUT+'albedo.png'); Image.fromarray((gn*255+0.5).astype(np.uint8)).save(OUT+'nr.png')
for f,hq in(('albedo','false'),('nr','false')):
    open(OUT+f+'.png.import','w').write(f'''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://{OUT}{f}.png"

[params]

compress/mode=2
compress/high_quality={hq}
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=1
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal={cols}
slices/vertical={rows}
''')

# cut.png: 8 strips of 128 px, 1024 px long: 0 stone balusters, 1 iron railing with scrolls, 2 plain bars, 3 ship's rail,
# 4 truss, 5 glass balustrade's posts, 6 lattice, 7 fringe of an awning
im=Image.new('RGBA',(2048,2048),(0,0,0,0)); d=ImageDraw.Draw(im); H=256
def shade(x0,x1,y0,y1,c,k=0.45):
    for x in range(int(x0),int(x1)):
        t=(x-x0)/max(x1-x0,1); s=1-k*abs(2*t-0.8)**1.5; d.line((x,y0,x,y1),fill=(int(c[0]*s),int(c[1]*s),int(c[2]*s),255))
c=(214,209,198)
for i in range(32):                                          # balusters, one every 0.25 m (8 m a strip)
    cx=i*64+32
    for y in range(H):
        t=y/H; w=21 if t<0.10 or t>0.90 else 9+11*math.exp(-((t-0.62)/0.17)**2)+3*math.exp(-((t-0.18)/0.04)**2)
        for x in range(int(cx-w),int(cx+w)):
            q=(x-cx)/w; s=(1-0.5*abs(q-0.25)**1.6)*(0.92 if t<0.5 else 1); im.putpixel((x,y),(int(c[0]*s),int(c[1]*s),int(c[2]*s),255))
b=(30,32,34,255); y=H
d.rectangle((0,y+4,2048,y+16),fill=b); d.rectangle((0,y+232,2048,y+242),fill=b); d.rectangle((0,y+52,2048,y+58),fill=b)
for i in range(64): d.rectangle((i*32+13,y+4,i*32+19,y+240),fill=b)
for i in range(16):
    x=i*128+64; d.ellipse((x-44,y+84,x+44,y+172),outline=b,width=7); d.ellipse((x-20,y+108,x+20,y+148),outline=b,width=6); d.arc((x-60,y+172,x,y+232),180,360,fill=b,width=6); d.arc((x,y+172,x+60,y+232),180,360,fill=b,width=6)
y=2*H; b=(225,226,226,255); d.rectangle((0,y+4,2048,y+18),fill=b); d.rectangle((0,y+236,2048,y+246),fill=b)
for i in range(102): d.rectangle((i*20+7,y+4,i*20+12,y+246),fill=b)
y=3*H; b=(226,228,230,255)
for yy in(6,72,134,196): d.rectangle((0,y+yy,2048,y+yy+(12 if yy==6 else 7)),fill=b)
for i in range(8): d.rectangle((i*256+8,y+4,i*256+20,y+256),fill=b)
y=4*H; b=(190,192,194,255); d.rectangle((0,y,2048,y+22),fill=b); d.rectangle((0,y+234,2048,y+256),fill=b)
for i in range(8): d.line((i*256,y+240,i*256+128,y+16),fill=b,width=18); d.line((i*256+128,y+16,i*256+256,y+240),fill=b,width=18)
y=5*H; b=(214,216,218,255); d.rectangle((0,y+2,2048,y+18),fill=b)
for i in range(16): d.rectangle((i*128,y+4,i*128+9,y+256),fill=b)
y=6*H; b=(200,200,196,255)
for i in range(-8,72): d.line((i*32,y,i*32+256,y+256),fill=b,width=6); d.line((i*32+256,y,i*32,y+256),fill=b,width=6)
y=7*H
for i in range(32): d.pieslice((i*64,y+90,i*64+64,y+220),0,180,fill=(236,232,224,255)); d.rectangle((i*64,y,i*64+64,y+155),fill=(236,232,224,255) if i%2 else (222,216,204,255))
a=np.asarray(im).astype(np.float32); al=a[...,3:]/255; w=nd.uniform_filter(a[...,:3]*al,(41,41,1)); q=nd.uniform_filter(np.repeat(al,3,2),(41,41,1)); fill=np.where(q>1e-3,w/np.maximum(q,1e-3),200)
a[...,:3]=a[...,:3]*al+fill*(1-al)                           # colour under the holes, or the mipmaps get dark edges
im=Image.fromarray(np.clip(a,0,255).astype(np.uint8),'RGBA').resize((1024,1024),Image.LANCZOS); im.save(OUT+'cut.png')
open(OUT+'cut.png.import','w').write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{OUT}cut.png"

[params]

compress/mode=2
compress/high_quality=false
mipmaps/generate=true
detect_3d/compress_to=0
''')
print('written',OUT,sum(os.path.getsize(OUT+f) for f in os.listdir(OUT))//1024,'KB')
