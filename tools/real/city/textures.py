"""The city's own textures -> assets/real/tex/tr_city*/ (see assets/real/CREDITS.city.md)
   python3 tools/real/city/textures.py [cache folder, default /tmp/city/src]
Two texture arrays (3 x 3 layers of 1k, LAYERS below) that every wall and roof shares, so the whole city needs one
material: `albedo` (neutral: each layer's mean is grey 0.6, the colour comes from the kinds table) and `detail`
(R, G = normal, B = roughness, A = ambient occlusion). Then: railings (six patterns, 2 m x 1 m each), signs (32 invented
shop names), shops (what is seen through their windows), leaves, and a tiling noise."""
import os,sys,random,math,numpy as np
sys.path.insert(0,os.path.join(os.path.dirname(__file__),'..','..','site'))
from polyhaven import get,api
from PIL import Image,ImageDraw,ImageFont,ImageFilter
SRC=sys.argv[1] if len(sys.argv)>1 else '/tmp/city/src'; OUT='assets/real/tex'; os.makedirs(SRC,exist_ok=True)
# the layer's number is what data/sites/city_kinds.json and the shaders use
LAYERS=['white_stucco_02','plaster_grey_04','marble_01','white_sandstone_blocks_02','concrete_wall_009','clay_roof_tiles_02','gravel_concrete_02','stone_tile_wall','roof_slates_02']
CONTRAST={0:.4,1:.42,2:.8,3:.8,4:.7,5:.62,6:.9,7:.7,8:.85}
RELIEF={0:.45,1:.8,4:.8}                                                      # plaster is seen from metres away: less of its grain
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
        n[...,:2]=.5+(n[...,:2]-.5)*RELIEF.get(k,1.)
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
    """Two columns of sixteen name boards, each eight times as long as high."""
    W,H=1024,1024; fonts=[]
    for r,_,fs in os.walk('/usr/share/fonts/truetype'): fonts+=[os.path.join(r,f) for f in fs if f.endswith('.ttf')]
    low=lambda f: os.path.basename(f).lower()
    want=sorted(f for f in fonts if any(w in low(f) for w in('serif','sans','lora','playfair','times')) and not any(w in low(f) for w in('mono','oblique','symbol','math','cjk'))) or fonts
    rng=random.Random(3); im=Image.new('RGB',(W*2,H*2)); d=ImageDraw.Draw(im); w,h=W,H*2//16
    pal=[((26,42,38),(226,205,150)),((104,24,28),(244,236,220)),((236,232,222),(40,40,44)),((20,30,56),(240,240,240)),((34,34,36),(230,196,120)),((222,210,180),(90,40,24)),((40,84,72),(245,242,232)),((248,248,246),(24,70,130)),((60,58,56),(240,236,228)),((206,196,176),(38,36,34))]
    for k,t in enumerate(SIGNS):
        x,y=k%2*w,k//2*h; bg,fg=((18,110,60),(255,255,255)) if t=='Pharmacie' else ((140,26,24),(255,255,255)) if t=='Tabac Presse' else pal[rng.randrange(len(pal))]
        d.rectangle([x,y,x+w,y+h],fill=bg); f=rng.choice(want); s=110; t2=t.upper() if rng.random()<.35 else t
        while True:
            fo=ImageFont.truetype(f,s); b=d.textbbox((0,0),t2,font=fo)
            if b[2]-b[0]<w*.8 and b[3]-b[1]<h*.62: break
            s-=3
        d.text((x+w/2-(b[0]+b[2])/2,y+h/2-(b[1]+b[3])/2),t2,font=fo,fill=fg)
    d_=f'{OUT}/tr_citysign'; os.makedirs(d_,exist_ok=True); im.resize((W,H),Image.LANCZOS).save(f'{d_}/albedo.png'); tex(f'{d_}/albedo.png',2); print(len(want),'fonts')
def shops():
    """What is seen through a shop window: four back walls (above), four displays with alpha (below), 256 px each."""
    n=1024; rng=random.Random(8); im=Image.new('RGBA',(n*4,n*2),(0,0,0,0))
    def rect(d,x,y,w,h,c): d.rectangle([x*n,(1-y-h)*n,(x+w)*n,(1-y)*n],fill=tuple(int(max(0,min(255,v))) for v in c))
    goods=[(150,60,50),(190,150,80),(70,90,110),(200,190,170),(60,80,60),(120,70,90),(210,120,60),(90,60,45),(170,170,175),(40,44,52)]
    def wall(c): q=Image.new('RGBA',(n,n),(*c,255)); return q,ImageDraw.Draw(q)
    cells=[]
    c,d=wall((150,126,96))                                                  # shelves of bottles, boxes, books
    for s in range(6):
        y=.12+s*.14; rect(d,0,y-.012,1,.012,(74,50,32)); rect(d,0,y+.112,1,.014,(110,88,62)); x=.01
        while x<.97:
            w_=rng.uniform(.012,.05); h_=rng.uniform(.05,.108); g=rng.choice(goods); f=rng.uniform(.7,1.15); rect(d,x,y,w_*.9,h_,[v*f for v in g]); rect(d,x,y+h_*.45,w_*.9,h_*.2,[v*f*1.25 for v in g]); x+=w_+rng.uniform(0,.012)
    for x in(0,.33,.66,.985): rect(d,x,.1,.014,.86,(66,44,28))
    cells.append(c)
    c,d=wall((196,188,176))                                                 # a clothes shop
    for r_ in(.16,.56):
        for x0 in(.05,.55):
            rect(d,x0,r_+.33,.4,.008,(60,60,62)); x=x0+.01
            while x<x0+.38: g=rng.choice(goods+[(230,226,216)]*4+[(30,34,46)]*3); f=rng.uniform(.75,1.1); w_=rng.uniform(.012,.02); rect(d,x,r_+rng.uniform(0,.07),w_,.32,[v*f for v in g]); x+=w_+.003
    for x in(.0,.485,.97): rect(d,x,0,.03,1,(168,158,144))
    cells.append(c)
    c,d=wall((214,210,202))                                                 # pictures, a desk
    for x,y,w_,h_ in((.06,.42,.24,.32),(.37,.38,.2,.4),(.64,.46,.3,.24)):
        rect(d,x-.012,y-.012,w_+.024,h_+.024,(52,44,36)); base=rng.choice(goods)
        for k in range(26): rect(d,x+rng.random()*w_*.7,y+rng.random()*h_*.7,w_*rng.uniform(.1,.3),h_*rng.uniform(.08,.3),[v*rng.uniform(.6,1.5) for v in rng.choice([base,rng.choice(goods)])])
    rect(d,.28,.08,.46,.2,(120,86,56));rect(d,.26,.27,.5,.02,(80,56,36)); rect(d,0,0,1,.05,(120,110,98)); cells.append(c)
    c,d=wall((92,66,48))                                                    # a bar: counter, bottles, boards, lamps
    for s in range(3):
        y=.46+s*.13; rect(d,.05,y-.01,.6,.012,(48,32,22)); x=.06
        while x<.63: g=rng.choice([(60,90,50),(120,60,30),(190,170,120),(40,40,44),(160,120,60)]); rect(d,x,y,.016,rng.uniform(.06,.1),g); x+=rng.uniform(.018,.03)
    rect(d,.7,.45,.26,.4,(28,30,30))
    for k in range(9): rect(d,.73,.79-k*.036,rng.uniform(.08,.2),.01,(200,196,184))
    rect(d,0,.04,.78,.3,(134,92,58)); rect(d,-.01,.33,.81,.03,(200,190,176)); 
    for x in(.15,.4,.65,.9): d.ellipse([(x-.05)*n,.1*n,(x+.05)*n,.16*n],fill=(255,226,170)); rect(d,x-.003,.89,.006,.11,(20,20,20))
    cells.append(c)
    def clear(): q=Image.new('RGBA',(n,n),(90,80,70,0)); return q,ImageDraw.Draw(q)
    c,d=clear()                                                             # dressed figures
    for x in(.18,.5,.81):
        g=rng.choice([(196,186,166),(40,48,70),(150,56,48),(206,200,190),(70,92,80)]); s=(222,206,186)
        d.ellipse([(x-.036)*n,.06*n,(x+.036)*n,.16*n],fill=s); d.polygon([(p_*n,q_*n) for p_,q_ in((x-.02,.15),(x+.02,.15),(x+.1,.2),(x+.085,.45),(x+.065,.5),(x+.12,.8),(x-.12,.8),(x-.065,.5),(x-.085,.45),(x-.1,.2))],fill=g)
        for m in(-1,1): d.line([((x+m*.1)*n,.2*n),((x+m*.12)*n,.36*n),((x+m*.09)*n,.5*n)],fill=s,width=int(.026*n)); d.line([((x+m*.035)*n,.78*n),((x+m*.035)*n,.97*n)],fill=s,width=int(.03*n))
    rect(d,0,0,1,.035,(230,226,216)); cells.append(c)
    c,d=clear()                                                             # stands with small goods
    for x0,w_,tops in((.03,.28,(.16,.3)),(.36,.28,(.24,.38,.5)),(.69,.28,(.16,.3))):
        for t in tops:
            rect(d,x0,t-.016,w_,.016,(230,224,212)); x=x0+.012
            while x<x0+w_-.03: g=rng.choice([(216,170,96),(150,86,44),(228,212,186),(190,70,64),(240,236,226),(120,80,120)]); q_=rng.uniform(.022,.045); d.ellipse([x*n,(1-t-q_*1.1)*n,(x+q_)*n,(1-t)*n],fill=g); x+=q_+.008
        rect(d,x0+w_*.45,0,.03,max(tops),(200,192,180))
    cells.append(c)
    c,d=clear()                                                             # plants and flowers
    for k in range(9):
        x=.06+k*.11; h_=rng.uniform(.18,.52); rect(d,x-.035,0,.07,.1,rng.choice([(170,96,64),(214,208,198),(74,78,80)]))
        for m in range(190):
            a=rng.uniform(0,6.283); r=.075*rng.random()**.5; q=(x+r*math.cos(a),.1+h_*.5+(h_*.5)*math.sin(a)*rng.random()**.4); g=rng.uniform(.5,1.1)
            col=(60*g,100*g,44*g) if rng.random()<.72 else rng.choice([(220,70,110),(240,200,70),(240,240,236),(200,80,60)]); d.ellipse([(q[0]-.011)*n,(1-q[1]-.011)*n,(q[0]+.011)*n,(1-q[1]+.011)*n],fill=tuple(int(v) for v in col))
    cells.append(c)
    c,d=clear()                                                             # tables and chairs, people at them
    for x in(.17,.5,.83):
        rect(d,x-.1,.36,.2,.02,(226,220,208)); rect(d,x-.01,.02,.02,.35,(40,40,42)); rect(d,x-.06,0,.12,.02,(40,40,42))
        for m in(-1,1):
            rect(d,x+m*.13-.035,.22,.07,.02,(120,80,46)); rect(d,x+m*.165-.008,.0,.016,.48,(120,80,46)); rect(d,x+m*.1-.007,0,.014,.23,(120,80,46))
            if rng.random()<.6: g=rng.choice([(60,70,96),(196,190,180),(150,70,60),(60,84,70)]); d.ellipse([(x+m*.13-.05)*n,(1-.56)*n,(x+m*.13+.05)*n,(1-.24)*n],fill=g); d.ellipse([(x+m*.12-.03)*n,(1-.66)*n,(x+m*.12+.03)*n,(1-.56)*n],fill=(206,164,136))
    cells.append(c)
    for k,c in enumerate(cells): im.paste(c.resize((n,n)),(k%4*n,k//4*n))
    a=np.asarray(im.resize((1024,512),Image.LANCZOS)).copy(); d_=f'{OUT}/tr_cityshop'; os.makedirs(d_,exist_ok=True); Image.fromarray(a,'RGBA').save(f'{d_}/albedo.png'); tex(f'{d_}/albedo.png',2)
def leaves():
    """Four clumps (2 x 2): shrub, tall and airy, flowering (bougainvillea), hanging over an edge."""
    n=512; rng=random.Random(11); im=Image.new('RGBA',(n*2,n*2),(50,70,34,0))
    for q in range(4):
        c=Image.new('RGBA',(n*2,n*2),(52,72,36,0)); d=ImageDraw.Draw(c); L=[]
        # a few boughs, each a cloud of leaves, so the outline is ragged
        for b_ in range([13,9,15,12][q]):
            if q==0: bx,by,br=rng.uniform(.14,.86),rng.uniform(.38,.86),rng.uniform(.1,.19)
            elif q==1: bx=.5+.2*math.sin(b_*2.4)*(1-b_*.06);by=.9-b_*.095;br=.17-b_*.008
            elif q==2: bx,by,br=rng.uniform(.12,.88),rng.uniform(.3,.88),rng.uniform(.08,.17)
            else: bx,by,br=rng.uniform(.08,.92),rng.uniform(.22,.5),rng.uniform(.1,.17)
            if q in(0,2): by=max(by,.32+1.1*abs(bx-.5)*rng.uniform(.5,1))
            tone=rng.uniform(.75,1.15); fl=rng.random()<.6
            for k in range(int(5200*br)):
                a=rng.uniform(0,6.283);r=br*rng.random()**.6; x,y=bx+r*math.cos(a),by+r*math.sin(a)*(.8 if q!=3 else 1.7*(1 if math.sin(a)>0 else .5)); L.append((rng.random()+.6*(y>by)*-1+tone*.3,x,y,(1-.45*(y-by)/br*.5)*tone,fl))
        L.sort()
        for _,x,y,g0,fl in L:
            if not(.02<x<.98 and .02<y<.985): continue
            g=max(.3,min(1.2,g0*rng.uniform(.6,1.1))); col=((66+rng.randrange(34))*g,(92+rng.randrange(40))*g,(44+rng.randrange(20))*g)
            if q==2 and fl and rng.random()<.6: col=((180+rng.randrange(50))*g,(44+rng.randrange(40))*g,(110+rng.randrange(50))*g)
            S=rng.uniform(.016,.032)*(1.15 if q<2 else .85); a=rng.uniform(0,6.283) if q!=3 else rng.gauss(1.57,.8); w=S*.4; ca,sa=math.cos(a),math.sin(a)
            d.polygon([((x+u*ca-v*sa)*n*2,(y+u*sa+v*ca)*n*2) for u,v in((-S,0),(-.3*S,w),(.5*S,w*.7),(S,0),(.5*S,-w*.7),(-.3*S,-w))],fill=(*[int(min(255,v)) for v in col],255))
        x0,y0,x1,y1=c.getchannel('A').getbbox(); c=c.crop((x0,y0,x1,y1)).resize((n-8,n-4),Image.LANCZOS)      # it stands on its cell's lower edge
        im.paste(c,(q%2*n+4,q//2*n+4))
    a=np.asarray(im).astype(np.float32); m=a[...,3:]/255; rgb=a[...,:3]                # bleed the leaf colour outwards
    d=f'{OUT}/tr_cityleaf'; os.makedirs(d,exist_ok=True)
    Image.fromarray(np.dstack([np.where(m>.02,rgb/np.clip(m,.35,1),(58,78,40)).clip(0,255),a[...,3]]).astype('u1'),'RGBA').resize((512,512),Image.LANCZOS).save(f'{d}/albedo.png'); tex(f'{d}/albedo.png',2,'true')
if __name__=='__main__':
    arrays();noise();rails();signs();shops();leaves()
