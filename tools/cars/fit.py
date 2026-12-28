# fit.py car ref az_deg el_deg : solves the camera of a reference picture
import sys,numpy as np,cv2;from scipy.optimize import minimize;from PIL import Image;from geo import *
car,ref,az,el=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4])
P,N,U,I,T=load(f'/tmp/dl/{car}/{car}_plain.glb');c=(P.max(0)+P.min(0))/2
r=Image.open(f'/tmp/cut/{ref}.png');W=max(r.size)+40;sq=Image.new('RGBA',(W,W),(255,255,255,0));sq.paste(r,((W-r.width)//2,(W-r.height)//2));R=np.asarray(sq).astype(np.float32)
A=R[...,3]>128
small=T[::4,::4]
def ren(p,w):
    S,Z=project(P,p,w,c);t,b,z=raster(S,Z,I,w,w);m=t>=0;uv=(U[I[t]]*b[...,None]).sum(2);col=np.where(m[...,None],sample(small if w<700 else T,uv*(small if w<700 else T).shape[0]),255);return col,m,t,b,z
def blur(m,s): return cv2.GaussianBlur(m.astype(np.float32),(0,0),s)
def edges(g,s): g=cv2.GaussianBlur(g,(0,0),s);x=cv2.Sobel(g,cv2.CV_32F,1,0);y=cv2.Sobel(g,cv2.CV_32F,0,1);return np.stack([x,y],-1)
best=None
def run(p0,w,s,scale,wt,it):
    f=W/w;rs=cv2.resize(R[...,:3]*(A[...,None])+255*(1-A[...,None]).astype(np.float32),(w,w),interpolation=cv2.INTER_AREA);ma=blur(cv2.resize(A.astype(np.float32),(w,w),interpolation=cv2.INTER_AREA),s)
    er=edges(cv2.cvtColor(rs.astype(np.float32),cv2.COLOR_RGB2GRAY),s);nr=np.sqrt((er**2).sum())
    def cost(q):
        p=p0+q*scale
        col,m,_,_,_=ren(p,w);e=edges(cv2.cvtColor(col.astype(np.float32),cv2.COLOR_RGB2GRAY),s);ncc=(e*er).sum()/(nr*np.sqrt((e**2).sum())+1e-6)
        return ((blur(m,s)-ma)**2).mean()*4*wt+(1-ncc)+.002*((p[6]-np.log(2.0))**2)
    o=minimize(cost,np.zeros(7),method='Powell',options=dict(maxiter=it,xtol=.02,ftol=1e-4));return p0+o.x*scale,o.fun
w0=np.log(2.0);S0=np.array([.15,.08,.03,.15,.05,.05,.2])
p=np.array([np.radians(az),np.radians(el),0,np.log(2.3),0,0,w0]);
bb=np.argwhere(A);col,m,*_=ren(p,160);k=(np.argwhere(m).max(0)-np.argwhere(m).min(0))[1]/160;p[3]+=np.log(k/((bb.max(0)-bb.min(0))[1]/W))
p,f=run(p,130,2.0,S0,20,3);print(np.round(p,3),f)
p,f=run(p,200,1.5,S0*.3,10,3);print(np.round(p,3),f)
p,f=run(p,360,1.5,S0*.08,5,2);print(np.round(p,4),f)
np.save(f'/tmp/w/cam_{ref}.npy',p)
col,m,*_=ren(p,900);rr=cv2.resize(np.where(A[...,None],R[...,:3],255).astype(np.float32),(900,900),interpolation=cv2.INTER_AREA)
o=np.concatenate([rr,col,(rr+col)/2],1);ys=np.where((o<250).any((1,2)))[0];Image.fromarray(o[ys[0]:ys[-1]].astype(np.uint8)).save(f'/tmp/w/out/fit_{ref}.jpg')
