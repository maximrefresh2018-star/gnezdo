"""Visual-only first-person sleeve composition; preserves the wrapped hands,
the original prop contact pose, UVs and all material images. No functional
object geometry or gameplay is modified."""
from pathlib import Path
import struct,json,sys
import numpy as np
src,out=map(Path,sys.argv[1:3])
b=src.read_bytes();jl=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+jl]);off=20+jl;bl=struct.unpack_from('<I',b,off)[0];buf=bytearray(b[off+8:off+8+bl])
def view(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]
 assert a['componentType']==5126 and a['type']=='VEC3'
 return np.frombuffer(buf,dtype='<f4',count=a['count']*3,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,3)
done=set()
for mesh in j['meshes']:
 for p in mesh['primitives']:
  mat=j['materials'][p['material']]['name'].lower()
  if not any(k in mat for k in ('cotton','cuff protection','skin under cuff','cuff webbing')):continue
  pi=p['attributes']['POSITION'];ni=p['attributes']['NORMAL']
  if pi in done:continue
  done.add(pi);a=view(pi);old=a.copy()
  t=np.clip((-old[:,2]-.045)/.36,0,1);u=t*t*(3-2*t)
  du=np.where((t>0)&(t<1),-6*t*(1-t)/.36,0)
  left=old[:,0]>.20
  lift=np.where(left,.215,.165)
  shift=np.where(left,.034,-.010)
  a[:,0]=old[:,0]+shift*u;a[:,1]=old[:,1]+lift*u;a[:,2]=old[:,2]+.065*u
  n=view(ni);nn=n.copy()
  nz=(nn[:,2]-shift*du*nn[:,0]-lift*du*nn[:,1])/np.maximum(.15,1+.065*du)
  q=np.stack((nn[:,0],nn[:,1],nz),axis=1);n[:]=q/np.maximum(np.linalg.norm(q,axis=1,keepdims=True),1e-8)
  j['accessors'][pi]['min']=a.min(0).tolist();j['accessors'][pi]['max']=a.max(0).tolist()
chunk=json.dumps(j,separators=(',',':')).encode();chunk+=b' '*((-len(chunk))%4)
out.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(buf))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(buf),0x004e4942)+buf)
print('SLEEVE_VISUAL_VARIANT',out.name,len(done))
