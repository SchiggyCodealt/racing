"""Radiance .hdr files as numpy arrays (h, w, 3), linear: read_hdr(path), write_hdr(path, a)."""
import numpy as np
def read_hdr(p):
    b=open(p,'rb').read()
    i=b.index(b'\n\n')+2; j=b.index(b'\n',i); _,h,_,w=b[i:j].split(); h=int(h);w=int(w)
    d=np.frombuffer(b,np.uint8,offset=j+1); out=np.empty((h,w,4),np.uint8); k=0
    d=d.tobytes()
    for y in range(h):
        if d[k]==2 and d[k+1]==2 and (d[k+2]<<8|d[k+3])==w:
            k+=4
            for c in range(4):
                x=0; row=bytearray()
                while x<w:
                    n=d[k]; k+=1
                    if n>128: n-=128; row+=bytes([d[k]])*n; k+=1
                    else: row+=d[k:k+n]; k+=n
                    x+=n
                out[y,:,c]=np.frombuffer(bytes(row),np.uint8)
        else:
            out[y]=np.frombuffer(d[k:k+4*w],np.uint8).reshape(w,4); k+=4*w
    e=out[...,3].astype(np.int32)
    s=np.where(e>0,np.ldexp(1.0,e-136),0.0)
    return (out[...,:3]*s[...,None]).astype(np.float32)
def write_hdr(p,a):
    a=np.maximum(a,0).astype(np.float64); m=a.max(2); e=np.where(m>1e-32,np.ceil(np.log2(np.maximum(m,1e-32))+1e-9),0).astype(int)
    s=np.where(m>1e-32,np.ldexp(1.0,8-e),0.0); o=np.empty(a.shape[:2]+(4,),np.uint8)
    o[...,:3]=np.clip(a*s[...,None],0,255).astype(np.uint8); o[...,3]=np.where(m>1e-32,e+128,0)
    h,w=m.shape; f=open(p,'wb'); f.write(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n'%(h,w))
    for y in range(h):
        f.write(bytes([2,2,w>>8,w&255]))
        for c in range(4):
            r=o[y,:,c]
            for x in range(0,w,128): q=r[x:x+128].tobytes(); f.write(bytes([len(q)])+q)
