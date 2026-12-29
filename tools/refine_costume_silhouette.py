"""Refine only the original added decorative equipment on a skinned character.
Base body, UVs, weights, joints, animation/bind data and all original gait
remain unchanged. The pack becomes more compact and the scout's tied hair
is slightly more visible in silhouette.
"""
from pathlib import Path
import struct,json,sys
import numpy as np
for f in sys.argv[1:]:
 path=Path(f);sex='f' if '_f.' in path.name else 'm'
 b=path.read_bytes();jl=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+jl]);off=20+jl;bl=struct.unpack_from('<I',b,off)[0];binary=bytearray(b[off+8:off+8+bl])
 p=j['meshes'][0]['primitives'][0];attrs=p['attributes']
 def arr(k,dtype,dim):
  a=j['accessors'][attrs[k]];v=j['bufferViews'][a['bufferView']]
  return np.frombuffer(binary,dtype=dtype,count=a['count']*dim,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,dim)
 pos=arr('POSITION','<f4',3);norm=arr('NORMAL','<f4',3);uv=arr('TEXCOORD_0','<f4',2)
 jacc=j['accessors'][attrs['JOINTS_0']]['componentType'];joints=arr('JOINTS_0','<u2' if jacc==5123 else 'u1',4)
 skin=j['skins'][0]['joints'];names={j['nodes'][n]['name']:i for i,n in enumerate(skin)}
 gear=uv[:,1]>.875
 mask=gear&(joints[:,0]==names['Spine02'])&(pos[:,2]<-.10)
 old=pos[mask].copy();h=1.245 if sex=='f' else 1.355
 scale_x=.84+.08*np.clip(1-np.abs(old[:,1]-h)/.20,0,1)
 sz=.82
 pos[mask,0]=old[:,0]*scale_x
 pos[mask,2]=np.where(old[:,2]<-.14,-.14+(old[:,2]+.14)*sz,old[:,2])
 n=norm[mask].copy();n[:,0]/=scale_x;n[:,2]/=sz;n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-8);norm[mask]=n
 hair_count=0
 if sex=='f':
  hair=gear&(joints[:,0]==names['Head'])&(pos[:,2]<-.17)
  old=pos[hair].copy();t=np.clip((-old[:,2]-.17)/.15,0,1)
  pos[hair,2]=old[:,2]-.035*t
  pos[hair,1]=old[:,1]+.030*t
  hair_count=int(hair.sum())
 j['accessors'][attrs['POSITION']]['min']=pos.min(0).tolist();j['accessors'][attrs['POSITION']]['max']=pos.max(0).tolist()
 chunk=json.dumps(j,separators=(',',':')).encode();chunk+=b' '*((-len(chunk))%4)
 path.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(binary))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(binary),0x004e4942)+binary)
 print('DECORATIVE_GEAR_ONLY',path.name,'pack vertices',int(mask.sum()),'hair vertices',hair_count)
