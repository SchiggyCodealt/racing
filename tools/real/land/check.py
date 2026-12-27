"""Does the land keep off the lap? python3 tools/real/land/check.py (after mesh.py and tunnel.py)
Looks at the baked ground and walls over the road, and at ground.bin on and beside it."""
from common import *
import shapely
from scipy.ndimage import map_coordinates
tr=Track();g=np.load(f'{TMP}/ground_tris.npz');h=np.fromfile(f'{OUT}/ground.bin','<f4').reshape(NZ,NX)
V=g['pos'][g['tri']];P=[];Y=[];S=[]
for k in range(tr.n):
    for f in(-1,-.6,0,.6,1): P.append(tr.pt(k,f*(tr.hw[k]+.05)));Y.append(tr.y[k]);S.append(tr.s[k])
P=np.array(P);Y=np.array(Y);S=np.array(S)
T_=shapely.STRtree(shapely.polygons(V[:,:,[0,2]]));i,t=T_.query(shapely.points(P),predicate='intersects');lo=V[t][:,:,1].min(1);open_=(S<TUNNEL[0]-.5)|(S>TUNNEL[1]+.5)
bad=open_[i];print('ground triangles over the open road:',bad.sum(),'lap m',sorted(set(S[i][bad].round()))[:12]);d=lo[~bad]-Y[i][~bad];print('over the tunnel road: lowest',d.min().round(2) if len(d) else None)
a=map_coordinates(h,[(P[:,1]-Z0)/STEP,(P[:,0]-X0)/STEP],order=1)-Y;o=a[open_];print('ground.bin on the open road: min %.2f max %.2f, above it at %d of %d'%(o.min(),o.max(),(o>.05).sum(),len(o)),'lap m',sorted(set(S[open_][o>.05].round()))[:15])
# walls and everything else, by triangle corners and middles over the road
J=json.load(open(f'{TMP}/land_meshes.json'));B=open(f'{TMP}/land_meshes.bin','rb').read();n=0;w=[]
R=shapely.STRtree([Polygon([tr.pt(k,tr.hw[k]),tr.pt(k+1,tr.hw[(k+1)%tr.n]),tr.pt(k+1,-tr.hw[(k+1)%tr.n]),tr.pt(k,-tr.hw[k])]) for k in range(tr.n)])
for r in J:
    if r['mat']!='walls': continue
    q=r['at'];p=np.frombuffer(B,'<f4',r['verts']*3,q).reshape(-1,3);t=np.frombuffer(B,'<i4',r['tris']*3,q+r['verts']*36).reshape(-1,3);c=np.concatenate([p[t].mean(1),p[t][:,0]*.98+p[t].mean(1)*.02]);a,k=R.query(shapely.points(c[:,[0,2]]),predicate='within')
    dy=c[a][:,1]-tr.y[k]
    for z,kk,yy in zip(a,k,dy):
        if yy>.02 and (TUNNEL[0]>tr.s[kk] or tr.s[kk]>TUNNEL[1] or yy<6) and yy<6: w.append((round(tr.s[kk]),round(float(yy),1)))
print('wall corners over the road:',len(w),sorted(set(w))[:12])
