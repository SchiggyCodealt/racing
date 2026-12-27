import json,numpy as np
from scipy.optimize import minimize
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree
c=np.array(json.load(open('monaco/line.geojson'))['features'][0]['geometry']['coordinates'])
lon0,lat0=7.4240,43.7370
kx=111320*np.cos(np.radians(lat0));ky=111132.
p=np.c_[(c[:,0]-lon0)*kx,(c[:,1]-lat0)*ky]
if np.hypot(*(p[0]-p[-1]))<.5: p=p[:-1]
q=np.r_[p,p[:1]]; s=np.r_[0,np.cumsum(np.hypot(*np.diff(q,axis=0).T))]; L=s[-1]
S0=2440.                       # start line, 200 m before Sainte Devote
n=int(round(L/4)); u=(S0+np.arange(n)*L/n)%L
ref=np.c_[np.interp(u,s,q[:,0]),np.interp(u,s,q[:,1])]
at=lambda v,xs:PchipInterpolator(*map(np.asarray,zip(*xs)))(v)
# width by the traced line's own distance (m along the source line)
W=[(0,12),(150,11.5),(230,10.5),(290,9.4),(340,10),(364,11.5),(385,11),(430,9.4),(470,9.8),(520,11),(560,12),(1150,12),(1190,11),(1230,11),(1270,12),(1640,11.5),(1700,11),(1800,10.5),(1840,10.5),(1900,11.5),(1990,11),(2030,10.5),(2075,11),(2130,11.5),(2200,12.5),(2300,13),(2600,13),(2645,12.5),(2700,12),(2900,11.5),(3325.05,12)]
Hh=[(0,43.6),(80,42.2),(150,40.2),(216,37.8),(260,35.2),(310,30.6),(345,27.4),(364,26.1),(385,24.9),(430,21.0),(470,17.4),(520,12.6),(556,10.2),(610,8.9),(800,8.2),(900,7.7),(985,6.9),(1080,4.8),(1160,3.0),(1210,2.4),(1300,2.1),(1500,2.0),(1700,1.9),(1900,1.9),(2030,2.2),(2090,2.9),(2140,3.6),(2250,4.0),(2440,4.4),(2580,5.6),(2643,7.4),(2690,10.0),(2760,16.0),(2850,24.6),(2950,33.2),(3040,38.6),(3130,41.4),(3200,43.0),(3260,44.0),(3325.05,43.6)]
wd=at(u,W); hw=wd/2
Rmin=hw+4.3
def kap(P):
    a=np.roll(P,1,0);b=np.roll(P,-1,0); d1=P-a;d2=b-P
    l1=np.hypot(*d1.T);l2=np.hypot(*d2.T); cr=d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0]
    return np.arctan2(cr,(d1*d2).sum(1))/((l1+l2)/2)
# far pairs for the clearance
far=[]
idx=np.arange(n); D=np.hypot(*(ref[:,None]-ref[None]).transpose(2,0,1)); sep=np.minimum(abs(idx[:,None]-idx),n-abs(idx[:,None]-idx))*L/n
I,J=np.where((D<30)&(sep>45)&(idx[:,None]<idx))
need=hw[I]+hw[J]+3.2
import torch
R=torch.tensor(ref);HW=torch.tensor(hw);RM=torch.tensor(Rmin);NE=torch.tensor(need);I_=torch.tensor(I);J_=torch.tensor(J)
P=R.clone().requires_grad_(True)
opt=torch.optim.Adam([P],lr=.03)
def K(P):
    a=P.roll(1,0);b=P.roll(-1,0);d1=P-a;d2=b-P;l1=d1.norm(dim=1);l2=d2.norm(dim=1)
    return torch.atan2(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0],(d1*d2).sum(1))/((l1+l2)/2),l1
for it in range(6000):
    opt.zero_grad(); k,l=K(P); dk=k.roll(-1)-k; ddk=dk.roll(-1)-dk
    e=(P-R).norm(dim=1)
    loss=400*(dk**2).sum()+2500*(ddk**2).sum()+.004*(torch.relu(e-.6)**2).sum()*5+.002*(e**2).sum()+3000*(torch.relu(k.abs()-1/RM)**2).sum()+.02*((l-l.mean())**2).sum()+.3*(torch.relu(NE-(P[I_]-P[J_]).norm(dim=1))**2).sum()
    loss.backward(); opt.step()
    if it==4000:
        for g in opt.param_groups: g['lr']=.008
X=P.detach().numpy(); k=kap(X); e=np.hypot(*(X-ref).T)
print('n',n,'len',np.hypot(*(X-np.roll(X,1,0)).T).sum(),'dev mean/max',e.mean(),e.max(),'minR',1/abs(k).max(),'margin',(1/np.maximum(abs(k),1e-6)-hw).min(),'gap',(np.hypot(*(X[I]-X[J]).T)-hw[I]-hw[J]).min())
hh=at(u,Hh); g=(np.roll(hh,-1)-hh)/(L/n); print('h',hh.min(),hh.max(),'grade',abs(g).max())
m=2                            # every 8 m a control point, 4 m where it bends
keep=[i for i in range(n) if i%2==0 or abs(k[i])>1/60]
pts=[[round(float(X[i,0]),2),round(float(-X[i,1]),2),round(float(hh[i]),2),0,round(float(wd[i]),2)] for i in keep]
json.dump({'site':'monaco','origin':{'lon':lon0,'lat':lat0,'kx':kx,'ky':ky},'note':'x = east, z = south, y = up (m above the sea); from bacinger/f1-circuits mc-1929 (MIT), smoothed','src_s':[round(float(u[i]),1) for i in keep],'points':pts},open('monaco/road.json','w'))
print(len(pts),pts[:2]); np.save('monaco/X.npy',X)
