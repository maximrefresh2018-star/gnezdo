"""Original cosmetic micro-normal maps derived only from project-authored pigment.
No geometry or functional object data is generated; this is surface artwork.
"""
from pathlib import Path
import struct,json,io
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
A=Path(__file__).resolve().parents[1]/'assets'
def material_image(file,substr):
 b=(A/file).read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);data=b[28+n:]
 mat=next(m for m in j['materials'] if substr in m['name'].lower())
 ti=mat['pbrMetallicRoughness']['baseColorTexture']['index'];im=j['images'][j['textures'][ti]['source']];v=j['bufferViews'][im['bufferView']]
 return np.asarray(Image.open(io.BytesIO(data[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']])).convert('L').resize((512,512)),dtype=np.float32)/255
def normal(h,name,scale):
 dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*scale
 dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*scale
 n=np.stack((-dx,dy,np.ones_like(dx)),axis=-1);n=n/np.linalg.norm(n,axis=-1,keepdims=True)
 Image.fromarray(np.uint8(np.clip((n*.5+.5)*255,0,255))).save(A/name,quality=92,subsampling=0)
for label,needle in [('ivory','ivory weathered'),('copper','copper-orange'),('graphite','graphite forged'),('edge','exposed brushed')]:
 gray=material_image('emitter_carbine_v3_ao.glb',needle)
 high=gaussian_filter(gray,.75,mode='wrap')-gaussian_filter(gray,3.6,mode='wrap')
 normal(high,'visual_'+label+'_n.jpg',5.0)
rng=np.random.default_rng(744)
y,x=np.indices((512,512));h=.014*np.sin(x*2.8)**5+.011*np.sin(y*2.6)**5+.007*gaussian_filter(rng.normal(0,1,(512,512)),.6,mode='wrap')
normal(h,'visual_weave_n.jpg',8.5)
