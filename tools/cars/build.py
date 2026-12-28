# build.py car : cuts a car into parts, few triangles, and paints them. -> /tmp/w/parts/<car>.npz + texture
import sys,os,time,numpy as np,numba as nb,bpy,bmesh,cv2
from PIL import Image
from scipy.spatial import cKDTree
from scipy.interpolate import RBFInterpolator
from geo import *
from flow import ref_square
from spec import SPEC
car=sys.argv[1];sp=SPEC[car];t0=time.time()
def say(*a): print(f'{time.time()-t0:5.1f}',*a,flush=True)
Pr,Nr,Ur,Ir,T=load(sp.get('file',f'/tmp/dl/{car}/{car}_plain.glb'));L=sp['long'];P=Pr*L
# only what can be seen from outside
def visible():
    f='/tmp/w/vis_%s.npy'%car
    if os.path.exists(f): return np.load(f)
    seen=np.zeros(len(Ir),bool);c=(Pr.max(0)+Pr.min(0))/2;n=110
    for i in range(n):
        y=1-2*(i+.5)/n;a=i*2.39996;p=np.array([a,np.arcsin(y),0,np.log(3.),0,0,np.log(2.4)]);S,Z=project(Pr,p,900,c);t,_,_=raster(S,Z,Ir,900,900);seen[np.unique(t[t>=0])]=1
    for _ in range(2):
        v=np.zeros(len(Pr),bool);v[Ir[seen]]=1;seen|=v[Ir].any(1)
    np.save(f,seen);return seen
seen=visible();say('seen',seen.sum(),len(seen))
keep=seen.copy();C=P[Ir].mean(1)
for x,h,r in sp['wheels']:
    keep&=~((np.hypot(C[:,0]-x,C[:,1]-h)<r*.97)&(np.abs(C[:,2])>sp['tuck']))
I=Ir[keep&(C[:,1]>sp['low'])]
if 'junk' in sp: c_=P[I].mean(1);I=I[~sp['junk'](c_[:,0],c_[:,1],c_[:,2])]
# fewer triangles
bpy.ops.wm.read_factory_settings(use_empty=True)
me=bpy.data.meshes.new('m');me.from_pydata([tuple(p) for p in P],[],[tuple(int(k) for k in f) for f in I]);bm=bmesh.new();bm.from_mesh(me);bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=5e-4)
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
# crumbs
seen_v=set();
for v in list(bm.verts):
    if v in seen_v: continue
    st=[v];g=[v];seen_v.add(v)
    while st:
        for e in st.pop().link_edges:
            for o in e.verts:
                if o not in seen_v: seen_v.add(o);st.append(o);g.append(o)
    if len(g)<60: bmesh.ops.delete(bm,geom=g,context='VERTS') if all(x.is_valid for x in g) else None
bm.to_mesh(me);ob=bpy.data.objects.new('m',me);bpy.context.collection.objects.link(ob);bpy.context.view_layer.objects.active=ob
m=ob.modifiers.new('d','DECIMATE');m.ratio=sp['tris']/len(me.polygons);m.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier='d')
V=np.array([v.co for v in me.vertices]);F=np.array([list(p.vertices) for p in me.polygons]);say('few',len(F))
# cut along the outlines
def split(V,F,a,b,ax,cond):
    """Cuts triangles that cross the line a-b, seen along the third axis."""
    d=b-a;l=np.hypot(*d);n=np.array([-d[1],d[0]])/l;Q=V[:,ax]
    s=(Q-a)@n;s[np.abs(s)<1.5e-3]=0;f=s[F];al=((Q-a)@(d/l))[F]
    cr=(f.min(1)<0)&(f.max(1)>0)&(al.max(1)>-.02)&(al.min(1)<l+.02)&cond(V,F)
    V=list(V);out=[F[~cr]];new=[];cache={}
    def mid(i,j):
        k=(min(i,j),max(i,j))
        if k not in cache: t=s[k[0]]/(s[k[0]]-s[k[1]]);cache[k]=len(V);V.append(V[k[0]]*(1-t)+V[k[1]]*t)
        return cache[k]
    # neighbours of a cut edge must be cut too: cut every triangle that shares one
    for t in F[cr]:
        poly=[[],[]]
        for i in range(3):
            p,q=t[i],t[(i+1)%3]
            if s[p]>=0: poly[0].append(p)
            if s[p]<=0: poly[1].append(p)
            if s[p]*s[q]<0: m_=mid(p,q);poly[0].append(m_);poly[1].append(m_)
        for g in poly:
            for k in range(1,len(g)-1): new.append((g[0],g[k],g[k+1]))
    # T junctions at the ends of the line
    F2=np.concatenate([out[0],np.array(new,int).reshape(-1,3)])
    for _ in range(3):
        fix=[];ok=np.ones(len(F2),bool)
        E={k:v for k,v in cache.items()}
        if not E: break
        keys=np.sort(np.stack([F2,np.roll(F2,-1,1)],-1),-1);code=keys[...,0]*10**7+keys[...,1];has=np.isin(code,np.array([a_*10**7+b_ for a_,b_ in E]))
        for r in np.where(has.any(1))[0]:
            i=np.where(has[r])[0][0];p,q,o=F2[r][i],F2[r][(i+1)%3],F2[r][(i+2)%3];k=E[(min(p,q),max(p,q))];ok[r]=False;fix+=[(p,k,o),(k,q,o)]
        if not fix: break
        F2=np.concatenate([F2[ok],np.array(fix,int)])
    return np.array(V),F2
def nor(V,F):
    n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);return n/(np.linalg.norm(n,axis=1)[:,None]+1e-12)
def inside(p,poly):
    x,y=p[:,0],p[:,1];o=np.zeros(len(p),bool)
    for i in range(len(poly)):
        a,b=poly[i],poly[i-1];c=((a[1]>y)!=(b[1]>y));o^=c&(x<(b[0]-a[0])*(y-a[1])/(b[1]-a[1]+1e-15)+a[0])
    return o
AX={'side':[0,1],'end':[2,1],'top':[0,2]}
def cond_of(c):
    def f(V,F):
        m=V[F].mean(1);n=nor(V,F);return c(m[:,0],m[:,1],m[:,2],n[:,0],n[:,1],n[:,2])
    return f
lab=None;names=['body']
for x,h,r in sp['wheels']:
    ring=np.array([(x+r*np.cos(a),h+r*np.sin(a)) for a in np.linspace(0,2*np.pi,33)[:-1]]);co=cond_of(lambda X,Y,Z,a,b,c:np.abs(Z)>sp['tuck'])
    for i in range(32): V,F=split(V,F,ring[i-1],ring[i],[0,1],co)
    m=V[F].mean(1);F=F[~((np.hypot(m[:,0]-x,m[:,1]-h)<r*.999)&(np.abs(m[:,2])>sp['tuck']))]
for name,(view,poly,c) in sp['parts'].items():
    poly=np.array(poly,float);co=cond_of(c)
    for i in range(len(poly)): V,F=split(V,F,poly[i-1],poly[i],AX[view],co)
area=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1);F=F[area>1e-8]
lab=np.zeros(len(F),int);m=V[F].mean(1)
for k,(name,(view,poly,c)) in enumerate(sp['parts'].items(),1):
    s=inside(m[:,AX[view]],np.array(poly,float))&cond_of(c)(V,F);lab[s&((lab==0)|(name[:2]=='g_'))]=k;names.append(name)
say('cut',len(F),{n:int((lab==i).sum()) for i,n in enumerate(names)})
# normals of the fine model
hv=P;kn=cKDTree(hv);d,j=kn.query(V,k=8);fn=nor(V,F)
cn=np.zeros((len(F),3,3))
for i in range(3):
    n8=Nr[j[F[:,i]]];w=np.maximum((n8*fn[:,None]).sum(-1)-.35,0)*(1/(d[F[:,i]]+.004));q=(n8*w[...,None]).sum(1)+fn*1e-3;cn[:,i]=q/np.linalg.norm(q,axis=1)[:,None]
# a picture for what stays
glass=np.array([n[:2]=='g_' for n in names])[lab]
me=bpy.data.meshes.new("u");me.from_pydata([tuple(p) for p in V],[],[tuple(int(k) for k in f) for f in F[~glass]]);ob=bpy.data.objects.new('u',me);bpy.context.collection.objects.link(ob)
for o in bpy.context.selected_objects:o.select_set(False)
ob.select_set(True);bpy.context.view_layer.objects.active=ob;bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.uv.smart_project(angle_limit=np.radians(60),island_margin=.0012,area_weight=.3,correct_aspect=True);bpy.ops.object.mode_set(mode='OBJECT')
Fs=F[~glass];getuv=lambda:np.array([l.uv for l in me.uv_layers.active.data]).reshape(-1,3,2)
@nb.njit(cache=True)
def twice(S,w):
    """Triangles that lie on another one in the picture."""
    own=np.full((w,w),-1,np.int64);hit=np.zeros((len(S)));A=np.zeros(len(S))
    for t in range(len(S)):
        x0,y0,x1,y1,x2,y2=S[t,0,0],S[t,0,1],S[t,1,0],S[t,1,1],S[t,2,0],S[t,2,1];D=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(D)<1e-9: continue
        for y in range(int(min(y0,y1,y2)),min(w-1,int(max(y0,y1,y2)))+1):
            for x in range(int(min(x0,x1,x2)),min(w-1,int(max(x0,x1,x2)))+1):
                p=x+.5;q=y+.5;u=((x1-p)*(y2-q)-(x2-p)*(y1-q))/D;v=((x2-p)*(y0-q)-(x0-p)*(y2-q))/D
                if u>.02 and v>.02 and 1-u-v>.02:
                    A[t]+=1
                    if own[y,x]>=0: hit[t]+=1
                    else: own[y,x]=t
    return hit
for turn in range(4):
    bad=twice(getuv()*2048,2048)>0;say('on top of others',bad.sum())
    if not bad.any(): break
    for p,k in zip(me.polygons,bad): p.select=bool(k)
    for e in me.edges: e.select=False
    for v in me.vertices: v.select=False
    bpy.context.tool_settings.mesh_select_mode=(False,False,True)
    for p,k in zip(me.polygons,bad): p.select=bool(k)
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.uv.smart_project(angle_limit=np.radians([35,20,8,3][turn]),island_margin=.001,area_weight=0,correct_aspect=True)
    bpy.ops.mesh.select_all(action='SELECT');bpy.ops.uv.select_all(action='SELECT');bpy.ops.uv.average_islands_scale();bpy.ops.uv.pack_islands(rotate=True,margin=.0012);bpy.ops.object.mode_set(mode='OBJECT')
uv=np.zeros((len(F),3,2));uv[~glass]=getuv();uv[...,1]=1-uv[...,1];say('uv')
np.savez_compressed(f'/tmp/w/parts/{car}.npz',V=V,F=F,lab=lab,names=names,cn=cn,uv=uv)
