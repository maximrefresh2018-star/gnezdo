"""Normalize generated Blender UV layers for Godot's two texture coordinate sets.
Only original decorative project GLB files are processed. No geometry changes.
"""
from pathlib import Path
import json,struct,sys
def remap(path,ao):
    path=Path(path);data=path.read_bytes()
    jlen,jtyp=struct.unpack_from('<II',data,12);doc=json.loads(data[20:20+jlen])
    off=20+jlen;blen,btyp=struct.unpack_from('<II',data,off);binary=data[off+8:off+8+blen]
    for m in doc['meshes']:
        for p in m['primitives']:
            a=p['attributes']
            uv=sorted([k for k in a if k.startswith('TEXCOORD_')],key=lambda k:int(k.split('_')[-1]))
            assert uv
            last=a[uv[-1]] # generated layout is appended after original layers
            if ao:
                assert len(uv)>=2
                a['TEXCOORD_1']=last
                for k in uv[2:]:a.pop(k,None)
            else:
                a['TEXCOORD_0']=last
                for k in uv[1:]:a.pop(k,None)
    if ao:
        for m in doc['materials']:
            assert m.get('pbrMetallicRoughness',{}).get('baseColorTexture',{}).get('texCoord',0)==0
            assert m.get('normalTexture',{}).get('texCoord',0)==0
            m['occlusionTexture']['texCoord']=1
    else:
        for m in doc['materials']:m['pbrMetallicRoughness']['baseColorTexture']['texCoord']=0
    chunk=json.dumps(doc,separators=(',',':')).encode();chunk+=b' '*((-len(chunk))%4)
    path.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(binary))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(binary),0x004e4942)+binary)
    print('BAKED_UV_OK',path.name,'ao' if ao else 'atlas')
if __name__=='__main__':
    mode=sys.argv[1]
    for f in sys.argv[2:]:remap(f,mode=='ao')
