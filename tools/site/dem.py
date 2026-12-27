import sys,math,io,urllib.request,numpy as np
from PIL import Image
name,x0,y0,x1,y1,z=sys.argv[1],*map(float,sys.argv[2:6]),int(sys.argv[6])
def t(lon,lat):
    n=2**z; return (lon+180)/360*n,(1-math.asinh(math.tan(math.radians(lat)))/math.pi)/2*n
ax,ay=t(x0,y1); bx,by=t(x1,y0)
X0,Y0,X1,Y1=int(ax),int(ay),int(bx),int(by)
A=np.zeros(((Y1-Y0+1)*256,(X1-X0+1)*256),np.float32)
for X in range(X0,X1+1):
  for Y in range(Y0,Y1+1):
    u=f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{X}/{Y}.png'
    r=urllib.request.urlopen(u); src=r.headers.get('x-amz-meta-x-imagico-sources') or dict(r.headers).get('x-amz-meta-sources')
    a=np.asarray(Image.open(io.BytesIO(r.read())).convert('RGB')).astype(np.float32)
    A[(Y-Y0)*256:(Y-Y0+1)*256,(X-X0)*256:(X-X0+1)*256]=a[...,0]*256+a[...,1]+a[...,2]/256-32768
    last=dict(r.headers)
np.savez(f'{name}/dem.npz',h=A,z=z,X0=X0,Y0=Y0)
print(A.shape,A.min(),A.max(),{k:v for k,v in last.items() if 'amz' in k.lower()})
