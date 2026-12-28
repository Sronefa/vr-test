# flow.py car ref sigma : small leftover differences between the render and the picture
import sys,numpy as np,cv2;from PIL import Image;from geo import *
def ref_square(ref):
    r=Image.open(f'/tmp/cut/{ref}.png');W=max(r.size)+40;sq=Image.new('RGBA',(W,W),(255,255,255,0));sq.paste(r,((W-r.width)//2,(W-r.height)//2));return np.asarray(sq).astype(np.float32)
if __name__=='__main__':
    car,ref,sg=sys.argv[1],sys.argv[2],float(sys.argv[3])
    P,N,U,I,T=load(f'/tmp/dl/{car}/{car}_plain.glb');c=(P.max(0)+P.min(0))/2;p=np.load(f'cam_{ref}.npy');w=1000
    R=ref_square(ref);W=R.shape[0];R=cv2.resize(R,(w,w),interpolation=cv2.INTER_AREA);A=R[...,3]>128;rr=np.where(A[...,None],R[...,:3],255).astype(np.uint8)
    S,Z=project(P,p,w,c);t,b,z=raster(S,Z,I,w,w);m=t>=0;col=np.where(m[...,None],sample(T,(U[I[t]]*b[...,None]).sum(2)*2048),255).astype(np.uint8)
    d=cv2.DISOpticalFlow_create(2);d.setVariationalRefinementAlpha(60)
    g=lambda x:cv2.createCLAHE(3,(8,8)).apply(cv2.cvtColor(x,cv2.COLOR_RGB2GRAY))
    f=d.calc(g(col),g(rr),None);wt=(m&A).astype(np.float32);k=lambda x:cv2.GaussianBlur(x,(0,0),sg)
    f=np.stack([k(f[...,i]*wt)/(k(wt)+1e-4) for i in (0,1)],-1);print(ref,np.abs(f[m]).mean(),np.percentile(np.abs(f[m]),99))
    np.savez_compressed(f'flow_{ref}.npz',f=f.astype(np.float32),z=z.astype(np.float32),w=w)
    y,x=np.mgrid[0:w,0:w].astype(np.float32);wr=cv2.remap(rr,x+f[...,0],y+f[...,1],cv2.INTER_LINEAR);wr[~m]=255
    o=np.concatenate([col,wr,(col//2+wr//2)],1);ys=np.where((o<250).any((1,2)))[0];Image.fromarray(o[ys[0]:ys[-1]]).save(f'out/flow_{ref}.jpg')
