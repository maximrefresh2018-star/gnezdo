"""Original matte glove repaint on the credited rig, using actual skin weights.
The original face, hair, geometry, animations, bind data and UVs are untouched.
"""
import json,struct,io,sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt,gaussian_filter
A=Path(sys.argv[1]);sex=sys.argv[2];assert sex in ('m','f')
p=A/f'ranger_{sex}.glb';data=p.read_bytes();jl=struct.unpack_from('<I',data,12)[0];j=json.loads(data[20:20+jl]);off=20+jl;bl=struct.unpack_from('<I',data,off)[0];buf=bytearray(data[off+8:off+8+bl])
prim=j['meshes'][0]['primitives'][0];attrs=prim['attributes']
types={5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}
def arr(i,dim):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]
 return np.frombuffer(buf,dtype=types[a['componentType']],count=a['count']*dim,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,dim)
pos=arr(attrs['POSITION'],3);uv=arr(attrs['TEXCOORD_0'],2);joint=arr(attrs['JOINTS_0'],4);weight=arr(attrs['WEIGHTS_0'],4);idx=arr(prim['indices'],1).reshape(-1,3)
names={j['nodes'][n]['name']:i for i,n in enumerate(j['skins'][0]['joints'])}
hand_ids=[names[x] for x in ('LeftHand','RightHand') if x in names]
arm_ids=[names[x] for x in ('LeftForeArm','RightForeArm') if x in names]
hand=np.sum(weight*np.isin(joint,hand_ids),axis=1)
arm=np.sum(weight*np.isin(joint,arm_ids),axis=1)
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
# Both original hands and the bright cybernetic distal forearm receive a
# dark glove/fabric repaint. Gear palette strip and head are explicitly excluded.
strength=np.clip(hand+arm*smooth(.31 if sex=='f' else .34,.40 if sex=='f' else .43,np.abs(pos[:,0])),0,1)
strength*=uv[:,1]<.875
N=1024;px=uv*N-.5;mask=np.zeros((N,N),np.float32);filled=np.zeros((N,N),bool)
for tri in idx:
 if max(strength[tri])<.001:continue
 u=px[tri];x0=max(0,int(np.ceil(u[:,0].min())));x1=min(N-1,int(np.floor(u[:,0].max())));y0=max(0,int(np.ceil(u[:,1].min())));y1=min(895,int(np.floor(u[:,1].max())))
 if x0>x1 or y0>y1:continue
 e,f=u[1]-u[0],u[2]-u[0];den=e[0]*f[1]-e[1]*f[0]
 if abs(den)<1e-8:continue
 xx,yy=np.meshgrid(np.arange(x0,x1+1)-u[0,0],np.arange(y0,y1+1)-u[0,1])
 a=(xx*f[1]-yy*f[0])/den;c=(e[0]*yy-e[1]*xx)/den;m=(a>=-.001)&(c>=-.001)&(a+c<=1.001)
 mval=(strength[tri[0]]+(strength[tri[1]]-strength[tri[0]])*a+(strength[tri[2]]-strength[tri[0]])*c)
 q=mask[y0:y1+1,x0:x1+1];q[m]=np.maximum(q[m],mval[m]);filled[y0:y1+1,x0:x1+1]|=m
d,ind=distance_transform_edt(~filled,return_indices=True)
mask=np.where(d<=3,mask[tuple(ind)],mask);mask=gaussian_filter(mask,.60)
mask[896:,:]=0
rng=np.random.default_rng(128);noise=rng.normal(0,1.5,(N,N))
for team in ['a','b']:
 path=A/f'ranger_{sex}_{team}.jpg';a=np.asarray(Image.open(path).convert('RGB'),dtype=np.float32);lum=a.mean(2)
 shading=.62+.65*lum/255
 color=np.array([49.,53.,57.])*shading[:,:,None]+(.10*(lum-gaussian_filter(lum,2.0))+noise)[:,:,None]
 # Warm graphite cloth reduces the previous glaring white plating without
 # recoloring the surrounding team jacket or skin on the face.
 out=np.clip(a*(1-mask[:,:,None])+color*mask[:,:,None],0,255).astype('uint8')
 Image.fromarray(out).save(path,quality=95,subsampling=0,optimize=True)
 print(team,'glove pixels',int((mask>.5).sum()))
# Update the asset's own embedded team-A color too, without changing any
# animation/bind/geometry buffer bytes. Repack the affected image buffer view.
image=next(x for x in j['images'] if 'basecolor' in x['name'])
vi=image['bufferView'];view=j['bufferViews'][vi];oldoff=view.get('byteOffset',0);oldlen=view['byteLength']
new=(A/f'ranger_{sex}_a.jpg').read_bytes();oldend=(oldoff+oldlen+3)//4*4
replacement=bytearray(new);replacement.extend(b'\0'*((-len(replacement))%4));delta=len(replacement)-(oldend-oldoff)
newbuf=buf[:oldoff]+replacement+buf[oldend:]
view['byteLength']=len(new)
for index,v in enumerate(j['bufferViews']):
 if index!=vi and v.get('byteOffset',0)>=oldend:v['byteOffset']=v.get('byteOffset',0)+delta
j['buffers'][0]['byteLength']=len(newbuf)
chunk=json.dumps(j,separators=(',',':')).encode();chunk+=b' '*((-len(chunk))%4)
p.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(newbuf))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(newbuf),0x004e4942)+newbuf)
