"""Building kit for the landmarks: a mesh in the site's frame, made of walls, openings, mouldings, roofs and domes.
Everything is in metres, x = east, y = up, z = south. A model is one or more Mesh objects, exported as .glb by
save() (Blender); each has at most three surfaces: "arch" (the texture array), "cut" (railings, alpha), "glass".
Per corner: position, normal, UV (tiles), colour = tint / 2, alpha = layer / 255; UV2 = (ambient light, paint: 1 = the
instance's colour, used by yachts, cars and tubs; on a window its own number, 0.02-0.98)."""
import random,math,json,os,sys
import numpy as np
LAYERS={n:i for i,n in enumerate(['plaster','ashlar','stone','slate','copper','clay','concrete','gelcoat','teak','curtain','win_a','win_b',
 'win_c','gravel','blocks','rubble','ornament','gold','shutter','mosaic','canvas','grime','ship_glass','signs'])}
LAYERS['grass']=24
TILE=dict(plaster=3.0,ashlar=2.4,stone=2.0,slate=2.6,copper=2.0,clay=2.6,concrete=3.2,gelcoat=4.0,teak=1.0,curtain=3.2,gravel=2.5,blocks=3.0,rubble=3.0,ornament=2.0,gold=1.0,shutter=1.0,mosaic=2.0,canvas=1.0,ship_glass=3.0,grass=2.0,signs=1.0)
CUT={'baluster':(0,8.0,1.0),'iron':(1,8.0,1.0),'bars':(2,8.0,1.0),'rail':(3,8.0,1.0),'truss':(4,8.0,1.0),'glass':(5,8.0,1.0),'lattice':(6,8.0,1.0),'fringe':(7,8.0,1.0)}
SITE='data/sites/monaco/'
W=(1.0,1.0,1.0)
MATS=('arch','cut','glass','water')
SIGN={'clock':(0,0,.5,.5),'CASINO':(.5,0,1,.125),'HOTEL':(.5,.125,1,.25),'CAFE':(.5,.25,1,.375),'YACHT CLUB':(.5,.375,1,.5),'RESTAURANT':(0,.5,.5,.625),'STADE NAUTIQUE':(0,.625,.5,.75),'MUSEE':(0,.75,.5,.875),'THEATRE':(0,.875,.5,1),'flag':(.5,.5,1,1)}

def buildings():
    if not hasattr(buildings,'b'): buildings.b={b['id']:b for b in json.load(open(SITE+'buildings.json'))['buildings']}
    return buildings.b
def ring_of(pre):
    m=[b for i,b in buildings().items() if i.startswith(pre)]; assert len(m)==1,(pre,len(m)); return [tuple(p) for p in m[0]['ring']]
def area2(r): return sum(r[i][0]*r[(i+1)%len(r)][1]-r[(i+1)%len(r)][0]*r[i][1] for i in range(len(r)))
def orient(r):
    """rings run so that the outside is to the right of a -> b seen from the outside (negative shoelace in x, z)"""
    return list(r) if area2(r)<0 else list(r)[::-1]
def offset(r,d,closed=True):
    """the ring moved outwards by d, corners mitred, the same number of points"""
    n=len(r); o=[]
    for i in range(n):
        p,a,b=r[i],r[(i-1)%n],r[(i+1)%n]
        def nor(a,b):
            dx,dz=b[0]-a[0],b[1]-a[1]; l=math.hypot(dx,dz) or 1; return (-dz/l,dx/l)
        if not closed and i==0: q=nor(p,b); k=1; m=q
        elif not closed and i==n-1: m=nor(a,p); k=1
        else:
            q1,q2=nor(a,p),nor(p,b); m=(q1[0]+q2[0],q1[1]+q2[1]); l=math.hypot(*m)
            if l<0.35: m=q1; k=1
            else: m=(m[0]/l,m[1]/l); k=min(1/max(m[0]*q1[0]+m[1]*q1[1],0.3),2.5)
        o.append((p[0]+m[0]*d*k,p[1]+m[1]*d*k))
    return o
def arc(cx,cz,r,a0,a1,n):
    """points on a circle; the angle runs from +x towards +z, in degrees"""
    return [(cx+r*math.cos(math.radians(a0+(a1-a0)*i/n)),cz+r*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)]
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def dot(a,b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def norm(a):
    l=math.sqrt(dot(a,a)) or 1.0; return (a[0]/l,a[1]/l,a[2]/l)
def mul(t,k): return (t[0]*k,t[1]*k,t[2]*k)

class Frame:
    """local axes: u along the wall (to the right for someone in front of it), v up, w towards that person"""
    def __init__(s,o=(0,0,0),d=(1,0,0),up=(0,1,0),out=None):
        s.o=o; s.d=d; s.up=up; s.n=out or cross(d,up)
    def p(s,q): return tuple(s.o[i]+q[0]*s.d[i]+q[1]*s.up[i]+q[2]*s.n[i] for i in range(3))
    def v(s,q): return tuple(q[0]*s.d[i]+q[1]*s.up[i]+q[2]*s.n[i] for i in range(3))

class Mesh:
    def __init__(s,name): s.name=name; s.f=Frame(); s.stack=[]; s.t={k:[] for k in MATS}; s.ao=1.0; s.paint=0.0
    # ---- frames ----
    def push(s,o,d=(1,0,0),up=(0,1,0)):
        """a frame inside the present one: origin o, u axis d"""
        s.stack.append(s.f); s.f=Frame(s.f.p(o),s.f.v(d),s.f.v(up)); return s
    def pop(s): s.f=s.stack.pop()
    def __enter__(s): return s
    def __exit__(s,*a): s.pop()
    def wall(s,a,b,y=0.0):
        """the frame of a wall from a to b (x, z), outside in front; returns with-able self and sets s.L"""
        dx,dz=b[0]-a[0],b[1]-a[1]; l=math.hypot(dx,dz) or 1e-6; s.L=l; return s.push((a[0],y,a[1]),(dx/l,0,dz/l))
    def yaw(s,o,deg):
        """a frame turned about the vertical: 0 = the present one, u turns from +x towards +z"""
        a=math.radians(deg); return s.push(o,(math.cos(a),0,math.sin(a)))
    # ---- faces ----
    def tri(s,p,n,uv,layer,tint,mat='arch',paint=None):
        c=(tint[0],tint[1],tint[2],LAYERS[layer] if mat=='arch' else 255); g=s.paint if paint is None else paint
        s.t[mat].append((p,n,uv,c,g,s.ao))
    def poly(s,pts,layer,tint=W,uv=None,normals=None,mat='arch',tile=None,paint=None):
        """a convex polygon, counter-clockwise from the front, in the present frame"""
        P=[s.f.p(q) for q in pts]
        n=None
        for i in range(1,len(P)-1):
            c=cross(sub(P[i],P[0]),sub(P[i+1],P[0])); 
            if dot(c,c)>1e-12: n=norm(c); break
        if n is None: return
        if uv is None:
            T=tile or TILE.get(layer,1.0); t=norm(cross((0,1,0),n)) if abs(n[1])<0.98 else (1,0,0); b=cross(n,t); uv=[(dot(q,t)/T,-dot(q,b)/T) for q in P]
        N=[norm(s.f.v(q)) for q in normals] if normals else [n]*len(P)
        if paint is None and mat=='arch' and layer.startswith('win_'):          # every window has a number of its own: its lamp, curtains, lean
            paint=round(0.02+0.96*((math.sin(P[0][0]*12.9898+P[0][1]*78.233+P[0][2]*37.719)*43758.5453)%1.0),3)
        for i in range(1,len(P)-1): s.tri((P[0],P[i],P[i+1]),(N[0],N[i],N[i+1]),(uv[0],uv[i],uv[i+1]),layer,tint,mat,paint)
    def flat(s,ring,y,layer,tint=W,down=False,holes=(),tile=None):
        """a level polygon (x, z), any shape"""
        import bpy
        from mathutils.geometry import tessellate_polygon
        from mathutils import Vector
        rings=[list(ring)]+[list(h) for h in holes]; al=[q for r in rings for q in r]
        for a,b,c in tessellate_polygon([[Vector((q[0],q[1],0)) for q in r] for r in rings]):
            t=[al[a],al[b],al[c]]
            if (area2(t)<0)==down: t=t[::-1]
            s.poly([(q[0],y,q[1]) for q in t],layer,tint,tile=tile)
    def box(s,u0,u1,v0,v1,w0,w1,layer,tint=W,skip='b',tile=None):
        """skip: faces to leave out, of l r d u f b (left, right, down, up, front, back)"""
        A=[(u0,v0,w1),(u1,v0,w1),(u1,v1,w1),(u0,v1,w1),(u0,v0,w0),(u1,v0,w0),(u1,v1,w0),(u0,v1,w0)]
        for k,q in(('f',(0,1,2,3)),('b',(5,4,7,6)),('l',(4,0,3,7)),('r',(1,5,6,2)),('u',(3,2,6,7)),('d',(4,5,1,0))):
            if k not in skip: s.poly([A[i] for i in q],layer,tint,tile=tile)
    def prism(s,ring,y0,y1,layer,tint=W,top=None,top_tint=W,bottom=None,skip=()):
        n=len(ring)
        for i in range(n):
            if i in skip: continue
            a,b=ring[i],ring[(i+1)%n]; s.poly([(a[0],y0,a[1]),(b[0],y0,b[1]),(b[0],y1,b[1]),(a[0],y1,a[1])],layer,tint)
        if top: s.flat(ring,y1,top,top_tint)
        if bottom: s.flat(ring,y0,bottom,top_tint,down=True)
    def loft(s,rings,layer,tint=W,smooth=True,closed=True,tile=None,uvs=None,paint=None):
        """a skin over rings of points (same number each, the first one lowest, outside to the right)"""
        T=tile or TILE.get(layer,1.0); m=len(rings[0]); R=np.array(rings,dtype=float); k=len(rings)
        nx=np.roll(R,-1,1)-np.roll(R,1,1)
        if not closed: nx[:,0]=R[:,1]-R[:,0]; nx[:,-1]=R[:,-1]-R[:,-2]
        ny=np.zeros_like(R); ny[1:-1]=R[2:]-R[:-2]; ny[0]=R[1]-R[0]; ny[-1]=R[-1]-R[-2]
        N=np.cross(nx,ny); L=np.linalg.norm(N,axis=2,keepdims=True); bad=L[...,0]<1e-9; N=N/np.maximum(L,1e-9)
        if bad.any():
            for i in range(k):
                if bad[i].any(): d=R[i]-R[i-1 if i else 1]; f=d.mean(0); f/=np.linalg.norm(f)+1e-9; N[i][bad[i]]=f
        U=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(np.concatenate([R[k//2],R[k//2][:1]]),axis=0),axis=1))])/T
        V=-np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(R,axis=0),axis=2).max(1))])/T
        for i in range(k-1):
            for j in range(m if closed else m-1):
                j2=(j+1)%m; q=[tuple(R[i,j]),tuple(R[i,j2]),tuple(R[i+1,j2]),tuple(R[i+1,j])]
                uv=[(U[j],V[i]),(U[j+1],V[i]),(U[j+1],V[i+1]),(U[j],V[i+1])] if uvs is None else [uvs(i,j),uvs(i,j+1),uvs(i+1,j+1),uvs(i+1,j)]
                nn=[tuple(N[i,j]),tuple(N[i,j2]),tuple(N[i+1,j2]),tuple(N[i+1,j])] if smooth else None
                a=[z for z in range(4) if q[z]!=q[z-1]]
                if len(a)<3: continue
                s.poly([q[z] for z in a],layer,tint,[uv[z] for z in a],[nn[z] for z in a] if nn else None,paint=paint)
    def lathe(s,c,prof,n,layer,tint=W,smooth=True,a0=0.0,sx=1.0,sz=1.0,tile=None):
        """turned about the vertical through c=(x, y, z); prof = [(radius, height)...] from the bottom"""
        R=[[(c[0]+r*sx*math.cos(a0-2*math.pi*j/n),c[1]+h,c[2]+r*sz*math.sin(a0-2*math.pi*j/n)) for j in range(n)] for r,h in prof]
        s.loft(R,layer,tint,smooth,True,tile)
    def cyl(s,c,r,h,n,layer,tint=W,r1=None,cap=True):
        r1=r if r1 is None else r1; s.lathe(c,[(r,0),(r1,h)],n,layer,tint)
        if cap: s.flat([(c[0]+r1*math.cos(-2*math.pi*j/n),c[2]+r1*math.sin(-2*math.pi*j/n)) for j in range(n)],c[1]+h,layer,tint)
    def tube(s,a,b,r,layer,tint=W,n=5,r1=None):
        """a round bar from a to b"""
        d=norm(sub(b,a)); up=(0,1,0) if abs(d[1])<0.9 else (1,0,0); x=norm(cross(up,d)); y=cross(d,x); r1=r if r1 is None else r1
        s.loft([[tuple(q[i]+rr*(math.cos(t)*x[i]+math.sin(t)*y[i]) for i in range(3)) for t in [2*math.pi*j/n for j in range(n)]] for q,rr in((a,r),(b,r1))],layer,tint)
    def sweep(s,ring,y,prof,layer,tint=W,closed=True,band=None,ends=True):
        """a moulding along a wall line: prof = [(out, up)...] from the bottom to the top"""
        rs=[offset(ring,w,closed) if abs(w)>1e-6 else list(ring) for w,_ in prof]; n=len(ring); T=TILE[layer]; at=0.0
        for i in range(n if closed else n-1):
            j=(i+1)%n; l=math.hypot(ring[j][0]-ring[i][0],ring[j][1]-ring[i][1])
            for k in range(len(prof)-1):
                a,b=rs[k],rs[k+1]; y0,y1=y+prof[k][1],y+prof[k+1][1]
                q=[(a[i][0],y0,a[i][1]),(a[j][0],y0,a[j][1]),(b[j][0],y1,b[j][1]),(b[i][0],y1,b[i][1])]
                uv=None
                if band is not None and k==band[0]:
                    r0,r1=band[1]*0.25+0.004,band[1]*0.25+0.246; t=(y1-y0)*4; uv=[(at/t,r1),((at+l)/t,r1),((at+l)/t,r0),(at/t,r0)]; s.poly(q,'ornament',tint,uv); continue
                s.poly(q,layer,tint)
            at+=l
        if not closed and ends:
            for i,sg in((0,1),(n-1,-1)):
                q=[(rs[k][i][0],y+prof[k][1],rs[k][i][1]) for k in range(len(prof))]; m=(ring[i][0],y+prof[-1][1],ring[i][1]); m0=(ring[i][0],y+prof[0][1],ring[i][1])
                q=[m0]+q+[m]; q=q if sg<0 else q[::-1]
                for z in range(1,len(q)-1): s.poly([q[0],q[z],q[z+1]],layer,tint)
    # ---- railings: cards with holes ----
    def card(s,a,b,y,h,kind,tint=W,both=True,u0=0.0):
        """a strip of railing from a to b (x, z) in the present frame; the shader shows it from both sides"""
        r,l0,_=CUT[kind]; l=math.hypot(b[0]-a[0],b[1]-a[1]); v0,v1=r/8+0.002,(r+1)/8-0.002; sc=1/h
        s.poly([(a[0],y,a[1]),(b[0],y,b[1]),(b[0],y+h,b[1]),(a[0],y+h,a[1])],'stone',tint,[(u0/l0*sc,v1),((u0+l)/l0*sc,v1),((u0+l)/l0*sc,v0),(u0/l0*sc,v0)],mat='cut')
        return u0+l
    def railing(s,path,y,h,kind,tint=W,closed=False,rail=None,rail_tint=W):
        u=0.0; n=len(path)
        for i in range(n if closed else n-1): u=s.card(path[i],path[(i+1)%n],y,h,kind,tint,u0=u)
        if rail: s.sweep(path,y+h-0.03,[(-0.04,0),(0.04,0),(0.04,0.07),(-0.04,0.07)],rail,rail_tint,closed,ends=False)
    def balustrade(s,ring,y,h=1.0,tint=W,closed=True,post=4.0,urn=None,layer='stone'):
        """stone: plinth, balusters (a card on both faces), hand rail, posts with urns or balls"""
        pl=0.14; hr=0.16; w=0.16
        s.sweep(ring,y,[(w,0),(w,pl),(-w,pl)],layer,tint,closed); s.sweep(ring,y+h-hr,[(-w,0),(w,0),(w+0.05,0.05),(w+0.05,hr),(-w-0.05,hr),(-w-0.05,0.05),(-w,0)],layer,tint,closed)
        u=0.0; n=len(ring); o=offset(ring,0.05,closed)
        for i in range(n if closed else n-1):
            j=(i+1)%n; a,b=ring[i],ring[j]; l=math.hypot(b[0]-a[0],b[1]-a[1])
            if l<0.3: continue
            u=s.card(o[i],o[j],y+pl,h-pl-hr,'baluster',tint,u0=u); k=max(1,round(l/post))
            for q in range(k+(0 if closed else (1 if i==n-2 else 0))):
                t=q/k; x,z=a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t
                with s.push((x,y,z),((b[0]-a[0])/l,0,(b[1]-a[1])/l)):
                    s.box(-0.24,0.24,0,h+0.05,-0.24,0.24,layer,tint,'d')
                    if urn and k>0 and (q%urn==0): s.urn((0,h+0.05,0),1.0,tint)
    def urn(s,c,k=1.0,tint=W,layer='stone'):
        s.lathe(c,[(0.16*k,0),(0.16*k,0.08*k),(0.07*k,0.14*k),(0.10*k,0.24*k),(0.25*k,0.42*k),(0.29*k,0.62*k),(0.20*k,0.72*k),(0.26*k,0.80*k),(0.10*k,0.86*k),(0.04*k,1.02*k),(0.0,1.06*k)],8,layer,tint)
    def finial(s,c,k=1.0,layer='gold',tint=W):
        s.lathe(c,[(0.10*k,0),(0.05*k,0.3*k),(0.16*k,0.45*k),(0.16*k,0.6*k),(0.05*k,0.75*k),(0.03*k,1.6*k),(0.0,1.9*k)],6,layer,tint)
    # ---- walls with openings, in the frame of wall() ----
    def opening(s,u0,u1,v0,v1,o,wall='plaster',tint=W,trim='stone',trim_tint=W,seed=0):
        """one bay of wall with one opening. o: w, h, sill, arch, depth, win=(layer, cell or None), frame, hood, sillbox, key, shutters"""
        c=(u0+u1)/2+o.get('du',0); w=min(o.get('w',1.3),u1-u0-0.1); a,b=c-w/2,c+w/2; y0=v0+o.get('sill',0.0); h=o.get('h',2.4); dep=o.get('depth',0.28); ar=o.get('arch',False)
        r=w/2; ys=y0+h-(r if ar else 0); y1=y0+h
        def q(p): s.poly([(x,y,0) for x,y in p],wall,tint)
        q([(u0,v0),(a,v0),(a,v1),(u0,v1)]); q([(b,v0),(u1,v0),(u1,v1),(b,v1)])
        if y0-v0>1e-3: q([(a,v0),(b,v0),(b,y0),(a,y0)])
        if ar:
            k=o.get('seg',10); A=[(c-r*math.cos(math.pi*i/k),ys+r*math.sin(math.pi*i/k)) for i in range(k+1)]
            for i in range(k):
                p1,p2=A[i],A[i+1]
                if v1-y1>1e-3 or True: q([p1,p2,(p2[0],v1),(p1[0],v1)])
        else:
            A=[(a,y1),(b,y1)]
            if v1-y1>1e-3: q([(a,y1),(b,y1),(b,v1),(a,v1)])
        S=[(b,y0)]+[(x,y) for x,y in A[::-1]]+[(a,y0)]           # the edge of the hole, from the right foot over the top to the left foot
        ao=s.ao; s.ao=ao*0.62
        for i in range(len(S)-1): p1,p2=S[i],S[i+1]; s.poly([(p1[0],p1[1],0),(p2[0],p2[1],0),(p2[0],p2[1],-dep),(p1[0],p1[1],-dep)],trim,trim_tint)
        s.poly([(a,y0,0),(b,y0,0),(b,y0,-dep),(a,y0,-dep)],trim,trim_tint); s.ao=ao
        lay,cell=o.get('win',('win_a',None))
        if lay:
            if cell is None: cell=(seed*7919+int(abs(s.f.o[0]*13+s.f.o[2]*7+s.f.o[1]*3)))%4
            if lay in('win_a','win_b','win_c'):
                cu,cv=(cell%2)*0.5+0.003,(cell//2)*0.5+0.003; e=0.494; f=lambda x,y:(cu+(x-a)/w*e,cv+(1-(y-y0)/h)*e)
            else: T=TILE[lay]; f=lambda x,y:((x-a)/T,-(y-y0)/T)
            P=[(a,y0),(b,y0)]+[(x,y) for x,y in A[::-1]]
            s.poly([(x,y,-dep) for x,y in P],lay,o.get('win_tint',W),[f(x,y) for x,y in P])
        fw=o.get('frame',0)
        if fw:                                                  # a raised surround
            t=o.get('raise',0.07); O=[]
            m=len(S)
            for i,(x,y) in enumerate(S):
                if i==0: O.append((x+fw,y))
                elif i==m-1: O.append((x-fw,y))
                elif ar: d=math.hypot(x-c,y-ys) or 1; O.append((c+(x-c)*(1+fw/d),ys+(y-ys)*(1+fw/d)))
                else: O.append((x+(fw if x>c else -fw),y+fw))
            for i in range(m-1):
                s.poly([(S[i][0],S[i][1],t),(O[i][0],O[i][1],t),(O[i+1][0],O[i+1][1],t),(S[i+1][0],S[i+1][1],t)],trim,trim_tint)
                s.poly([(O[i][0],O[i][1],t),(O[i][0],O[i][1],0),(O[i+1][0],O[i+1][1],0),(O[i+1][0],O[i+1][1],t)],trim,trim_tint)
                s.poly([(S[i+1][0],S[i+1][1],t),(S[i+1][0],S[i+1][1],0),(S[i][0],S[i][1],0),(S[i][0],S[i][1],t)],trim,trim_tint)
        if o.get('sillbox'): s.box(a-0.12-fw,b+0.12+fw,y0-0.14,y0,0,0.18,trim,trim_tint)
        k=o.get('hood'); top=y1+fw
        if k=='flat': s.box(a-fw-0.12,b+fw+0.12,top+0.08,top+0.24,0,0.26,trim,trim_tint)
        elif k in('ped','arc'):
            x0,x1=a-fw-0.15,b+fw+0.15; y=top+0.1; s.box(x0,x1,y,y+0.13,0,0.28,trim,trim_tint); hh=(x1-x0)*0.2; cc=(x0+x1)/2
            C=[(x1,y+0.13)]+([(cc,y+0.13+hh)] if k=='ped' else [(cc+(x1-x0)/2*math.cos(math.pi*i/6),y+0.13+hh*math.sin(math.pi*i/6)) for i in range(1,6)])+[(x0,y+0.13)]
            s.poly([(x,yy,0.20) for x,yy in C],trim,trim_tint)
            for i in range(len(C)-1): s.poly([(C[i][0],C[i][1],0.20),(C[i][0],C[i][1],0),(C[i+1][0],C[i+1][1],0),(C[i+1][0],C[i+1][1],0.20)],trim,trim_tint)
        if o.get('key'):
            with s.push((c,y1,0)): s.poly([(-0.14,-0.05,0.16),(0.14,-0.05,0.16),(0.20,0.42,0.2),(-0.20,0.42,0.2)],trim,trim_tint); s.poly([(0.14,-0.05,0.16),(0.14,-0.05,0),(0.20,0.42,0),(0.20,0.42,0.2)],trim,trim_tint); s.poly([(-0.14,-0.05,0),(-0.14,-0.05,0.16),(-0.20,0.42,0.2),(-0.20,0.42,0)],trim,trim_tint); s.poly([(-0.2,0.42,0.2),(0.2,0.42,0.2),(0.2,0.42,0),(-0.2,0.42,0)],trim,trim_tint)
        if o.get('shutters'):
            sw=w*0.48; t=o['shutters']
            for x in(a-sw-0.03-fw,b+0.03+fw):
                s.poly([(x,y0,0.06),(x+sw,y0,0.06),(x+sw,y1,0.06),(x,y1,0.06)],'shutter',t,[(0,h),(1 if sw>0.6 else 0.5,h),(1 if sw>0.6 else 0.5,0),(0,0)]); s.box(x,x+sw,y0,y1,0,0.06,'shutter',t,'bf')
    def balcony(s,u0,u1,v,dep=0.9,kind='iron',h=1.0,tint=W,layer='stone',brackets=True,rail_tint=W):
        s.box(u0,u1,v-0.18,v,0,dep,layer,tint,'b')
        if brackets:
            for u in (u0+0.25,u1-0.25): s.poly([(u-0.1,v-0.18,dep*0.75),(u-0.1,v-0.65,0.0),(u+0.1,v-0.65,0.0),(u+0.1,v-0.18,dep*0.75)],layer,tint); s.poly([(u-0.1,v-0.18,0),(u-0.1,v-0.65,0),(u-0.1,v-0.18,dep*0.75)],layer,tint); s.poly([(u+0.1,v-0.18,0),(u+0.1,v-0.18,dep*0.75),(u+0.1,v-0.65,0)],layer,tint)
        d=dep-0.07; p=[(u0+0.05,0),(u0+0.05,d),(u1-0.05,d),(u1-0.05,0)]
        if kind=='stone':
            for i in range(3): s.card(p[i],p[i+1],v,h-0.14,'baluster',tint)
            s.sweep(p,v+h-0.14,[(-0.1,0),(0.1,0),(0.1,0.14),(-0.1,0.14)],layer,tint,False,ends=False)
        elif kind=='glass':
            for i in range(3): s.card(p[i],p[i+1],v,h,'glass',rail_tint)
        elif kind:
            u=0
            for i in range(3): u=s.card(p[i],p[i+1],v,h,kind,rail_tint,u0=u)
    def pilaster(s,u,v0,v1,w=0.5,t=0.12,layer='stone',tint=W,cap=0.45):
        s.box(u-w/2,u+w/2,v0,v1,0,t,layer,tint,'bdu'); s.box(u-w/2-0.08,u+w/2+0.08,v0,v0+0.35,0,t+0.07,layer,tint,'bd')
        if cap: s.box(u-w/2-0.06,u+w/2+0.06,v1-cap,v1-cap+0.08,0,t+0.05,layer,tint); s.box(u-w/2-0.12,u+w/2+0.12,v1-0.14,v1,0,t+0.12,layer,tint)
    def column(s,c,h,r,layer='stone',tint=W,n=12):
        s.box(c[0]-r*1.35,c[0]+r*1.35,c[1],c[1]+r*0.5,c[2]-r*1.35,c[2]+r*1.35,layer,tint,'d')
        s.lathe(c,[(r*1.25,r*0.5),(r*1.25,r*0.8),(r*1.02,r*1.0),(r,h*0.35),(r*0.86,h-r*2.0),(r*1.0,h-r*1.8),(r*0.95,h-r*1.6),(r*1.3,h-r*0.6)],n,layer,tint)
        s.box(c[0]-r*1.45,c[0]+r*1.45,c[1]+h-r*0.6,c[1]+h,c[2]-r*1.45,c[2]+r*1.45,layer,tint,'')
    def facade(s,a,b,y,floors,bay=3.6,wall='plaster',tint=W,trim='stone',trim_tint=W,seed=0,quoin=0,n=None,skip=()):
        """a wall from a to b with floors of equal bays. A floor: h and the keys of opening(); balcony=(kind, depth), pil=(width, raise),
        band=[(out, up)...] a course on top, wall/tint of its own, every=k (openings only in every k-th bay), blank"""
        with s.wall(a,b,y):
            L=s.L; k=n or max(1,round(L/bay)); v=0.0
            for fi,o in enumerate(floors):
                h=o['H']; wl,wt=o.get('wall',wall),o.get('tint',tint)
                if L<1.7 or o.get('blank'): s.poly([(0,v,0),(L,v,0),(L,v+h,0),(0,v+h,0)],wl,wt)
                else:
                    for i in range(k):
                        u0,u1=L*i/k,L*(i+1)/k; oo=o if not callable(o.get('pick')) else dict(o,**o['pick'](i,k))
                        if oo.get('none') or i in skip: s.poly([(u0,v,0),(u1,v,0),(u1,v+h,0),(u0,v+h,0)],wl,wt); continue
                        s.opening(u0,u1,v,v+h,oo,wl,wt,trim,trim_tint,seed+i*3+fi*5)
                        bc=oo.get('balcony')
                        if bc and not o.get('long'): c=(u0+u1)/2; ww=min((u1-u0)*0.5-0.05,oo.get('w',1.3)/2+0.55); s.balcony(c-ww,c+ww,v+oo.get('sill',0),bc[1],bc[0],1.0,trim_tint,trim)
                    if o.get('long') and o.get('balcony'): s.balcony(0.1,L-0.1,v,o['balcony'][1],o['balcony'][0],1.0,trim_tint,trim)
                    if o.get('pil'):
                        for i in range(k+1): s.pilaster(min(max(L*i/k,o['pil'][0]/2),L-o['pil'][0]/2),v,v+h,o['pil'][0],o['pil'][1],trim,trim_tint)
                if quoin:
                    z=v
                    while z<v+h-0.3: m=quoin*(1.0 if int(z/0.6)%2 else 0.65); s.box(0,m,z+0.02,z+0.58,0,0.05,trim,trim_tint,'bdu'); s.box(L-m,L,z+0.02,z+0.58,0,0.05,trim,trim_tint,'bdu'); z+=0.6
                v+=h
        return v
    def dormer(s,u,y,w,h,back,front=0.15,roof='slate',tint=W,trim='stone',trim_tint=W,arch=True):
        """a window standing in a mansard, in the frame of the wall below; back = how far the roof runs back at its top"""
        r=w/2+0.22; s.box(u-r,u+r,y,y+h,-back,front,trim,trim_tint,'fdb'); s.poly([(u-w/2-0.22,y,front),(u-w/2,y,front),(u-w/2,y+h,front),(u-w/2-0.22,y+h,front)],trim,trim_tint); s.poly([(u+w/2,y,front),(u+w/2+0.22,y,front),(u+w/2+0.22,y+h,front),(u+w/2,y+h,front)],trim,trim_tint)
        c=(int(abs(u*7+s.f.o[0]*3))%4); cu,cv=(c%2)*0.5+0.003,(c//2)*0.5+0.003; e=0.494; s.poly([(u-w/2,y,front-0.12),(u+w/2,y,front-0.12),(u+w/2,y+h,front-0.12),(u-w/2,y+h,front-0.12)],'win_a',W,[(cu,cv+e),(cu+e,cv+e),(cu+e,cv),(cu,cv)])
        A=[(u+r*1.12*math.cos(math.pi*i/6),y+h+r*0.75*math.sin(math.pi*i/6)) for i in range(7)] if arch else [(u+r*1.12,y+h),(u,y+h+r*0.7),(u-r*1.12,y+h)]
        s.poly([(x,yy,front+0.1) for x,yy in A],trim,trim_tint)
        for i in range(len(A)-1): s.poly([(A[i][0],A[i][1],front+0.1),(A[i][0],A[i][1],-back),(A[i+1][0],A[i+1][1],-back),(A[i+1][0],A[i+1][1],front+0.1)],roof,tint)
    def mansard(s,ring,y,h,inset,roof='slate',tint=W,top='gravel',top_tint=W,dormers=None,trim_tint=W,curve=0.35,cap=True):
        """a steep roof around a ring, slightly hollow; dormers=(every m, width, height, up)"""
        P=[(0,0),(inset*0.55,h*0.5-0.0),(inset*0.86,h*0.82),(inset,h)] if curve else [(0,0),(inset,h)]
        R=[offset(ring,-i) for i,_ in P]; n=len(ring)
        for k in range(len(P)-1):
            for i in range(n):
                j=(i+1)%n; s.poly([(R[k][i][0],y+P[k][1],R[k][i][1]),(R[k][j][0],y+P[k][1],R[k][j][1]),(R[k+1][j][0],y+P[k+1][1],R[k+1][j][1]),(R[k+1][i][0],y+P[k+1][1],R[k+1][i][1])],roof,tint)
        if top: s.flat(R[-1],y+h,top,top_tint)
        if cap: s.sweep(R[-1],y+h-0.1,[(0.0,0),(0.18,0.05),(0.18,0.25),(-0.1,0.3)],'stone',mul(tint,0.9))
        if dormers:
            ev,w,hh,up=dormers
            for i in range(n):
                a,b=ring[i],ring[(i+1)%n]; l=math.hypot(b[0]-a[0],b[1]-a[1]); k=int(round(l/ev))
                if l<ev*0.9: continue
                with s.wall(a,b,y):
                    for q in range(k): s.dormer(l*(q+0.5)/k,up,w,hh,inset*0.9,-inset*0.25,roof,tint,'stone',trim_tint)
        return R[-1]
    def sign(s,u,v,w,ww,hh,what,back=0.1,frame=(0.5,0.4,0.25)):
        a,b,c,d=SIGN[what]; e=0.004; s.poly([(u-ww/2,v,w),(u+ww/2,v,w),(u+ww/2,v+hh,w),(u-ww/2,v+hh,w)],'signs',W,[(a+e,d-e),(c-e,d-e),(c-e,b+e),(a+e,b+e)])
        if back: s.box(u-ww/2-0.05,u+ww/2+0.05,v-0.05,v+hh+0.05,w-back,w-0.01,'stone',frame,'b')
    def flag(s,c,h=9.0,k=2.4,pole=(0.9,0.9,0.9),deg=20.0,mast=True):
        """Monaco's flag, red over white, on a white pole with a gilt ball; the cloth waves a little"""
        if mast: s.cyl(c,0.06,h,6,'gelcoat',pole,0.035,False); s.lathe((c[0],c[1]+h,c[2]),[(0.02,0),(0.09,0.07),(0.09,0.13),(0,0.2)],6,'gold')
        a=math.radians(deg); n=6; A=[]
        for i in range(n+1): t=i/n; b=0.14*k*t*math.sin(t*7.0); A.append((c[0]+math.cos(a)*k*t-math.sin(a)*b,c[2]+math.sin(a)*k*t+math.cos(a)*b,-0.10*k*t))
        for i in range(n):
            p,q=A[i],A[i+1]; y=c[1]+h-0.25; hh=k*0.72; u0,u1=.51+.48*i/n,.51+.48*(i+1)/n
            f=[(p[0],y-hh+p[2],p[1]),(q[0],y-hh+q[2],q[1]),(q[0],y+q[2],q[1]),(p[0],y+p[2],p[1])]; uv=[(u0,.99),(u1,.99),(u1,.51),(u0,.51)]; s.poly(f,'signs',W,uv); s.poly(f[::-1],'signs',W,uv[::-1])
    def jet(s,p,q,a,r):
        """a piece of a water jet (radius, height) from p to q in the direction a: two crossed veils of glass"""
        A=(p[0]*math.cos(a),p[1],p[0]*math.sin(a)); B=(q[0]*math.cos(a),q[1],q[0]*math.sin(a)); d=norm(sub(B,A)); x=norm(cross(d,(0.3,0.1,0.95))); y=cross(d,x)
        for e in(x,y): s.poly([tuple(A[i]-e[i]*r for i in range(3)),tuple(A[i]+e[i]*r for i in range(3)),tuple(B[i]+e[i]*r*1.4 for i in range(3)),tuple(B[i]-e[i]*r*1.4 for i in range(3))],'stone',(1.6,1.65,1.7),mat='glass')
    def stamp(s,V,T,N,c,k,layer,tint=W,yaw=0.0):
        """a ready mesh (vertices, triangles, normals) at c, k times its size"""
        ca,sa=math.cos(math.radians(yaw)),math.sin(math.radians(yaw)); q=lambda v:(v[0]*ca-v[2]*sa,v[1],v[0]*sa+v[2]*ca); TT=TILE.get(layer,1.0)
        for t in T:
            P=[s.f.p(tuple(c[i]+k*q(V[j])[i] for i in range(3))) for j in t]; n=[norm(s.f.v(q(N[j]))) for j in t]; s.tri(tuple(P),tuple(n),tuple((p[0]/TT+p[2]/TT,-p[1]/TT) for p in P),layer,tint)
    def count(s): return sum(len(v) for v in s.t.values())

GENERAL=[(0.0,0.0),(0.10,0.06),(0.10,0.16),(0.22,0.26),(0.30,0.34),(0.30,0.46),(0.05,0.50),(-0.1,0.50)]          # a string course
CORNICE=[(0.0,0.0),(0.12,0.05),(0.12,0.65),(0.30,0.72),(0.42,0.95),(0.75,1.05),(0.80,1.25),(0.80,1.38),(0.1,1.45),(-0.2,1.45)]   # with a frieze in step 1

# ---- export ------------------------------------------------------------------------------------------------------------
def bake_ao(P,N,tris,ground=None,rays=20,reach=7.0,seed=3):
    """how much sky each corner sees (0..1), with the model itself as the only thing in the way"""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    V=[Vector(p) for p in P.tolist()]; bvh=BVHTree.FromPolygons(V,tris.tolist()); rng=np.random.default_rng(seed)
    q=rng.random((rays,2)); r=np.sqrt(q[:,0]*0.96); a=2*np.pi*q[:,1]; loc=np.stack([r*np.cos(a),r*np.sin(a),np.sqrt(1-r*r)],1)
    key=np.round(np.concatenate([P*50,N*4],1)).astype(np.int64); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); out=np.ones(len(ix),dtype=np.float32)
    for k,i in enumerate(ix):
        n=N[i]; t=np.cross(n,[0,1,0] if abs(n[1])<0.9 else [1,0,0]); t/=np.linalg.norm(t)+1e-9; b=np.cross(n,t); D=loc[:,:1]*t+loc[:,1:2]*b+loc[:,2:]*n; o=Vector(P[i]+n*0.04); s=0.0; w=0.0
        for d in D.tolist():
            v=Vector(d); h=bvh.ray_cast(o,v,reach)
            if h[0] is None: s+=1.0; w+=1.0
            elif h[1].dot(v)<0.0: s+=0.6*min(h[3]/reach,1.0)**0.6; w+=1.0     # a back face: the corner is buried in another piece, that ray says nothing
        out[k]=s/w if w>rays*0.3 else 0.9
    return out[np.ravel(inv)]
def save(path,meshes,anchor=(0,0),ao=True,rays=20,bounds=None):
    """writes the meshes to one .glb (node names = mesh names), positions relative to anchor (x, z)"""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); mats={k:bpy.data.materials.new(k) for k in MATS}; total={}
    from mathutils import Vector
    for m in meshes:
        P=[];N=[];U=[];C=[];X=[];M=[];used=[k for k in MATS if m.t[k]]
        for mi,k in enumerate(used):
            for p,n,uv,c,g,a in m.t[k]: P.extend(p); N.extend(n); U.extend(uv); C.extend([c]*3); X.extend([(a,g)]*3); M.append(mi)
        P=np.array(P,dtype=np.float64); N=np.array(N); U=np.array(U); C=np.array(C,dtype=np.float32); X=np.array(X,dtype=np.float32); P[:,0]-=anchor[0]; P[:,2]-=anchor[1]
        T=np.arange(len(P)).reshape(-1,3); e=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); ok=np.linalg.norm(e,axis=1)>1e-7
        if ao: X[:,0]*=bake_ao(P,N,T[ok],rays=rays)
        # weld what is the same in everything
        col=np.concatenate([np.clip(C[:,:3]*0.5,0,1),(C[:,3:]/255.0)],1)
        key=np.concatenate([np.round(P*1000),np.round(N*200),np.round(U*2000),np.round(col*255),np.round(X*32),np.repeat(np.array(M),3)[:,None]],1).astype(np.int64)
        _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=np.ravel(inv); F=inv.reshape(-1,3); good=ok&(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2]); F=F[good]; fm=np.array(M)[good]
        P,N,U,col,X=P[ix],N[ix],U[ix],col[ix],X[ix]; B=np.stack([P[:,0],-P[:,2],P[:,1]],1); BN=np.stack([N[:,0],-N[:,2],N[:,1]],1)
        me=bpy.data.meshes.new(m.name); me.vertices.add(len(B)); me.vertices.foreach_set('co',B.astype(np.float32).ravel()); nf=len(F); me.loops.add(nf*3); me.loops.foreach_set('vertex_index',F.ravel().astype(np.int32)); me.polygons.add(nf)
        me.polygons.foreach_set('loop_start',np.arange(0,nf*3,3,dtype=np.int32))
        for k in used: me.materials.append(mats[k])
        me.polygons.foreach_set('material_index',fm.astype(np.int32)); li=F.ravel()
        uv=me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv',np.stack([U[li,0],1-U[li,1]],1).astype(np.float32).ravel()); uv2=me.uv_layers.new(name='UV2'); uv2.data.foreach_set('uv',np.stack([X[li,0],1-X[li,1]],1).astype(np.float32).ravel())
        ca=me.color_attributes.new('Col','FLOAT_COLOR','CORNER'); ca.data.foreach_set('color',col[li].astype(np.float32).ravel()); me.color_attributes.active_color=ca
        me.update(calc_edges=True); me.polygons.foreach_set('use_smooth',np.ones(nf,dtype=bool)); me.normals_split_custom_set([tuple(v) for v in BN[li].tolist()])
        ob=bpy.data.objects.new(m.name,me); bpy.context.scene.collection.objects.link(ob); total[m.name]=(nf,len(B))
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',export_yup=True,export_apply=False,export_normals=True,export_tangents=False,export_materials='EXPORT',export_vertex_color='ACTIVE',export_all_vertex_colors=False,export_animations=False,export_skins=False,export_morph=False,export_cameras=False,export_lights=False)
    imp(path); print(os.path.basename(path),{k:'%d tris %d verts'%v for k,v in total.items()},os.path.getsize(path)//1024,'KB'); return total
def imp(path):
    """import settings: LODs, no tangents (the shader makes its own), compressed attributes"""
    open(path+'.import','w').write(f'''[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="res://{os.path.relpath(path,'.')}"

[params]

nodes/root_type=""
nodes/root_name=""
nodes/apply_root_scale=true
nodes/root_scale=1.0
meshes/ensure_tangents=false
meshes/generate_lods=true
meshes/create_shadow_meshes=true
meshes/light_baking=0
meshes/lightmap_texel_size=0.2
meshes/force_disable_compression=false
skins/use_named_skins=true
animation/import=false
materials/extract=0
gltf/naming_version=2
gltf/embedded_image_handling=0
''')
def road_line(extra=3.0):
    """the road with its walls, `extra` metres wider on both sides (shapely)"""
    from shapely.geometry import LineString
    p=json.load(open(SITE+'road.json'))['points']; l=[(q[0],q[1]) for q in p]; l.append(l[0]); return LineString(l).buffer(max(q[4] for q in p)/2+extra)

def ground(x,z,H={}):
    """the land's height above the sea (ground.bin), as site.height() gives it"""
    if not H: g=json.load(open(SITE+'ground.json')); H['g']=g; H['h']=np.fromfile(SITE+'ground.bin','<f4').reshape(g['nz'],g['nx'])
    g,h=H['g'],H['h']; a=min(max((x-g['x0'])/g['step'],0),g['nx']-1.001); b=min(max((z-g['z0'])/g['step'],0),g['nz']-1.001); i,k=int(a),int(b); a-=i; b-=k
    return float((h[k,i]*(1-a)+h[k,i+1]*a)*(1-b)+(h[k+1,i]*(1-a)+h[k+1,i+1]*a)*b)
def paving(m,area,y0,frame,layer='ashlar',tint=(1.10,1.05,0.96),lift=0.10,cell=1.5,T=2.4):
    """a raised pavement laid over the ground: area (shapely, in the site's frame), y0 = the model's zero above the sea, frame = (u, w)
    axes of the slabs; with a kerb all round"""
    from shapely.geometry import box as sq
    from shapely import affinity
    (ux,uz),(wx,wz)=frame; inv=lambda x,z:(x*ux+z*uz,x*wx+z*wz); fwd=lambda u,w:(u*ux+w*wx,u*uz+w*wz); h=lambda x,z:ground(x,z)-y0+lift
    for r in shapes(area,6,0.1):
        P=Polygon_([inv(x,z) for x,z in r]).buffer(0); a,b,c,d=P.bounds
        for i in range(int(math.floor(a/cell)),int(math.ceil(c/cell))):
            for j in range(int(math.floor(b/cell)),int(math.ceil(d/cell))):
                g=P.intersection(sq(i*cell,j*cell,(i+1)*cell,(j+1)*cell))
                for q in (g.geoms if hasattr(g,'geoms') else [g]):
                    if q.geom_type!='Polygon' or q.area<0.01: continue
                    e=orient([fwd(*t) for t in list(q.exterior.coords)[:-1]]); k=[(x,h(x,z),z) for x,z in e]; 
                    if len(k)>2 and norm(cross(sub(k[1],k[0]),sub(k[2],k[0])))[1]<0: k=k[::-1]
                    m.poly(k,layer,tint,[(inv(x,z)[0]/T,inv(x,z)[1]/T) for x,_,z in k])
        r=orient(r); n=len(r)
        for i in range(n):
            a_,b_=r[i],r[(i+1)%n]; L=math.hypot(b_[0]-a_[0],b_[1]-a_[1]); q=max(1,int(L/cell))
            for t in range(q):
                p=[(a_[0]+(b_[0]-a_[0])*v/q,a_[1]+(b_[1]-a_[1])*v/q) for v in(t,t+1)]; m.poly([(p[0][0],h(*p[0])-0.6,p[0][1]),(p[1][0],h(*p[1])-0.6,p[1][1]),(p[1][0],h(*p[1]),p[1][1]),(p[0][0],h(*p[0]),p[0][1])],'stone',(1.12,1.08,1.0))
def Polygon_(p):
    from shapely.geometry import Polygon
    return Polygon(p)
def figure(kind,cache={}):
    """a statue from a stick figure (Blender: skin modifier, smoothed, thinned): (vertices, triangles, normals), about 1.8 m tall"""
    if kind in cache: return cache[kind]
    import bpy
    B={ # name: (points with radius, bones)
     'stand':([(0,0.95,0,.15),(0,1.25,0,.14),(0,1.48,0,.15),(0,1.62,0.02,.06),(0,1.78,0.03,.10),(-.11,.5,.05,.09),(-.12,.05,0,.07),(.11,.5,.1,.09),(.12,.05,.05,.07),(-.24,1.42,0,.06),(-.36,1.2,.1,.05),(-.2,1.05,.24,.045),(.24,1.42,0,.06),(.42,1.62,.08,.05),(.5,1.95,.1,.045),(0,.55,-.05,.17)],[(0,1),(1,2),(2,3),(3,4),(0,5),(5,6),(0,7),(7,8),(2,9),(9,10),(10,11),(2,12),(12,13),(13,14),(0,15)]),
     'sit':([(0,.55,0,.18),(0,.85,.02,.15),(0,1.12,.02,.16),(0,1.27,.05,.06),(0,1.43,.08,.10),(-.16,.55,.38,.10),(-.2,.1,.5,.07),(.16,.6,.4,.10),(.3,.12,.42,.07),(-.26,1.06,.02,.06),(-.5,.85,.1,.05),(-.72,.7,.15,.045),(.26,1.06,.02,.06),(.36,.82,.2,.05),(.2,.7,.4,.045),(.5,.35,-.1,.12),(0,.25,0,.2)],[(0,1),(1,2),(2,3),(3,4),(0,5),(5,6),(0,7),(7,8),(2,9),(9,10),(10,11),(2,12),(12,13),(13,14),(0,15),(0,16)]),
     'lie':([(0,.30,0,.18),(.32,.45,0,.15),(.58,.66,.02,.15),(.68,.8,.05,.06),(.76,.95,.08,.10),(-.35,.42,.16,.10),(-.78,.16,.2,.07),(-.42,.22,.0,.10),(-.95,.1,.02,.07),(.62,.62,.24,.06),(.7,.35,.32,.05),(.95,.2,.3,.05),(.56,.7,-.2,.06),(.3,.62,-.3,.05),(.02,.52,-.1,.05)],[(0,1),(1,2),(2,3),(3,4),(0,5),(5,6),(0,7),(7,8),(2,9),(9,10),(10,11),(2,12),(12,13),(13,14)]),
    }[kind]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me=bpy.data.meshes.new('f'); me.from_pydata([(p[0],-p[2],p[1]) for p in B[0]],B[1],[]); ob=bpy.data.objects.new('f',me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active=ob; ob.select_set(True)
    sk=ob.modifiers.new('s','SKIN'); 
    for i,p in enumerate(B[0]): me.skin_vertices[0].data[i].radius=(p[3],p[3])
    me.skin_vertices[0].data[0].use_root=True; su=ob.modifiers.new('u','SUBSURF'); su.levels=1; de=ob.modifiers.new('d','DECIMATE'); de.ratio=0.55
    ev=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); m=ev.to_mesh(); m.calc_loop_triangles()
    V=[(v.co.x,v.co.z,-v.co.y) for v in m.vertices]; N=[(v.normal.x,v.normal.z,-v.normal.y) for v in m.vertices]; T=[tuple(t.vertices) for t in m.loop_triangles]
    cache[kind]=(V,T,N); return cache[kind]
def check(name,meshes,y0,extra=2.95,clear=9.0,at=(0,0)):
    """nothing within 3 m of the road's edge and less than 9 m above it; y0 = the zero level's height above the sea"""
    from shapely.geometry import Point
    from shapely.prepared import prep
    P=json.load(open(SITE+'road.json'))['points']; A=np.array([[q[0],q[1],q[2],q[4]/2] for q in P]); R=prep(road_line(extra)); bad=[]
    for m in meshes:
        for k in MATS:
            for t in m.t[k]:
                for p in t[0]:
                    p=(p[0]+at[0],p[1],p[2]+at[1])
                    if R.contains(Point(p[0],p[2])):
                        i=int(np.argmin((A[:,0]-p[0])**2+(A[:,1]-p[2])**2)); dy=p[1]+y0-A[i,2]
                        if -1.0<dy<clear: bad.append((round(p[0],1),round(dy,1),round(p[2],1),m.name))
    if bad: print('!!',name,'IN THE ROAD:',len(bad),sorted(set(bad))[:8])
    else: print(name,'is clear of the road')

def terraced(m,ring,y,n,fh=3.15,bay=3.8,step=0.0,depth=1.7,tint=(1.14,1.10,1.02),win=('win_b',None),fins=True,plants=(),parapet=0.95,rail=None,seed=0,skip=(),steps=None,upstand=None,awnings=(),share=0.3):
    """modern floors with balconies all round: slab and parapet (or a glass or bar rail), partition walls, sliding doors set back.
    upstand: a low parapet of this height with a pane of glass on it; plants: edges with flower boxes; awnings: the cloths' colours;
    steps: how far each edge steps back per floor (else `step` for all). Returns the ring of the last floor and the height above it"""
    e=len(ring); R=list(ring); own=lambda i: i in getattr(m,'part',range(e)); par=parapet if upstand is None else upstand
    for k in range(n):
        v=y+k*fh; pr=[(-depth,-0.26),(0,-0.26),(0,0.06 if rail else par)]+([(-0.14,0.06)] if rail else [(-0.15,par),(-0.15,0.03)])+[(-depth,0.03)]
        m.sweep(R,v,pr,'stone',tint)
        if rail: [m.card(R[i],R[(i+1)%e],v+0.05,1.02,rail,W) for i in range(e) if i not in skip and own(i)]
        elif upstand: G=offset(R,-0.08); [m.card(G[i],G[(i+1)%e],v+par,1.05-par,'glass',W) for i in range(e) if i not in skip and own(i)]
        I=offset(R,-depth)
        for i in range(e):
            if not own(i): continue
            a,b=I[i],I[(i+1)%e]; L=math.hypot(b[0]-a[0],b[1]-a[1]); rn=random.Random(k*97+i*13+seed)
            if L<0.4: continue
            with m.wall(a,b,v):
                if i in skip or L<1.8: m.poly([(0,0,0),(L,0,0),(L,fh-0.26,0),(0,fh-0.26,0)],'plaster',tint); continue
                q=max(1,round(L/bay))
                for j in range(q):
                    u0,u1=L*j/q,L*(j+1)/q; c=(j*5+k*3+i*7+seed+(j*k)%3)%4; cu,cv=(c%2)*0.5+0.003,(c//2)*0.5+0.003; h=fh-0.55
                    m.poly([(u0,0.03,0),(u1,0.03,0),(u1,h,0),(u0,h,0)],win[0],W,[(cu,cv+.494),(cu+.494,cv+.494),(cu+.494,cv),(cu,cv)]); m.poly([(u0,h,0),(u1,h,0),(u1,fh-0.26,0),(u0,fh-0.26,0)],'stone',mul(tint,0.92))
                    if fins and j>0: m.box(u0-0.09,u0+0.09,0,fh-0.26,0,depth-0.18,'stone',tint,'bud')
                    if awnings and rn.random()<share:          # a cloth rolled out over the balcony, further on some than on others
                        t=awnings[int(rn.random()*len(awnings))]; o=depth*(0.55+0.75*rn.random()); y0,y1=h+0.08,h-0.22-0.30*o; p=[(u0+.14,y0,.06),(u1-.14,y0,.06),(u1-.14,y1,o),(u0+.14,y1,o)]
                        m.poly(p[::-1],'canvas',t); m.poly(p,'canvas',mul(t,0.8)); m.poly([(u0+.14,y1-.22,o),(u1-.14,y1-.22,o),(u1-.14,y1,o),(u0+.14,y1,o)],'canvas',mul(t,0.94))
                    if upstand and rn.random()<0.34: bush(m,(u0+0.5+rn.random()*0.3,0.03,depth-0.55),0.34+0.12*rn.random(),1.0+0.5*rn.random())
            if i in plants:                                   # flower boxes on the parapet, bougainvillea hanging over some of them
                a,b=R[i],R[(i+1)%e]; L=math.hypot(b[0]-a[0],b[1]-a[1])
                with m.wall(a,b,v+par):
                    q=max(1,int(L/3.9))
                    for j in range(q):
                        if upstand and rn.random()<0.30: continue
                        u=L*(j+.5)/q; w=1.15+0.5*rn.random(); pink=rn.random()<0.28; t=((0.95,1.25,0.8),(1.05,1.35,0.85),(1.2,1.4,0.8))[(j+k)%3]; g=(2.0,0.62,1.35) if pink else mul(t,1.2); lo=0.30+0.5*rn.random()
                        m.poly([(u-w,-lo,0.10),(u+w,-lo+.12,0.10),(u+w*0.93,0.14,0.26),(u-w*0.9,0.20,0.26)],'grass',g if pink else t); m.poly([(u-w*0.9,0.20,0.26),(u+w*0.93,0.14,0.26),(u+w*0.9,0.22,-0.06),(u-w*0.9,0.24,-0.06)],'grass',g)
                        m.poly([(u-w,-lo,0.0),(u-w,-lo,0.10),(u-w*0.9,0.20,0.26),(u-w*0.9,0.24,-0.06)],'grass',t); m.poly([(u+w,-lo+.12,0.10),(u+w,-lo+.12,0.0),(u+w*0.9,0.22,-0.06),(u+w*0.93,0.14,0.26)],'grass',t)
        if k<n-1: R=offset(R,-step) if steps is None else inset(R,steps)
    return R,y+n*fh
def bush(m,c,r=0.4,h=1.1,tint=(1.05,1.35,0.85),pot=(1.05,0.62,0.42)):
    """a small shrub in a pot, for balconies and terraces seen from below"""
    m.lathe(c,[(r*0.62,0),(r*0.75,h*0.32)],5,'stone',pot); m.lathe((c[0],c[1]+h*0.28,c[2]),[(r*0.7,0),(r*1.15,h*0.3),(r*0.75,h*0.6),(0.0,h*0.78)],5,'grass',tint)
def inset(r,by):
    """each edge i moved inwards by by[i]; corners where the moved edges meet"""
    n=len(r); o=[]
    def line(i):
        a,b=r[i],r[(i+1)%n]; dx,dz=b[0]-a[0],b[1]-a[1]; l=math.hypot(dx,dz) or 1; nx,nz=-dz/l,dx/l; return (a[0]-nx*by[i],a[1]-nz*by[i],dx/l,dz/l)
    for i in range(n):
        x0,z0,dx0,dz0=line(i-1); x1,z1,dx1,dz1=line(i); det=dx0*dz1-dz0*dx1
        if abs(det)<0.15: o.append((x1,z1)); continue
        t=((x1-x0)*dz1-(z1-z0)*dx1)/det; o.append((x0+dx0*t,z0+dz0*t))
    return o
def shapes(poly,min_area=20,tol=0.2):
    """the rings of a shapely shape, oriented, big ones only"""
    return [orient(list(g.simplify(tol).exterior.coords)[:-1]) for g in getattr(poly,'geoms',[poly]) if g.geom_type=='Polygon' and g.area>min_area]
