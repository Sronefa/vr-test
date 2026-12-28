# doorframes.py : the frame of the van's back windows was cut off as part of the body, and stayed in the air when the
# doors opened. This gives it to the doors. Run it once after export.py.
import json,struct,sys,numpy as np
path=sys.argv[1] if len(sys.argv)>1 else 'props/cars/cars.glb'
raw=open(path,'rb').read();n=struct.unpack('<I',raw[12:16])[0];j=json.loads(raw[20:20+n]);data=raw[28+n:]
WIDE={5126:4,5125:4};MANY={'VEC3':3,'VEC2':2,'SCALAR':1}
def read(i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];k=MANY[a['type']]
    return np.frombuffer(data,'<f4' if a['componentType']==5126 else '<u4',a['count']*k,v['byteOffset']).reshape(-1,k)
parts={}
for m in j['meshes']:
    p=m['primitives'][0];i=read(p['indices']).ravel();parts[m['name']]=[read(p['attributes'][k])[i].reshape(-1,3,w) for k,w in(('POSITION',3),('NORMAL',3),('TEXCOORD_0',2))]
for end in('','_in'):
    b=parts['van_body'+end];c=b[0].mean(1)
    loose=(np.abs(c[:,0])<.775)&(c[:,1]>.62)&(c[:,1]<2.02)&(c[:,2]>2.2)
    for side,s in(('l',-1),('r',1)):
        take=loose&(c[:,0]*s>0);door=parts[f'van_back_{side}{end}'];print(end,side,take.sum())
        for k in range(3): door[k]=np.concatenate([door[k],b[k][take]])
    for k in range(3): b[k]=b[k][~loose]
bins=bytearray();views=[];acc=[]
def put(a,comp,typ,tgt,mm=False):
    while len(bins)%4: bins.append(0)
    views.append(dict(buffer=0,byteOffset=len(bins),byteLength=a.nbytes,target=tgt));bins.extend(a.tobytes());x=dict(bufferView=len(views)-1,componentType=comp,count=len(a),type=typ)
    if mm: x['min']=a.min(0).tolist();x['max']=a.max(0).tolist()
    acc.append(x);return len(acc)-1
for m in j['meshes']:
    P,N,U=[x.reshape(-1,x.shape[2]) for x in parts[m['name']]]
    u,i=np.unique(np.concatenate([P,N,U],1),axis=0,return_inverse=True)
    m['primitives']=[dict(attributes=dict(POSITION=put(u[:,:3].astype('<f4'),5126,'VEC3',34962,True),NORMAL=put(u[:,3:6].astype('<f4'),5126,'VEC3',34962),TEXCOORD_0=put(u[:,6:].astype('<f4'),5126,'VEC2',34962)),indices=put(i.ravel().astype('<u4'),5125,'SCALAR',34963))]
while len(bins)%4: bins.append(0)
j.update(accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(bins))]);t=json.dumps(j).encode();t+=b' '*(-len(t)%4)
open(path,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(t)+len(bins))+struct.pack('<I4s',len(t),b'JSON')+t+struct.pack('<I4s',len(bins),b'BIN\0')+bins)
