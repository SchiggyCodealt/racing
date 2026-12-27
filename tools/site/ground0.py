"""First ground heights of a site: the height model bent to what is known exactly (the road, the sea, the quays)."""
import json,sys,numpy as np
from scipy.ndimage import map_coordinates,gaussian_filter,binary_dilation,distance_transform_edt
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
from shapely.geometry import shape,Point
from shapely.ops import unary_union
from PIL import Image,ImageDraw
geo,out=sys.argv[1],sys.argv[2]
r=json.load(open(f'{out}/road.json'));o=r['origin']
x0,z0,step,nx,nz=-900.,-1000.,4.,475,475
d=np.load(f'{geo}/dem.npz');H=gaussian_filter(d['h'],3);zz=int(d['z']);n=2**zz
xs=x0+np.arange(nx)*step;zs=z0+np.arange(nz)*step
X,Z=np.meshgrid(xs,zs);lon=o['lon']+X/o['kx'];lat=o['lat']-Z/o['ky']
base=map_coordinates(H,[((1-np.arcsinh(np.tan(np.radians(lat)))/np.pi)/2*n-d['Y0'])*256-.5,((lon+180)/360*n-d['X0'])*256-.5],order=1)
def ras(polys,v=1):
    im=Image.new('L',(nx,nz),0);dr=ImageDraw.Draw(im)
    for p in polys:
        q=[(((a-o['lon'])*o['kx']-x0)/step,(-(b-o['lat'])*o['ky']-z0)/step) for a,b,*_ in p]
        if len(q)>2: dr.polygon(q,fill=v)
    return np.array(im)>0
W=[]
for f in json.load(open(f'{geo}/water.geojson'))['features']:
    if f['properties'].get('subtype') not in('ocean','sea','bay','harbor','water'): continue
    if f['properties'].get('class') in('swimming_pool','fountain','pond','basin','reservoir'): continue
    g=f['geometry']; P=[g['coordinates']] if g['type']=='Polygon' else g['coordinates'] if g['type']=='MultiPolygon' else []
    for p in P: W.append(p[0])
sea=ras(W); print('sea share',sea.mean())
known=np.full(base.shape,np.nan);known[sea]=-6
edge=binary_dilation(sea,iterations=2)&~sea; known[edge]=np.minimum(np.maximum(base[edge],2.0),2.2)
P=np.array(r['points'],float)
for i in range(len(P)):
    a,b=P[i],P[(i+1)%len(P)]
    for t in np.linspace(0,1,5):
        q=a+(b-a)*t; dx,dz=b[0]-a[0],b[1]-a[1]; l=np.hypot(dx,dz)
        for w in np.linspace(-q[4]/2-2,q[4]/2+2,7):
            ix=int(round((q[0]-dz/l*w-x0)/step));iz=int(round((q[1]+dx/l*w-z0)/step)); known[iz,ix]=q[2]-.25
K=~np.isnan(known); far=distance_transform_edt(~K)*step>450; corr=np.where(K,known-base,0.); fix=K|far
idx=-np.ones(base.shape,int);U=~fix;idx[U]=np.arange(U.sum());I=[];J=[];V=[];B=np.zeros(U.sum())
iz,ix=np.where(U);me=idx[iz,ix];cnt=np.zeros(len(me))
for a,b in((1,0),(-1,0),(0,1),(0,-1)):
    jz,jx=iz+a,ix+b;ok=(jz>=0)&(jz<nz)&(jx>=0)&(jx<nx);cnt+=ok
    u=ok.copy();u[ok]=U[jz[ok],jx[ok]];I.append(me[u]);J.append(idx[jz[u],jx[u]]);V.append(-np.ones(u.sum()))
    k=ok&~u;np.add.at(B,me[k],corr[jz[k],jx[k]])
I.append(me);J.append(me);V.append(cnt)
c=corr.copy();c[U]=spsolve(coo_matrix((np.concatenate(V),(np.concatenate(I),np.concatenate(J)))).tocsc(),B)
h=(base+c);h[~sea]=np.maximum(h[~sea],1.6)
h.astype('<f4').tofile(f'{out}/ground.bin');json.dump({'x0':x0,'z0':z0,'step':step,'nx':nx,'nz':nz},open(f'{out}/ground.json','w'));print(h.min(),h.max())
