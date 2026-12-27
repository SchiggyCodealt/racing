"""The city's own textures -> assets/real/tex/tr_city*/ (see assets/real/CREDITS.city.md)
   python3 tools/real/city/textures.py [cache folder, default /tmp/city/src]
Two texture arrays (3 x 3 layers of 1k, LAYERS below) that every wall and roof shares, so the whole city needs one
material: `albedo` (neutral: each layer's mean is grey 0.6, the colour comes from the kinds table) and `detail`
(R, G = normal, B = roughness, A = ambient occlusion). Then: railings (six patterns, 2 m x 1 m each), signs (32 invented
shop names), leaves, and a tiling noise."""
import os,sys,random,math,numpy as np
sys.path.insert(0,os.path.join(os.path.dirname(__file__),'..','..','site'))
from polyhaven import get,api
from PIL import Image,ImageDraw,ImageFont,ImageFilter
SRC=sys.argv[1] if len(sys.argv)>1 else '/tmp/city/src'; OUT='assets/real/tex'; os.makedirs(SRC,exist_ok=True)
# the layer's number is what data/sites/city_kinds.json and the shaders use
LAYERS=['white_stucco_02','plaster_grey_04','marble_01','white_sandstone_blocks_02','concrete_wall_009','clay_roof_tiles_02','gravel_concrete_02','stone_tile_wall','roof_slates_02']
CONTRAST={0:.9,1:.55,2:.8,3:.8,4:.9,5:.62,6:.9,7:.7,8:.85}
N=1024
def imp(path,params):
    open(path+'.import','w').write('[remap]\n\nimporter="%s"\n\n[deps]\n\nsource_file="res://%s"\n\n[params]\n\n%s'%(params.pop('importer'),path,''.join(f'{k}={v}\n' for k,v in params.items())))
def tex(path,mode=2,hq='false',normal=2): imp(path,{'importer':'texture','compress/mode':mode,'compress/high_quality':hq,'compress/normal_map':normal,'mipmaps/generate':'true','detect_3d/compress_to':0})
def arr(path,hq): imp(path,{'importer':'2d_array_texture','compress/mode':2,'compress/high_quality':hq,'compress/hdr_compression':1,'compress/channel_pack':0,'mipmaps/generate':'true','mipmaps/limit':-1,'slices/horizontal':3,'slices/vertical':3})
def src(i,key):
    p=f'{SRC}/{i}_{key}.jpg'
    if not os.path.exists(p): open(p,'wb').write(get(api('files/'+i)[key]['1k']['jpg']['url']))
    return np.asarray(Image.open(p).convert('RGB').resize((N,N),Image.LANCZOS),np.float32)/255
lin=lambda c: np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
srgb=lambda c: np.where(c<=.0031308,c*12.92,1.055*np.clip(c,1e-6,None)**(1/2.4)-.055)
def blur_wrap(a,s):
    f=np.fft.fft2(a,axes=(0,1)); k=np.fft.fftfreq(N)[:,None]**2+np.fft.fftfreq(N)[None]**2
    return np.fft.ifft2(f*np.exp(-2*(np.pi*s)**2*k)[...,None],axes=(0,1)).real
def arrays():
    A=np.zeros((3*N,3*N,3),np.float32);D=np.zeros((3*N,3*N,4),np.float32)
    for k,i in enumerate(LAYERS):
        a=lin(src(i,'Diffuse')); m=a.mean((0,1))
        if k in(0,2,4,5,7): a=a/np.clip(blur_wrap(a,150),.01,None)*m           # no large blotches: they would show the tiling
        g=a@np.array([.3,.59,.11],np.float32)
        sat=.55 if k in(5,3,6,8) else .3                                       # some of its own hue, the rest from the tint
        a=(g[...,None]/g.mean())*(1-sat)+(a/m)*sat
        a=np.clip(1+(a-1)*CONTRAST[k],.05,1.65)*.6
        n=src(i,'nor_gl'); r=src(i,'arm')
        y,x=k//3*N,k%3*N
        A[y:y+N,x:x+N]=srgb(a); D[y:y+N,x:x+N]=np.dstack([n[...,0],n[...,1],r[...,1],r[...,0]])
        print(k,i,a.mean((0,1)).round(2),r[...,1].mean().round(2))
    d=f'{OUT}/tr_city'; os.makedirs(d,exist_ok=True)
    Image.fromarray((np.clip(A,0,1)*255+.5).astype('u1')).save(f'{d}/albedo.webp',quality=90,method=5); arr(f'{d}/albedo.webp','false')
    Image.fromarray((np.clip(D,0,1)*255+.5).astype('u1'),'RGBA').save(f'{d}/detail.webp',quality=92,method=5,exact=True); arr(f'{d}/detail.webp','true')
def noise():
    n=256; rng=np.random.default_rng(5); fx=np.fft.fftfreq(n)*n; r=np.hypot(fx[:,None],fx[None]); out=[]
    for lo,hi,p in((1,7,1.),(4,24,1.),(1,90,1.5),(20,110,.4)):
        f=np.fft.fft2(rng.normal(size=(n,n)))*((r>=lo)&(r<=hi))/np.clip(r,1,None)**p; v=np.fft.ifft2(f).real; v=(v-v.mean())/v.std(); out.append(np.clip(.5+v*.2,0,1))
    d=f'{OUT}/tr_city'; Image.fromarray((np.dstack(out)*255).astype('u1'),'RGBA').save(f'{d}/noise.png'); tex(f'{d}/noise.png',0)
def rails():
    S=4;W,H=1024,512; im=Image.new('L',(W*2*S//2,H*3*S//2),0)            # drawn at 2 x, six cells of 2 m x 1 m
    s=S//2; cell=[]
    px=W*s/2.0                                                            # pixels a metre
    def new(): c=Image.new('L',(W*s,H*s),0); return c,ImageDraw.Draw(c)
    def bar(d,x,y0=0.,y1=1.,w=.016):
        for o in(-2,0,2): d.rectangle([(x+o-w/2)*px,(1-y1)*px,(x+o+w/2)*px,(1-y0)*px],fill=255)
    def hor(d,y,w=.02): d.rectangle([0,(1-y-w/2)*px,W*s,(1-y+w/2)*px],fill=255)
    def ring(d,x,y,r,w=.013):
        for o in(-2,0,2): d.ellipse([(x+o-r)*px,(1-y-r)*px,(x+o+r)*px,(1-y+r)*px],outline=255,width=int(w*px))
    def curve(d,pts,w=.013):
        for o in(-2,0,2): d.line([((x+o)*px,(1-y)*px) for x,y in pts],fill=255,width=int(w*px),joint='curve')
    def scroll(d,x,y,r,turn=1.6,a0=0.,mir=1,flip=1):
        curve(d,[(x+mir*r*(1-t*.8)*math.cos(a0+t*turn*2*math.pi),y+flip*r*(1-t*.8)*math.sin(a0+t*turn*2*math.pi)) for t in np.linspace(0,1,60)])
    c,d=new()                                                             # 0: plain bars
    for k in range(18): bar(d,(k+.5)/9.)
    hor(d,.98,.03);hor(d,.07);hor(d,.86,.014);cell.append(c)
    c,d=new()                                                             # 1: bars, a row of rings above, scrolls in the middle
    for k in range(16):
        if k%8 not in(3,4): bar(d,(k+.5)/8.,.07,.8)
    for k in range(16): ring(d,(k+.5)/8.,.885,.052)
    for k in(0,1):
        x=.5+k
        for m in(1,-1): scroll(d,x+m*.055,.56,.105,1.3,math.pi/2,m,1);scroll(d,x+m*.055,.3,.105,1.3,math.pi/2,m,-1)
        ring(d,x,.43,.03,.02)
    hor(d,.98,.03);hor(d,.815,.014);hor(d,.07);cell.append(c)
    c,d=new()                                                             # 2: rich: S-scrolls all along
    for k in range(4):
        x=.25+k*.5
        for m in(1,-1):
            curve(d,[(x+m*(.02+.19*math.sin(t*math.pi)),.1+t*.72) for t in np.linspace(0,1,40)])
            scroll(d,x+m*.105,.64,.095,1.5,-math.pi/2,m,1);scroll(d,x+m*.105,.27,.1,1.5,math.pi/2,m,-1)
        ring(d,x,.46,.045,.016);bar(d,x+.25,.07,.98,.02);bar(d,x,.5,.9,.014)
    for k in range(20): ring(d,(k+.5)/10.,.905,.04,.01)
    hor(d,.98,.032);hor(d,.84,.014);hor(d,.07);cell.append(c)
    c,d=new()                                                             # 3: ship's rail: tubes along, a post a metre
    for y in(.12,.28,.44,.6,.76): hor(d,y,.02)
    hor(d,.975,.045)
    for x in(.5,1.5): bar(d,x,0,1,.045)
    cell.append(c)
    c,d=new()                                                             # 4: stone balusters
    hor(d,.94,.12);hor(d,.05,.1)
    for k in range(10):
        x=(k+.5)/5.
        if k%10==0: bar(d,x,0,1,.2);continue
        prof=[(.1,.05),(.14,.055),(.17,.035),(.3,.066),(.42,.056),(.62,.03),(.74,.028),(.78,.05),(.82,.03),(.88,.055)]
        for o in(-2,0,2): d.polygon([((x+o+r)*px,(1-y)*px) for y,r in prof]+[((x+o-r)*px,(1-y)*px) for y,r in prof[::-1]],fill=255)
    cell.append(c)
    c,d=new()                                                             # 5: crossed panels
    for k in range(4):
        x=k*.5
        curve(d,[(x,.1),(x+.5,.95)],.014);curve(d,[(x+.5,.1),(x,.95)],.014);ring(d,x+.25,.525,.09,.014);bar(d,x,0,1,.022)
    hor(d,.98,.03);hor(d,.08);hor(d,.9,.012);cell.append(c)
    for k,c in enumerate(cell): im.paste(c,((k%2)*W*s,(k//2)*H*s))
    im=im.resize((im.width//2,im.height//2),Image.LANCZOS)
    a=np.asarray(im,np.float32)/255
    edge=np.asarray(im.filter(ImageFilter.GaussianBlur(3)),np.float32)/255  # rounder: brighter where the bar is thick
    v=np.clip(.55+.45*(edge*2-1),.35,1); d=f'{OUT}/tr_cityrail'; os.makedirs(d,exist_ok=True)
    Image.fromarray((np.dstack([v,v,v,a])*255).astype('u1'),'RGBA').save(f'{d}/albedo.png'); tex(f'{d}/albedo.png',2,'true')
SIGNS=['Boulangerie du Port','Pharmacie','Café Mistral','Tabac Presse','Brasserie du Rocher','Maison Alba','Fleurs & Jardin','Librairie',
 'Trattoria Lido','Optique Azur','Galerie Solane','Salon de Thé','Le Petit Quai','Bijouterie Sol','Immobilier Riva','Coiffure',
 'Épicerie Fine','Glacier Limone','Cave à Vins','Boutique Nautique','Pâtisserie Rosa','Pressing Express','Bar des Pins','Chaussures Nova',
 'Banque du Cap','Antiquités','Primeurs','Restaurant Le Phare','Parfumerie Iris','Horlogerie','Atelier Couture','Photo Studio 8']
def signs():
    W,H=1024,1024; fdir='/usr/share/fonts/truetype'; fonts=[]
    for r,_,fs in os.walk(fdir): fonts+=[os.path.join(r,f) for f in fs if f.endswith('.ttf')]
    want=[f for f in fonts if any(w in os.path.basename(f).lower() for w in('serif','sans','lora','playfair','georgia','times')) and not any(w in os.path.basename(f).lower() for w in('mono','oblique','symbol','math','cjk'))] or fonts
    want.sort(); rng=random.Random(3); im=Image.new('RGB',(W*2,H*2)); d=ImageDraw.Draw(im); w,h=W*2//4,H*2//8
    pal=[((26,42,38),(226,205,150)),((122,24,28),(244,236,220)),((236,232,222),(40,40,44)),((20,30,56),(240,240,240)),((34,34,36),(230,196,120)),((222,210,180),(90,40,24)),((40,84,72),(245,242,232)),((248,248,246),(24,70,130))]
    for k,t in enumerate(SIGNS):
        x,y=k%4*w,k//4*h; bg,fg=(((18,120,64),(255,255,255)) if t=='Pharmacie' else ((150,26,24),(255,255,255)) if t=='Tabac Presse' else pal[rng.randrange(len(pal))])
        d.rectangle([x,y,x+w,y+h],fill=bg); f=rng.choice(want); s=150
        while True:
            fo=ImageFont.truetype(f,s); b=d.textbbox((0,0),t,font=fo)
            if b[2]-b[0]<w*.86 and b[3]-b[1]<h*.52: break
            s-=4
        d.text((x+w/2-(b[0]+b[2])/2,y+h/2-(b[1]+b[3])/2),t,font=fo,fill=fg)
        if rng.random()<.4: d.rectangle([x+12,y+12,x+w-12,y+h-12],outline=fg,width=4)
    d_=f'{OUT}/tr_citysign'; os.makedirs(d_,exist_ok=True); im.resize((W,H),Image.LANCZOS).save(f'{d_}/albedo.png'); tex(f'{d_}/albedo.png',2); print(len(want),'fonts')
def leaves():
    """Four clumps (2 x 2): shrub, hanging, flowering (bougainvillea), clipped."""
    n=512; rng=random.Random(11); im=Image.new('RGBA',(n*2,n*2),(50,70,34,0))
    for q in range(4):
        c=Image.new('RGBA',(n*2,n*2),(52,72,36,0)); d=ImageDraw.Draw(c)
        for k in range(1500 if q!=3 else 2600):
            t=k/1500
            if q==1: x=rng.gauss(.5,.2); y=rng.random()**.8; x=.5+(x-.5)*(1.1-.5*y)
            elif q==3: x=rng.uniform(.04,.96); y=rng.uniform(.12,.98)
            else:
                a=rng.uniform(0,2*math.pi); r=.44*rng.random()**.5; x=.5+r*math.cos(a)*1.05; y=.54+r*math.sin(a)*.95
            if not(.03<x<.97 and .03<y<.985): continue
            depth=min(1,t*(1 if q!=3 else .58)+rng.random()*.15); g=.35+.65*depth
            col=(int((70+rng.randrange(40))*g),int((98+rng.randrange(44))*g),int((42+rng.randrange(24))*g),255)
            if q==2 and rng.random()<.42*(depth+.4): col=(int((190+rng.randrange(50))*g),int((36+rng.randrange(40))*g),int((104+rng.randrange(60))*g),255)
            L=rng.uniform(.022,.042)*(1.2 if q==0 else .8); a=rng.uniform(0,2*math.pi) if q!=1 else rng.gauss(math.pi/2,.7); w=L*.38
            ca,sa=math.cos(a),math.sin(a); p=[(-L,0),(-.3*L,w),(.5*L,w*.7),(L,0),(.5*L,-w*.7),(-.3*L,-w)]
            d.polygon([((x+u*ca-v*sa)*n*2,(y+u*sa+v*ca)*n*2) for u,v in p],fill=col)
        im.paste(c.resize((n,n),Image.LANCZOS),(q%2*n,q//2*n))
    a=np.asarray(im).astype(np.float32); m=a[...,3:]/255; rgb=a[...,:3]                # bleed the leaf colour outwards
    d=f'{OUT}/tr_cityleaf'; os.makedirs(d,exist_ok=True)
    Image.fromarray(np.dstack([np.where(m>.02,rgb/np.clip(m,.35,1),(58,78,40)).clip(0,255),a[...,3]]).astype('u1'),'RGBA').resize((512,512),Image.LANCZOS).save(f'{d}/albedo.png'); tex(f'{d}/albedo.png',2,'true')
if __name__=='__main__':
    arrays();noise();rails();signs();leaves()
