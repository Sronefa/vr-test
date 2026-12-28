# export.py : parts of all three cars, their wheels and what is underneath -> cars.glb, for Godot (forward is -Z)
import json,struct,sys,numpy as np
from PIL import Image,ImageDraw
from spec import SPEC
OUT=sys.argv[1]
SW={'tyre':(26,26,30),'wall':(38,38,43),'rim':(52,54,62),'silver':(176,182,192),'black':(18,18,22),'dark':(30,31,37),'yellow':(214,170,40),'disc':(120,122,130),'glow':(255,120,30),'teal':(40,190,190),'red':(200,40,36),'cloth':(58,60,70),'edge':(24,25,30),'battery':(60,66,78),'copper':(196,120,62),'cream':(196,184,160),'grey':(96,100,112),'steel':(140,146,158)}
names=list(SW)
pal=Image.new('RGB',(64,64));d=ImageDraw.Draw(pal)
for i,n in enumerate(names): d.rectangle((i%8*8,i//8*8,i%8*8+7,i//8*8+7),fill=SW[n])
pal.save(OUT+'/cars_bits.png')
def su(n): i=names.index(n);return ((i%8*8+4)/64,(i//8*8+4)/64)
class Mesh:
    def __init__(s): s.P=[];s.N=[];s.U=[]
    def tri(s,p,n=None,u=(0,0)):
        p=np.asarray(p,float)
        if n is None:
            n=np.cross(p[1]-p[0],p[2]-p[0]);l=np.linalg.norm(n)
            if l<1e-12: return
            n=np.repeat((n/l)[None],3,0)
        s.P.append(p);s.N.append(np.asarray(n,float));s.U.append(np.asarray(u,float) if np.ndim(u)==2 else np.repeat(np.array(u,float)[None],3,0))
    def quad(s,a,b,c,d,col,n=None):
        s.tri((a,b,c),None if n is None else (n[0],n[1],n[2]),su(col));s.tri((a,c,d),None if n is None else (n[0],n[2],n[3]),su(col))
    def many(s,P,N,U): s.P+=list(P);s.N+=list(N);s.U+=list(U)
    def box(s,lo,hi,col):
        a,b=np.array(lo,float),np.array(hi,float);c=lambda i:np.array([b[0] if i&1 else a[0],b[1] if i&2 else a[1],b[2] if i&4 else a[2]])
        for q in((0,4,6,2),(1,3,7,5),(0,1,5,4),(2,6,7,3),(0,2,3,1),(4,5,7,6)): s.quad(*[c(i) for i in q],col)
    def lathe(s,prof,cols,k=28):
        """Round the z axis: points (radius, z), one colour for each step."""
        for (r0,z0),(r1,z1),col in zip(prof,prof[1:],cols):
            dn=np.array([z1-z0,-(r1-r0)]);dn=dn/(np.linalg.norm(dn)+1e-9)
            for i in range(k):
                a,b=2*np.pi*i/k,2*np.pi*(i+1)/k;f=lambda r,z,t:np.array([np.cos(t)*r,np.sin(t)*r,z]);g=lambda t:np.array([np.cos(t)*dn[0],np.sin(t)*dn[0],dn[1]])
                q=(f(r0,z0,a),f(r0,z0,b),f(r1,z1,b),f(r1,z1,a));n=(g(a),g(b),g(b),g(a));w=np.cross(q[1]-q[0],q[2]-q[0])+np.cross(q[2]-q[0],q[3]-q[0])
                if w@g(a)<0: q=q[::-1];n=n[::-1]
                s.quad(*q,col,n)
def wheel(car,R):
    """The outside looks along +z. Its middle is the middle of the tyre."""
    m=Mesh();h={'race':.155,'van':.115,'city':.13}[car];r=R*{'race':.70,'van':.68,'city':.76}[car]
    side='yellow' if car=='race' else 'wall'
    m.lathe([(r*.98,-h*.8),(r*1.02,-h),(R*.95,-h),(R,-h*.7),(R*1.0,-h*.25),(R*.985,-h*.2),(R*.985,h*.0),(R,h*.05),(R,h*.7),(R*.95,h),(R*.915,h*1.012),(R*.885,h*1.016),(r*1.08,h*1.02),(r*1.02,h*.98),(r,h*.86)],['wall','wall','tyre','tyre','black','black','black','tyre','tyre','wall',side,'wall','wall','wall'],32)
    m.lathe([(r,h*.86),(r*.95,h*.84),(r*.93,h*.5),(r*.93,-h*.75),(.03,-h*.8)],['silver' if car=='city' else 'rim','rim','dark','dark'],28)
    n={'race':10,'van':10,'city':5}[car];zf=h*(.55 if car=='race' else .8);zr=h*.80
    for k in range(n):
        a=2*np.pi*k/n;rot=lambda p:np.array([p[0]*np.cos(a)-p[1]*np.sin(a),p[0]*np.sin(a)+p[1]*np.cos(a),p[2]])
        if car=='city': sec=[(r*.16,-.055,.05,0),(r*.50,-.075,.06,-.02),(r*.94,-.10,.035,-.06)];col='rim'
        elif car=='van': sec=[(r*.15,-.026,.026,0),(r*.6,-.030,.030,0),(r*.95,-.040,.040,0)];col='silver' if k%1==0 else 'rim'
        else: sec=[(r*.16,-.022,.022,0),(r*.55,-.016,.016,0),(r*.95,-.028,.028,0)];col='rim'
        for (r0,a0,b0,s0),(r1,a1,b1,s1) in zip(sec,sec[1:]):
            z0=zf+(zr-zf)*(r0/r)**2;z1=zf+(zr-zf)*(r1/r)**2;t=.03
            A,B,C_,D=[rot(p) for p in((r0,a0+s0,z0),(r1,a1+s1,z1),(r1,b1+s1,z1),(r0,b0+s0,z0))];lo=np.array([0,0,t])
            m.quad(A,B,C_,D,col);m.quad(A-lo,B-lo,B,A,'dark');m.quad(D,C_,C_-lo,D-lo,'dark')
            if car=='city':
                e=lambda p,q,f:p+(q-p)*f;up=np.array([0,0,.004]);m.quad(e(D,A,.30)+up,e(C_,B,.30)+up,C_+up,D+up,'silver')
                if k==0 or k==2: m.quad(e(D,A,.42)+up,e(C_,B,.42)+up,e(C_,B,.36)+up,e(D,A,.36)+up,'teal') if r1>r*.8 else None
            if car=='van': e=lambda p,q,f:p+(q-p)*f;up=np.array([0,0,.003]);m.quad(e(A,D,.38)+up,e(B,C_,.38)+up,e(B,C_,.62)+up,e(A,D,.62)+up,'black')
    m.lathe([(r*.19,zf-.02),(r*.18,zf+.012),(r*.12,zf+.018),(.001,zf+.018)],['rim','silver' if car!='race' else 'black','black'],14)
    for k in range(5): a=2*np.pi*k/5;m.lathe
    b=Mesh();z=-h*.15;col='glow' if car=='race' else 'disc'
    b.lathe([(r*.80,z-.012),(r*.80,z+.012),(r*.45,z+.014),(r*.42,z+.03),(.02,z+.03)],['disc',col,'dark','dark'],24)
    cc={'race':'red','van':'grey','city':'teal'}[car]
    for t0 in np.linspace(2.5,3.5,5)[:-1]:
        f=lambda q,t,zz:np.array([np.cos(t)*q,np.sin(t)*q,zz]);t1=t0+.25;R0,R1=r*.55,r*.86;Z=z+.045
        b.quad(f(R0,t0,Z),f(R1,t0,Z),f(R1,t1,Z),f(R0,t1,Z),cc);b.quad(f(R1,t0,Z),f(R1,t0,z-.03),f(R1,t1,z-.03),f(R1,t1,Z),cc)
    return m,b
def gd(p): p=np.asarray(p);return np.stack([p[...,2],p[...,1],-p[...,0]],-1)
bins=bytearray();views=[];acc=[];meshes=[];nodes=[];info={}
def put(a,comp,typ,tgt,mm=False):
    while len(bins)%4: bins.append(0)
    views.append(dict(buffer=0,byteOffset=len(bins),byteLength=a.nbytes,target=tgt));bins.extend(a.tobytes());x=dict(bufferView=len(views)-1,componentType=comp,count=len(a),type=typ)
    if mm: x['min']=a.min(0).tolist();x['max']=a.max(0).tolist()
    acc.append(x);return len(acc)-1
def add(name,P,N,U,turn=True,mid=None):
    P,N,U=[np.asarray(x,float).reshape(-1,k) for x,k in((P,3),(N,3),(U,2))]
    if turn: P,N=gd(P),gd(N)
    if mid is not None: P=P-mid
    v=np.round(np.concatenate([P,N*.5,U],1),5);u,i=np.unique(v,axis=0,return_inverse=True);n=u[:,3:6]/(np.linalg.norm(u[:,3:6],axis=1)[:,None]+1e-9);i=i.ravel().astype('<u4')
    pr=dict(attributes=dict(POSITION=put(u[:,:3].astype('<f4'),5126,'VEC3',34962,True),NORMAL=put(n.astype('<f4'),5126,'VEC3',34962),TEXCOORD_0=put(u[:,6:].astype('<f4'),5126,'VEC2',34962)),indices=put(i,5125,'SCALAR',34963))
    meshes.append(dict(name=name,primitives=[pr]));nodes.append(dict(name=name,mesh=len(meshes)-1));return len(i)//3,(u[:,:3].min(0),u[:,:3].max(0))
tot={}
for car in('race','van','city'):
    sp=SPEC[car];d=np.load(f'parts/{car}.npz');V,F,lab,names_,cn,uv=d['V'],d['F'],d['lab'],[str(n) for n in d['names']],d['cn'],d['uv'];T=V[F];fn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]);x0,x1,y0=sp['cabin'];info[car]={};count=0
    for k,n in enumerate(names_):
        f=np.where(lab==k)[0]
        if len(f)==0: continue
        if n[:2]=='g_':
            # flat enough to draw cracks and spit on: uv is the place on the pane
            q=T[f].reshape(-1,3);c=q.mean(0);nn=cn[f].reshape(-1,3).mean(0);nn/=np.linalg.norm(nn);up=np.array([0,1.,0]);up-=nn*(up@nn);up/=np.linalg.norm(up);r=np.cross(up,nn)
            u=np.stack([(q-c)@r+.0,-((q-c)@up)],1);a,b=add(f'{car}_{n}',q-cn[f].reshape(-1,3)*.012,cn[f],u);info[car][n]=dict(lo=b[0].tolist(),hi=b[1].tolist(),mid=gd(c).tolist(),out=gd(nn).tolist(),up=gd(up).tolist());count+=a;continue
        a,b=add(f'{car}_{n}',T[f],cn[f],uv[f]);count+=a;info[car][n]=dict(lo=b[0].tolist(),hi=b[1].tolist())
        if n in('bumper','rack','wing') or n[:6]=='mirror': continue
        m=Mesh();c=T[f].mean(1);g=f[(c[:,0]>x0)&(c[:,0]<x1)&(c[:,1]>y0)]
        vn=np.zeros_like(V)
        for i in range(3): np.add.at(vn,F[f][:,i],fn[f])
        vn/=np.linalg.norm(vn,axis=1)[:,None]+1e-12;thick=.04 if car!='van' else .05;W=V-vn*thick
        for t in F[g]: p=W[t][::-1];m.tri(p,-vn[t][::-1],su('cloth'))
        E={}
        for t in F[f]:
            for i in range(3): E.setdefault((min(t[i],t[(i+1)%3]),max(t[i],t[(i+1)%3])),[]).append((t[i],t[(i+1)%3]))
        for e in E.values():
            if len(e)==1:
                i,j=e[0];c=(V[i]+V[j])/2
                if x0<c[0]<x1 and c[1]>y0: m.quad(V[j],V[i],W[i],W[j],'edge')
        if n=='body':
            for (wx,h,r),R in zip(sp['wheels'],sp['size']):
                for s in(-1,1):
                    zi,zo=s*sp['tuck'],s*(sp['face']-.04);k_=20
                    for i in range(k_):
                        a,b=np.linspace(-.35,np.pi+.35,k_+1)[i:i+2];f2=lambda t,z:np.array([wx+r*np.cos(t),h+r*np.sin(t),z]);n2=lambda t:np.array([-np.cos(t),-np.sin(t),0])
                        q=[f2(a,zi),f2(b,zi),f2(b,zo),f2(a,zo)];nn=[n2(a),n2(b),n2(b),n2(a)]
                        if s>0: q=q[::-1];nn=nn[::-1]
                        if np.cross(q[1]-q[0],q[2]-q[0])@nn[0]<0: q=q[::-1];nn=nn[::-1]
                        m.quad(*q,'black',nn);p=[np.array([wx,h,zi]),f2(a,zi),f2(b,zi)];m.tri(p if s>0 else p[::-1],None,su('dark'))
            fl=sp['floor'];wf,wr=sp['wheels'][0],sp['wheels'][1];t=sp['tuck']-.01;L=sp['long']/2
            m.box((-L+.32,fl,-t),(L-.35,fl+.03,t),'dark');m.box((wr[0]+wr[2]+.02,fl,-.86),(wf[0]-wf[2]-.02,fl+.03,.86),'dark')
            m.box((-.55,fl-.035,-.42),(.75,fl,.42),'battery');m.box((-.50,fl-.045,-.36),(-.42,fl,.36),'copper');m.box((.62,fl-.045,-.36),(.70,fl,.36),'copper')
            m.box((wr[0]-.16,fl-.04,-.2),(wr[0]+.2,fl+.02,.16),'steel')
            for w in(wf,wr): m.box((w[0]-.03,w[1]-.03,-.75),(w[0]+.03,w[1]+.03,.75),'grey')
            for z,c in((-.06,'red'),(0,'yellow'),(.06,'teal')): m.box((wr[0]+.2,fl-.02,z-.012),(-.55,fl+.004,z+.012),c)
        if m.P: a,b=add(f'{car}_{n}_in',m.P,m.N,m.U);count+=a
    w,b=wheel(car,sp['size'][0]);
    # the wheels look to the right, +X
    t=lambda M:(np.asarray(M).reshape(-1,3)[:,[2,1,0]]*np.array([1,1,-1]))
    a,_=add(f'{car}_tyre',t(w.P),t(w.N),w.U,False);a2,_=add(f'{car}_brake',t(b.P),t(b.N),b.U,False);count+=4*(a+a2)
    info[car]['wheels']=[[s*(sp['face']-{'race':.155,'van':.115,'city':.13}[car]),R,-wx] for (wx,h,r),R in zip(sp['wheels'],sp['size']) for s in(-1,1)];info[car]['radius']=list(sp['size']);tot[car]=count
    Image.open(f'parts/{car}.png').save(f'{OUT}/car_{car}.png');Image.open(f'parts/{car}_lights.png').save(f'{OUT}/car_{car}_lights.png')
while len(bins)%4: bins.append(0)
j=json.dumps(dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(bins))])).encode();j+=b' '*(-len(j)%4)
open(OUT+'/cars.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(bins))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(bins),b'BIN\0')+bins)
json.dump(info,open('parts/info.json','w'),indent=0);print(tot)
for c in info: print(c,{k:[np.round(v['lo'],2).tolist(),np.round(v['hi'],2).tolist()] for k,v in info[c].items() if isinstance(v,dict)},info[c]['wheels'])
