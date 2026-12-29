"""Art-only silhouette adjustment for the project's fictional game-space prop.
Preserves materials, UVs, colors and all grip-area geometry. This is not a
functional object design; no internal components, operation or engineering.
"""
from pathlib import Path
import math,struct,json,sys
import numpy as np
src,out=map(Path,sys.argv[1:3])
b=src.read_bytes();jl=struct.unpack_from('<I',b,12)[0];doc=json.loads(b[20:20+jl]);off=20+jl;bl=struct.unpack_from('<I',b,off)[0];binary=bytearray(b[off+8:off+8+bl])
processed=set()
def view(i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']]
 assert a['componentType']==5126 and a['type']=='VEC3' and v.get('byteStride',12)==12
 return np.frombuffer(binary,dtype='<f4',count=a['count']*3,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,3)
for mesh in doc['meshes']:
 for p in mesh['primitives']:
    pos=p['attributes']['POSITION'];normal=p['attributes'].get('NORMAL')
    if pos in processed:continue
    processed.add(pos)
    a=view(pos);old=a.copy()
    # Sculpture changes only the forward decorative shape; hand placement stays fixed.
    u=np.clip((old[:,2]-.20)/.46,0,1)
    t=u*u*(3-2*u)
    dt=np.where((u>0)&(u<1),6*u*(1-u)/.46,0)
    sx=1-.19*t;sy=1-.16*t
    a[:,0]=old[:,0]*sx
    a[:,1]=.015+(old[:,1]-.015)*sy
    a[:,2]=old[:,2]+.090*t
    doc['accessors'][pos]['min']=a.min(0).tolist();doc['accessors'][pos]['max']=a.max(0).tolist()
    if normal is not None:
      n=view(normal);nold=n.copy()
      nx=nold[:,0]/sx;ny=nold[:,1]/sy
      nz=(nold[:,2]-old[:,0]*(-.19*dt)*nx-(old[:,1]-.015)*(-.16*dt)*ny)/(1+.09*dt)
      q=np.stack((nx,ny,nz),axis=1)
      n[:]=q/np.maximum(np.linalg.norm(q,axis=1,keepdims=True),1e-8)
chunk=json.dumps(doc,separators=(',',':')).encode();chunk+=b' '*((-len(chunk))%4)
out.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(binary))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(binary),0x004e4942)+binary)
print('ORIGINAL_DECORATIVE_SILHOUETTE',out.name,len(processed),'model surfaces')
