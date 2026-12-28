# paint.py car [size] : paints the parts, from the user's pictures where they show it
import sys,time,numpy as np,numba as nb,cv2
from PIL import Image
from scipy.spatial import cKDTree
from scipy.interpolate import RBFInterpolator
from geo import *
from flow import ref_square
from spec import SPEC
car=sys.argv[1];SZ=int(sys.argv[2]) if len(sys.argv)>2 else 2048;sp=SPEC[car];L=sp['long'];t0=time.time()
say=lambda *a:print(f'{time.time()-t0:5.1f}',*a,flush=True)
d=np.load(f'parts/{car}.npz');V,F,lab,names,cn,uv=d['V'],d['F'],d['lab'],list(d['names']),d['cn'],d['uv'];gl=np.array([n[:2]=='g_' for n in names])[lab]
Pr,Nr,Ur,Ir,T=load(f'/tmp/dl/{car}/{car}_plain.glb')
fi=np.where(~gl)[0];S=(uv[fi]*SZ).reshape(-1,2);t,b,_=raster(S,np.ones(len(S)),np.arange(len(S)).reshape(-1,3),SZ,SZ);m=t>=0
f=fi[t[m]];ba=b[m];X=(V[F[f]]*ba[...,None]).sum(1);N=(cn[f]*ba[...,None]).sum(1);N/=np.linalg.norm(N,axis=1)[:,None];lb=lab[f];say('texels',len(X))
kd=cKDTree(Pr[Ir].mean(1))
@nb.njit(cache=True,parallel=True)
def near(X,N,cand,P,I,U,fn):
    out=np.zeros((len(X),2))
    for k in nb.prange(len(X)):
        best=1e9
        for t in cand[k]:
            a=P[I[t,0]];e=P[I[t,1]]-a;g=P[I[t,2]]-a;q=X[k]-a
            d00=(e*e).sum();d01=(e*g).sum();d11=(g*g).sum();d20=(q*e).sum();d21=(q*g).sum();D=d00*d11-d01*d01
            if D<=1e-18: continue
            v=(d11*d20-d01*d21)/D;w=(d00*d21-d01*d20)/D;v=min(max(v,0),1);w=min(max(w,0),1-v)
            r=q-e*v-g*w;c=(r*r).sum()+(2e-4 if (fn[t]*N[k]).sum()<.2 else 0)
            if c<best: best=c;out[k]=U[I[t,0]]*(1-v-w)+U[I[t,1]]*v+U[I[t,2]]*w
    return out
fn=np.cross(Pr[Ir[:,1]]-Pr[Ir[:,0]],Pr[Ir[:,2]]-Pr[Ir[:,0]]);fn/=np.linalg.norm(fn,axis=1)[:,None]+1e-12
raw=lambda X,N:sample(T,near(X/L,N,kd.query(X/L,k=10,workers=4)[1],Pr,Ir,Ur,fn)*2048)
C=raw(X,N);say('raw')
def straight(w=1600,h=1100,s=700):
    """The raw car straight from the front, as a picture of (z, y)."""
    Q=Pr*L;S=np.stack([w/2-Q[:,2]*s,h-20-Q[:,1]*s],1);t,b,_=raster(S,50-Q[:,0],Ir,w,h);m=t>=0
    return np.where(m[...,None],sample(T,(Ur[Ir[np.maximum(t,0)]]*b[...,None]).sum(2)*2048),0).astype(np.float32),lambda X:np.stack([w/2-X[:,2]*s,h-20-X[:,1]*s],1)
if car=='city':
    im,at=straight();w=np.maximum(np.clip((N[:,0]-.25)/.2,0,1),(np.abs(X[:,1]-.67)<.1)*1.)*(X[:,0]>1.85)*np.clip((.66-np.abs(X[:,2]))/.06,0,1);C=C*(1-w[:,None])+sample(im,at(X))*w[:,None]
cc=(Pr.max(0)+Pr.min(0))/2
def view(ref,X,N,power=6):
    """Colour and trust of each point in one of the user's pictures."""
    p=np.load(f'cam_{ref}.npy');z=np.load(f'flow_{ref}.npz');fl,zb,w=z['f'],z['z'],int(z['w']);R=ref_square(ref);W=R.shape[0]
    q,Z=project(X/L,p,w,cc);o=sample(np.concatenate([fl],-1),q);iz=lambda q:zb[np.clip(q[:,1].astype(int),0,w-1),np.clip(q[:,0].astype(int),0,w-1)]
    see=np.abs(iz(q)-Z)<.006
    for dx,dy in((2,0),(-2,0),(0,2),(0,-2)): see&=(np.abs(iz(q+[dx,dy])-Z)<.03)
    q=(q+o)*W/w;s=sample(R,q);al=cv2.erode(R[...,3],np.ones((5,5)));a=sample(al[...,None],q)[:,0]/255
    Rm,dd=cam(p);eye=cc+Rm[2]*dd;v=eye-X/L;v/=np.linalg.norm(v,axis=1)[:,None];c=np.clip((v*N).sum(1),0,1);return s[:,:3],np.where(see&(a>.98),c**power*smooth(.12,.3,c),0)
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def lum(c): return c@np.array([.3,.59,.11])
def mix(a,b,w): return a*(1-w[:,None])+b*w[:,None]
def flat_map(pairs,sm=0):
    """From places on the back of the car (z, y) to a picture."""
    a=np.array(pairs,float);return RBFInterpolator(a[:,2:],a[:,:2],kernel='thin_plate_spline',smoothing=sm)
if car=='van':
    pr=[(228,211,.80,1.45),(126,208,0,1.45),(18,204,-.80,1.45),(228,233,.80,1.33),(124,229,0,1.33),(15,224,-.80,1.33),(228,289,.80,.96),(14,274,-.80,.96),(264,288,.97,.96),(262,190,.93,1.50),(4,272,-.97,.96),(11,187,-.93,1.50),
        (222,365,.78,.60),(13,347,-.78,.60),(120,362,0,.60),(143,92,0,2.0),(256,92,.76,2.0),(36,95,-.76,2.0),(250,404,.93,.32),(17,381,-.93,.32),(130,397,0,.32),(145,76,0,2.08),(40,85,-.70,2.07),(250,80,.70,2.07),(256,310,.97,.8),(5,290,-.97,.8)]
    fm=flat_map(pr,.5);R=np.asarray(Image.open('/tmp/cut/van_back.png')).astype(np.float32)
    w=smooth(.35,.6,-N[:,0])*(X[:,0]<-2.1)*(X[:,1]<2.12)*(lb!=names.index('rack'));k=w>0
    gy,gz=np.meshgrid(np.linspace(.2,2.2,301),np.linspace(-1.05,1.05,301),indexing='ij');G=fm(np.stack([gz.ravel(),gy.ravel()],1)).reshape(301,301,2)
    q=sample(G,np.stack([(X[k,2]+1.05)/2.1*300+.5,(X[k,1]-.2)/2.0*300+.5],1));s=sample(R,q);
    c=s[:,:3];c=c+(c-lum(c)[:,None])*.05;sh=smooth(.6,1.3,X[k,1]);c*=(1.22-.10*sh)[:,None]   # its back lies in shade
    C[k]=mix(C[k],c,w[k])
    # the roof and what the sky did to it
    rack=lb==names.index('rack');top=smooth(.35,.7,N[:,1])*smooth(1.93,2.0,X[:,1])*~rack;cream=np.array([240,233,212.]);l=lum(C);line=np.clip(l/200,.25,1)
    C=mix(C,cream*np.clip(.93+.07*N[:,1],0,1)[:,None]*np.where(l<95,line,1)[:,None],top)
    z=smooth(1.30,1.36,X[:,1])*~rack*smooth(150,175,lum(C));C=mix(C,cream*(lum(C)/232)[:,None],z*.85)
    # cases and board as in the pictures
    r=rack&(X[:,2]<0)&(X[:,1]>2.27)&(np.abs(X[:,0]+.85)<.75)&(lum(C)>70);C[r&(X[:,0]<-.86)]*=np.array([.86,.66,.46]);C[r&(X[:,0]>=-.86)]*=np.array([.62,.66,.70])
    r=rack&(X[:,2]>-.05)&(X[:,1]>2.27)&(lum(C)>140);C[r]*=np.array([.98,.86,.66])
if car=='city':
    lo,mi,hi=np.array([15,18,50.]),np.array([44,64,136.]),np.array([140,200,246.])
    def navy(c):
        l=(lum(c)/255)[:,None];return np.where(l<.38,lo+(mi-lo)*(l/.38),mi+(hi-mi)*((l-.38)/.62))
    sat=C.max(1)-C.min(1);warm=smooth(-12,25,C[:,0]-C[:,2]*.62)*smooth(14,34,sat);light=(C[:,0]>120)&(C[:,1]<90)
    body=np.maximum(smooth(16,40,sat),smooth(.95,1.2,X[:,1]))
    C=mix(C,navy(C)*.96,body*.93)
    left=np.where(N[:,2]*0+X[:,2]>0,-1.,1.);Xm=X*np.stack([np.ones(len(X)),np.ones(len(X)),left],1);Nm=N*np.stack([np.ones(len(X)),np.ones(len(X)),left],1)
    tot=np.zeros(len(X));acc=np.zeros_like(C)
    for ref,g in (('city_left',1.),('city_front',1.),('city_back',.9)):
        c,w=view(ref,Xm,Nm,8);w=w*g
        if ref!='city_back': w*=1-smooth(1.75,1.95,-X[:,0])
        c2,w2=view(ref,X,N,8);pick=(np.abs(X[:,2])<.12)&(w2>0);c=np.where(pick[:,None],c2,c);w=np.where(pick,w2*g,w)
        w=w**1.5*(1-smooth(.62,.52,np.abs(X[:,2]))*smooth(1.0,1.15,X[:,0])*(X[:,1]>.35));tot+=w;acc+=c*w[:,None]
    ok=tot>1e-7;c=acc/np.maximum(tot,1e-9)[:,None]
    pinkroof=smooth(.55,.85,N[:,1])*smooth(.6,.8,X[:,1]);c=mix(c,navy(c),pinkroof*.55);C=mix(C,c,smooth(2e-5,6e-4,tot))
    warm=smooth(-40,0,C[:,0]-C[:,2])*smooth(52,80,C[:,1])*smooth(-1.15,-1.3,X[:,0]) if False else smooth(-45,-5,C[:,0]-C[:,2])*smooth(48,75,C[:,1])*(X[:,0]<1.72)*(X[:,1]>.35);C=mix(C,navy(C*.8),warm)
    pr=[(362,131,-.90,.93),(425,166,-.72,.825),(580,138,-.28,.895),(695,121,0,.965),(695,138,0,.895),(670,145,-.075,.865),(695,170,0,.77),(495,103,-.52,.985),(695,92,0,1.01),(695,182,0,.72),(535,183,-.45,.72),(695,240,0,.53),(560,240,-.40,.53),(695,268,0,.485),(515,275,-.48,.485),(445,345,-.70,.33),(695,350,0,.18),(600,358,-.25,.18),(530,362,-.45,.18),(400,360,-.88,.20),(420,180,-.86,.71),(440,243,-.77,.55),(397,320,-.92,.36),(385,265,-.95,.5),(640,121,-.15,.965)]
    fm=flat_map(pr,.5);R=np.asarray(Image.open('/tmp/cut/city_back.png')).astype(np.float32);za=-np.abs(X[:,2])
    w=smooth(.30,.55,-N[:,0])*smooth(1.80,1.9,-X[:,0])*(X[:,1]>.1);k=w>0
    q=fm(np.stack([za[k],X[k,1]],1));s=sample(R,q);C[k]=mix(C[k],s[:,:3]*1.06,w[k]*(s[:,3]>250))
    a=smooth(.45,.8,-N[:,1]);C=mix(C,np.full_like(C,34)+[0,1,5],a)
if car=='race':
    flip=np.array([1,1,-1.])
    BOX=[(.73,.32,.30,.68),(.31,-.33,.41,.71),(-.67,-1.14,.70,.84),(-1.18,-1.68,.75,.90),(-.48,-1.02,.18,.585),(1.90,1.60,.44,.58),(.52,-.22,.10,.225),(.90,.56,.17,.36),(-1.92,-2.32,.93,1.2),(-.0,-.2,1.075,1.12)]
    def calm(c,X,N):
        """The evening sun was painted onto the roof and the bonnet. This takes it off."""
        sat=c.max(1)-c.min(1);brown=smooth(2,16,c[:,0]-c[:,2])*(1-smooth(95,135,sat))*(1-smooth(30,55,c[:,0]-c[:,1]))*smooth(.25,.5,N[:,1])*(X[:,1]>.55)
        g=lum(c)[:,None]*np.array([.94,.98,1.06]);roof=smooth(.98,1.04,X[:,1])*(X[:,0]>-1.5)*smooth(30,60,lum(c));g=g*(1-.55*roof[:,None]);return mix(c,g,brown)
    def painted(X,N):
        c0=calm(raw(X,N),X,N);side=X[:,2]>0;Xm=np.where(side[:,None],X*flip,X);Nm=np.where(side[:,None],N*flip,N)
        c0=np.where(side[:,None],calm(raw(Xm,Nm),Xm,Nm),c0);tot=np.zeros(len(X));acc=np.zeros_like(c0)
        for ref,pw in(('race_top',5),('race_front2',7),('race_back2',5)):
            c,w=view(ref,Xm,Nm,pw);d,wd=view(ref,X,N,pw);k=(wd>1e-4)&(np.abs(X[:,2])<(.60 if ref=='race_top' else .75));c=np.where(k[:,None],d,c);w=np.where(k,wd,w)
            if ref=='race_front2': w=w*(1-smooth(1.55,1.75,X[:,0]))*(1-smooth(-1.75,-1.9,X[:,0]))
            if ref=='race_top': w=w*smooth(-.4,.1,X[:,0])*1.6
            if ref=='race_back2': w=w*smooth(-.9,-1.4,X[:,0])*2
            if ref=='race_top': force=(wd>1e-6)&(N[:,1]>.2)&(((np.abs(X[:,2])<.34)&(X[:,0]>1.2))|((np.abs(X[:,2])<.5)&(X[:,0]<.62)&(X[:,0]>.33)));w=np.where(force,30.,w);c=np.where(force[:,None],d,c)
            w=w**1.6;tot+=w;acc+=calm(c,X,N)*w[:,None]
        return mix(c0,acc/np.maximum(tot,1e-9)[:,None],smooth(1e-5,5e-4,tot))
    C=painted(X,N)
    # lettering on the other side the right way round
    s_=420;w_,h_=int(4.8*s_),int(1.35*s_);Q=Pr*L;S=np.stack([(2.4-Q[:,0])*s_,h_-10-Q[:,1]*s_],1);t,b,_=raster(S,50+Q[:,2],Ir,w_,h_);m2=t>=0
    A=(Pr[Ir[t[m2]]]*b[m2][...,None]).sum(1)*L;B=(Nr[Ir[t[m2]]]*b[m2][...,None]).sum(1);B/=np.linalg.norm(B,axis=1)[:,None]+1e-9
    im=np.zeros((h_,w_,3),np.float32);im[m2]=painted(A,B)
    for x0,x1,y0,y1 in BOX:
        k=(X[:,2]>.3)&(N[:,2]>.25)&(X[:,0]<x0)&(X[:,0]>x1)&(X[:,1]>y0)&(X[:,1]<y1);e=np.minimum.reduce([x0-X[k,0],X[k,0]-x1,X[k,1]-y0,y1-X[k,1]])
        C[k]=mix(C[k],sample(im,np.stack([(2.4-(x0+x1-X[k,0]))*s_,h_-10-X[k,1]*s_],1)),smooth(0,.012,e))
    a=smooth(.45,.8,-N[:,1])*smooth(.3,.2,X[:,1]);C=mix(C,np.full_like(C,30)+[0,1,4],a)
sat=C.max(1)-C.min(1);x,y,z=X[:,0],X[:,1],np.abs(X[:,2]);l=lum(C);red=C[:,0]-np.maximum(C[:,1],C[:,2])
head,tail={'race':((x>1.55)&(z>.45)&(y<.85)&(l>150)&(sat<110)&(N[:,0]>-.2)&(y>.2)&~((y>.42)&(z<.5)),(x<-1.7)&(y>.55)&(y<.88)&(z>.2)&(z<.88)&(red>45)),
    'van':((x>2.15)&(y>.98)&(y<1.27)&(z>.45)&(l>150),(x<-2.15)&(z>.78)&(y>.93)&(y<1.52)&(red>45)),'city':((x>1.45)&(y>.45)&(y<.9)&(l>165),(x<-1.65)&(y>.72)&(y<1.0)&(red>50))}[car]
lm=np.zeros((SZ,SZ,3),np.uint8);lm[m]=np.stack([head*255,tail*255,head*0],1);lm=cv2.resize(cv2.GaussianBlur(lm,(0,0),1.5),(512,512),interpolation=cv2.INTER_AREA);Image.fromarray(lm).save(f'parts/{car}_lights.png');print('lights',head.sum(),tail.sum())
C=np.clip(C,0,255);im=np.zeros((SZ,SZ,3),np.float32);im[m]=C
bad=~m;idx=cv2.distanceTransformWithLabels(bad.astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)[1];lut=np.zeros((idx.max()+1,3),np.float32);lut[idx[m]]=im[m];im[bad]=lut[idx[bad]]
Image.fromarray(im.astype(np.uint8)).save(f'parts/{car}.png');say('done')
