"""Limit the original baked local contact shading to a soft mobile-safe range.
Only an embedded grayscale decorative texture is changed, no geometry.
"""
from pathlib import Path
import json,struct,io,sys
import numpy as np
from PIL import Image,ImageFilter
def soften(path):
    path=Path(path);b=path.read_bytes();jl=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+jl]);off=20+jl;bl=struct.unpack_from('<I',b,off)[0];bin=bytearray(b[off+8:off+8+bl])
    img=next(x for x in j['images'] if x.get('name')=='local_ambient_occlusion')
    view=j['bufferViews'][img['bufferView']];pos=view.get('byteOffset',0);old=view['byteLength']
    # bake_premium_occlusion appends the image last; avoid accumulating stale bytes.
    assert pos+old>=len(bin)-3
    gray=Image.open(io.BytesIO(bin[pos:pos+old])).convert('L')
    v=np.asarray(gray,dtype=np.float32)/255
    # Deep black UV gutters should not become ink outlines at mobile mip levels.
    v=.52+.48*v
    out=Image.fromarray(np.uint8(np.clip(v*255,0,255))).filter(ImageFilter.GaussianBlur(radius=.35))
    buf=io.BytesIO();out.save(buf,format='JPEG',quality=92,optimize=True)
    data=buf.getvalue();bin=bin[:pos];bin.extend(data)
    while len(bin)%4:bin.append(0)
    view['byteLength']=len(data);j['buffers'][0]['byteLength']=len(bin)
    for m in j['materials']:
        if 'occlusionTexture' in m:m['occlusionTexture']['strength']=.80
    chunk=json.dumps(j,separators=(',',':')).encode();chunk+=b' '*((-len(chunk))%4)
    path.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(bin))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(bin),0x004e4942)+bin)
    print('SOFT_AO',path.name,len(data))
if __name__=='__main__':
    for x in sys.argv[1:]:soften(x)
