# show.py car out [explode] : the cut car from eight sides
import sys,numpy as np;from PIL import Image;from geo import *
def scene(car,ex=0,glass=True):
    d=np.load(f'parts/{car}.npz');V,F,lab,names,cn,uv=d['V'],d['F'],d['lab'],list(d['names']),d['cn'],d['uv'];T=np.asarray(Image.open(f'parts/{car}.png'));Q=V[F].copy()
    for i,n in enumerate(names):
        s=lab==i;
        if ex and n!='body' and s.any():
            c=Q[s].mean((0,1));o=c-np.array([0,.8,0]);o/=np.linalg.norm(o);Q[s]+=o*ex*(1.3 if n[:2]=='g_' else 1)
    return Q.reshape(-1,3),np.arange(len(F)*3).reshape(-1,3),cn.reshape(-1,3),uv.reshape(-1,2),T,np.array([n[:2]=='g_' for n in names])[lab]
def shot(sc,az,el,w=900,h=600,dist=2.3,at=(0,.75,0),f=2.0):
    P,I,N,U,T,g=sc;p=np.array([np.radians(az),np.radians(el),0,np.log(dist*5),0,0,np.log(f)]);S,Z=project(P,p,w,np.array(at,float));S[:,1]-=(w-h)/2
    t,b,z=raster(S,Z,I,w,h);m=t>=0;t0=np.maximum(t,0);n=(N[I[t0]]*b[...,None]).sum(2);n/=np.linalg.norm(n,axis=2)[...,None]+1e-9;l=.72+.28*np.clip(n@np.array([.35,.85,-.4]),0,1)+.06*n[...,1]
    c=sample(T,(U[I[t0]]*b[...,None]).sum(2)*T.shape[0])*l[...,None];c[g[t0]]=c[g[t0]]*0+np.array([70,95,115])*l[g[t0]][:,None]*1.1;c[~m]=226;return np.clip(c,0,255).astype(np.uint8)
if __name__=='__main__':
    sc=scene(sys.argv[1],float(sys.argv[3]) if len(sys.argv)>3 else 0);A=[(-50,14),(-90,4),(-145,10),(0,6),(180,6),(145,10),(40,14),(-120,45),(0.1,88)]
    ims=[shot(sc,a,e) for a,e in A];Image.fromarray(np.concatenate([np.concatenate(ims[i:i+3],1) for i in (0,3,6)])).resize((1800,1200),1).save(sys.argv[2],quality=90)
