"""Sainte-Dévote: the chapel by the first corner and the stone viaduct behind it.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/devote.py       (from the project's root)"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
OUT='assets/real/models/monaco/'; DARK=(0.24,0.26,0.28)

def devote():
    """the chapel of Sainte-Dévote in its gorge and the viaduct in front of it. y = 0 is 10 m above the sea.
    The real one stands 27 m further up its gorge, behind the bridge; the ground there has no gorge, so it stands before the bridge"""
    NL,UP=16.5,2.1                                             # the nave's length; its little square lies 12.1 m above the sea
    A=Mesh('devote'); V=Mesh('devote_viaduct'); OC=(1.24,1.08,0.78); TR=(1.25,1.22,1.12); ST=(1.05,0.98,0.86)
    f0,f1=(-218.7,-7.6),(-206.1,-13.9); L=math.hypot(f1[0]-f0[0],f1[1]-f0[1]); d=((f1[0]-f0[0])/L,(f1[1]-f0[1])/L); out=(-d[1],d[0])       # the front, seen from the harbour, left to right
    # which way does the front look: towards the harbour (south)
    if out[1]<0: f0,f1=f1,f0; d=(-d[0],-d[1]); out=(-d[1],d[0])
    q=lambda u,w:(f0[0]+d[0]*u+out[0]*w,f0[1]+d[1]*u+out[1]*w)
    nave=[q(L-2.4,-0.6),q(2.4,-0.6),q(2.4,-NL),q(L-2.4,-NL)]; ail=[q(L-0.2,-3),q(0.2,-3),q(0.2,4-NL),q(L-0.2,4-NL)]
    if area2(nave)>0: nave=nave[::-1]
    if area2(ail)>0: ail=ail[::-1]
    A.push((0,UP,0))
    A.sweep(ail,-8,[(0.15,0),(0.15,8.4),(0,8.5)],'blocks',ST)
    for i in range(4): A.facade(ail[i],ail[(i+1)%4],0,[dict(H=6.2,w=1.1,h=3.2,sill=1.8,arch=True,win=('win_c',0),frame=0.16)],bay=4.4,tint=OC,trim_tint=TR,seed=i)
    A.sweep(ail,5.8,GENERAL,'stone',TR); A.flat(offset(ail,0.2),6.3,'clay')
    for i in range(4): A.facade(nave[i],nave[(i+1)%4],6.0,[dict(H=5.2,w=1.2,h=2.4,sill=1.4,arch=True,win=('win_c',0),frame=0.16)],bay=4.4,tint=OC,trim_tint=TR,seed=i)
    A.sweep(nave,10.8,GENERAL,'stone',TR)
    # the clay roof
    e0,e1,e2,e3=q(2.0,-0.4),q(L-2.0,-0.4),q(L-2.0,-NL-0.4),q(2.0,-NL-0.4); g0,g1=q(L/2,-0.4),q(L/2,-NL-0.4); y0,y1=11.2,14.6
    for a,b,c_,d_ in((e1,e2,g1,g0),(e3,e0,g0,g1)):
        t=[(a[0],y0,a[1]),(b[0],y0,b[1]),(c_[0],y1,c_[1]),(d_[0],y1,d_[1])]; A.poly(t if norm(cross(sub(t[1],t[0]),sub(t[2],t[0])))[1]>0 else t[::-1],'clay')
    t=[(e3[0],y0,e3[1]),(e2[0],y0,e2[1]),(g1[0],y1,g1[1])]; A.poly(t,'plaster',OC); A.poly(t[::-1],'plaster',OC)
    with A.push((f0[0],0,f0[1]),(d[0],0,d[1])):                 # the front: porch of three arches, pilasters, rose window, gable with a cross
        A.box(1.6,L-1.6,0,11.4,-1.2,0,'plaster',OC,'bdu'); P=[(1.2,11.3,0.05),(L-1.2,11.3,0.05),(L/2,16.0,0.05)]; A.poly(P,'plaster',OC); A.poly([(L-1.2,11.3,-1.0),(1.2,11.3,-1.0),(L/2,16.0,-1.0)],'plaster',OC)
        for a,b in(((L-0.8,11.25),(L/2,16.35)),((L/2,16.35),(0.8,11.25))): A.poly([(a[0],a[1],0.45),(a[0],a[1],-1.2),(b[0],b[1],-1.2),(b[0],b[1],0.45)],'stone',TR); A.poly([(a[0],a[1]-0.55,0.45),(a[0],a[1],0.45),(b[0],b[1],0.45),(b[0],b[1]-0.55,0.45)],'stone',TR); A.poly([(b[0],b[1]-0.55,0.45),(b[0],b[1]-0.55,0.0),(a[0],a[1]-0.55,0.0),(a[0],a[1]-0.55,0.45)],'stone',mul(TR,0.8))
        A.box(0.9,L-0.9,10.9,11.35,-0.5,0.5,'stone',TR,'b'); A.box(1.3,L-1.3,6.3,6.8,-0.5,0.35,'stone',TR,'b')
        for u in(1.9,4.4,L-4.4,L-1.9): A.pilaster(u,0.6,6.3,0.6,0.22,'stone',TR); A.pilaster(u,6.8,10.9,0.55,0.18,'stone',TR)
        with A.push((0,0,0.03)): A.opening(L/2-2.1,L/2+2.1,0.6,6.3,dict(w=2.3,h=4.9,arch=True,win=('win_c',2),win_tint=(1.1,0.75,0.5),frame=0.35,depth=0.4),'plaster',OC,'stone',TR); [A.opening(u-1.2,u+1.2,0.6,6.3,dict(w=1.1,h=2.9,sill=1.2,arch=True,win=('win_c',0),frame=0.2,depth=0.3),'plaster',OC,'stone',TR) for u in(3.15,L-3.15)]
        K=16; c=(L/2,8.9); O=[(c[0]+1.35*math.cos(2*math.pi*i/K),c[1]+1.35*math.sin(2*math.pi*i/K)) for i in range(K)]; A.poly([(x,y,0.16) for x,y in O],'stone',TR); A.poly([(c[0]+(x-c[0])*.74,c[1]+(y-c[1])*.74,0.2) for x,y in O],'win_c',(1.2,1.3,1.9),[(0.25+.24*(x-c[0])/1.35,0.25-.24*(y-c[1])/1.35) for x,y in O])
        A.box(L/2-0.1,L/2+0.1,16.2,18.2,-0.2,0.0,'gold',(1,1,1),'d'); A.box(L/2-0.55,L/2+0.55,17.3,17.5,-0.2,0.0,'gold',(1,1,1),'')
        for k in range(4): A.box(1.0-0.4*(3-k),L-1.0+0.4*(3-k),-2,0.15*(k+1),0,3.2+0.36*(3-k),'stone',(1.1,1.05,0.96),'bd')
    # the bell tower at the back of the nave
    x,z=q(L-1.4,4.5-NL); 
    with A.push((x,0,z),(d[0],0,d[1])):
        h=2.1; sq=[(-h,h),(h,h),(h,-h),(-h,-h)]
        for i in range(4): A.facade(sq[i],sq[(i+1)%4],0,[dict(H=13.5,blank=True),dict(H=4.6,w=1.5,h=3.2,sill=0.7,arch=True,win=('ship_glass',0),frame=0.2,depth=0.6)],n=1,tint=OC,trim_tint=TR)
        A.sweep(sq,13.1,GENERAL,'stone',TR); A.sweep(sq,17.8,GENERAL,'stone',TR); A.loft([[(p[0]*s,18.3+y,p[1]*s) for p in sq] for s,y in((1.08,0),(0.9,0.9),(0.5,2.6),(0.02,5.4))],'clay',W,smooth=False); A.finial((0,23.6,0),1.1)
    A.pop()
    # the viaduct: arches of dressed stone along the real bridge, a parapet, lamps
    ax=[(-246.6,-17.0),(-234.6,-24.1),(-222.3,-30.8),(-209.8,-37.0),(-197.1,-42.8),(-184.1,-48.1),(-171.0,-52.9),(-157.7,-57.3)]; S=[0]
    for i in range(1,len(ax)): S.append(S[-1]+math.hypot(ax[i][0]-ax[i-1][0],ax[i][1]-ax[i-1][1]))
    def pt(s,w):
        i=min(max(int(np.searchsorted(S,s)-1),0),len(ax)-2); l=S[i+1]-S[i]; e=((ax[i+1][0]-ax[i][0])/l,(ax[i+1][1]-ax[i][1])/l); t=s-S[i]; return (ax[i][0]+e[0]*t-e[1]*w,ax[i][1]+e[1]*t+e[0]*w)      # w > 0: the harbour side
    top=16.5; HW=4.7; tot=S[-1]; spans=[(3.0,13.0),(16.0,28.0),(31.0,49.0),(52.0,64.0),(67.0,79.0),(82.0,93.0)]; prev=0.0; ST2=(1.35,1.22,1.02)
    def face(s0,s1,y0a,y0b,sd): 
        a,b=pt(s0,sd*HW),pt(s1,sd*HW); t=[(a[0],y0a,a[1]),(b[0],y0b,b[1]),(b[0],top,b[1]),(a[0],top,a[1])]; V.poly(t if sd>0 else [t[1],t[0],t[3],t[2]],'blocks',ST2)
    for s0,s1 in spans+[(tot,tot)]:
        for sd in(1,-1): face(prev,min(s0,tot),-12,-12,sd)
        if s0<tot:
            r=(s1-s0)/2; c=(s0+s1)/2; spring=top-1.5-r; K=14; An=[(c-r*math.cos(math.pi*k/K),spring+r*math.sin(math.pi*k/K)) for k in range(K+1)]
            for k in range(K):
                for sd in(1,-1): face(An[k][0],An[k+1][0],An[k][1],An[k+1][1],sd)
                a,b,c_,d_=pt(An[k][0],HW),pt(An[k+1][0],HW),pt(An[k+1][0],-HW),pt(An[k][0],-HW); V.ao=0.7; V.poly([(a[0],An[k][1],a[1]),(d_[0],An[k][1],d_[1]),(c_[0],An[k+1][1],c_[1]),(b[0],An[k+1][1],b[1])],'blocks',mul(ST2,0.95)); V.ao=1.0
                for sd in(1,):                                   # the ring of voussoirs
                    o=[(c-(r+0.75)*math.cos(math.pi*j/K),spring+(r+0.75)*math.sin(math.pi*j/K)) for j in(k,k+1)]; g=lambda s,y,w:(pt(s,w)[0],y,pt(s,w)[1]); V.poly([g(An[k][0],An[k][1],HW+.12),g(An[k+1][0],An[k+1][1],HW+.12),g(o[1][0],o[1][1],HW+.12),g(o[0][0],o[0][1],HW+.12)],'stone',(1.2,1.12,0.98) if k%2 else (1.1,1.02,0.9))
            for sd,ss in((1,s0),(1,s1)):                       # the sides of the piers
                a,b=pt(ss,HW),pt(ss,-HW); t=[(a[0],-12,a[1]),(b[0],-12,b[1]),(b[0],spring,b[1]),(a[0],spring,a[1])]; V.poly(t if ss==s1 else t[::-1],'blocks',mul(ST2,0.95)); 
        prev=s1
    P1=[pt(s,HW) for s in np.linspace(0,tot,15)]; P2=[pt(s,-HW) for s in np.linspace(0,tot,15)]
    for path in(P1,P2[::-1]):
        pth=path if (lambda a,b:(-(b[1]-a[1])*(pt(tot/2,0)[0]-a[0])+(b[0]-a[0])*(pt(tot/2,0)[1]-a[1]))<0)(path[0],path[1]) else path[::-1]
        V.sweep(pth,top-0.5,[(0,0),(0.3,0.2),(0.3,0.55),(0,0.6)],'stone',(1.2,1.12,0.98),False); V.balustrade(offset(pth,-0.15,False),top+0.1,1.0,(1.15,1.08,0.96),False,post=5)
    for i in range(14): a,b,c_,d_=P1[i],P1[i+1],P2[i+1],P2[i]; t=[(a[0],top+.02,a[1]),(b[0],top+.02,b[1]),(c_[0],top+.02,c_[1]),(d_[0],top+.02,d_[1])]; V.poly(t if norm(cross(sub(t[1],t[0]),sub(t[2],t[0])))[1]>0 else t[::-1],'concrete',(0.5,0.5,0.52))
    for s in(10,30,50,70,90): x,z=pt(s,HW-0.5); V.tube((x,top,z),(x,top+5.5,z),0.06,'gelcoat',DARK,5); V.lathe((x,top+5.4,z),[(0,0),(0.22,0.1),(0.24,0.4),(0,0.6)],8,'gelcoat',(1.4,1.35,1.2))
    check('devote',[A,V],10.0); return save(OUT+'devote.glb',[A,V],(-225,-45),rays=16)
if __name__=='__main__': devote()
