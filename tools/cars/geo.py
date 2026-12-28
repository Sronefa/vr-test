import json,struct,io,numpy as np,numba as nb
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
def load(path):
    b=open(path,'rb').read();n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);d=b[28+n:]
    def read(i):
        a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];c={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
        t=np.dtype({5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']]);o=v.get('byteOffset',0)+a.get('byteOffset',0);s=v.get('byteStride',0) or c*t.itemsize
        raw=np.frombuffer(d,np.uint8,s*a['count']-(s-c*t.itemsize),o);raw=np.concatenate([raw,np.zeros(s-c*t.itemsize,np.uint8)]).reshape(a['count'],s)[:,:c*t.itemsize]
        return np.frombuffer(raw.tobytes(),t).reshape(-1,c)
    p=j['meshes'][0]['primitives'][0];A=p['attributes'];v=j['bufferViews'][j['images'][0]['bufferView']]
    o=v.get('byteOffset',0);im=np.asarray(Image.open(io.BytesIO(d[o:o+v['byteLength']])).convert('RGB'))
    return read(A['POSITION']).astype(np.float64),read(A['NORMAL']).astype(np.float64),read(A['TEXCOORD_0']).astype(np.float64),read(p['indices']).reshape(-1,3).astype(np.int64),im
@nb.njit(cache=True)
def raster(S,Z,I,w,h):
    # S screen xy, Z depth (positive), perspective-correct barycentrics; returns tri id, bary, depth
    zb=np.full((h,w),1e18);tid=np.full((h,w),-1,np.int64);ba=np.zeros((h,w,3))
    for t in range(len(I)):
        a,b,c=I[t]
        if Z[a]<=0 or Z[b]<=0 or Z[c]<=0: continue
        x0,y0=S[a];x1,y1=S[b];x2,y2=S[c];D=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(D)<1e-12: continue
        for y in range(max(0,int(np.floor(min(y0,y1,y2)))),min(h-1,int(np.ceil(max(y0,y1,y2))))+1):
            for x in range(max(0,int(np.floor(min(x0,x1,x2)))),min(w-1,int(np.ceil(max(x0,x1,x2))))+1):
                px=x+.5;py=y+.5
                u=((x1-px)*(y2-py)-(x2-px)*(y1-py))/D;v=((x2-px)*(y0-py)-(x0-px)*(y2-py))/D;q=1-u-v
                if u<-1e-9 or v<-1e-9 or q<-1e-9: continue
                k=u/Z[a]+v/Z[b]+q/Z[c];z=1/k
                if z<zb[y,x]: zb[y,x]=z;tid[y,x]=t;ba[y,x,0]=u/Z[a]*z;ba[y,x,1]=v/Z[b]*z;ba[y,x,2]=q/Z[c]*z
    return tid,ba,zb
def cam(p):
    # az, el, roll, log dist, tx, ty (image shift), f  ; y up, model centre c in p[7:]
    az,el,ro,ld,tx,ty,f=p[:7];f_=np.array([np.cos(el)*np.cos(az),np.sin(el),np.cos(el)*np.sin(az)])
    r=np.cross([0,1,0],f_);r/=np.linalg.norm(r);u=np.cross(f_,r)
    r2=r*np.cos(ro)+u*np.sin(ro);u2=-r*np.sin(ro)+u*np.cos(ro)
    return np.stack([r2,u2,f_]),np.exp(ld)
def project(P,p,w,c):
    R,d=cam(p);q=(P-c)@R.T;z=d-q[:,2];f=np.exp(p[6])
    return np.stack([w/2+w*(f*q[:,0]/z+p[4]),w/2-w*(f*q[:,1]/z+p[5])],1),z   # square units of width w; caller crops height
def sample(im,xy):
    h,w=im.shape[:2];x=np.clip(xy[...,0]-.5,0,w-1.001);y=np.clip(xy[...,1]-.5,0,h-1.001);i=x.astype(int);j=y.astype(int);a=(x-i)[...,None];b=(y-j)[...,None];m=im.astype(np.float32)
    return (m[j,i]*(1-a)+m[j,i+1]*a)*(1-b)+(m[j+1,i]*(1-a)+m[j+1,i+1]*a)*b
