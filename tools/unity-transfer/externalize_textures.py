"""Lossless GLB-to-glTF conversion for native Unity texture import.

GLTFast's embedded textures otherwise decode as uncompressed RGBA. Source images
are preserved byte-for-byte, with color/linear classification from the material
slots. No mesh/animation/accessor changes other than buffer offsets.
"""
import collections
import json
import pathlib
import struct
import sys

def externalize(path):
    data=path.read_bytes()
    magic,version,length=struct.unpack_from('<4sII',data)
    assert (magic,version,length)==(b'glTF',2,len(data)),path
    n,kind=struct.unpack_from('<I4s',data,12)
    assert kind==b'JSON'
    doc=json.loads(data[20:20+n])
    nbin,kind=struct.unpack_from('<I4s',data,20+n)
    assert kind==b'BIN\x00'
    raw=data[28+n:28+n+nbin]
    assert len(doc['buffers'])==1 and doc['buffers'][0]['byteLength']<=len(raw)
    images=doc.get('images',[])
    views=doc['bufferViews']
    usage=collections.defaultdict(set)
    def mark(info,kind):
        if info is not None:
            usage[doc['textures'][info['index']]['source']].add(kind)
    for m in doc.get('materials',[]):
        pbr=m.get('pbrMetallicRoughness',{})
        mark(pbr.get('baseColorTexture'),'color')
        mark(pbr.get('metallicRoughnessTexture'),'linear')
        mark(m.get('normalTexture'),'normal')
        mark(m.get('occlusionTexture'),'linear')
        mark(m.get('emissiveTexture'),'color')
    image_dir=path.with_name(path.stem+'_textures')
    image_dir.mkdir(exist_ok=True)
    unused=set()
    for i,img in enumerate(images):
        assert len(usage[i])<=1,(path,i,usage[i])
        if 'bufferView' not in img:
            raise ValueError(f'Unexpected non-embedded image {path}:{i}')
        index=img.pop('bufferView')
        unused.add(index)
        b=views[index]
        o=b.get('byteOffset',0)
        blob=raw[o:o+b['byteLength']]
        mime=img.pop('mimeType')
        ext={'image/png':'.png','image/jpeg':'.jpg'}[mime]
        assert blob.startswith(b'\x89PNG\r\n\x1a\n' if ext=='.png' else b'\xff\xd8')
        category=next(iter(usage[i]),'color')
        target=image_dir/f'{i:03d}_{category}{ext}'
        target.write_bytes(blob)
        assert target.read_bytes()==blob
        img['uri']=f'{image_dir.name}/{target.name}'
    out=bytearray()
    remap={}
    kept=[]
    for i,b in enumerate(views):
        if i in unused: continue
        while len(out)%4: out.append(0)
        old=b.get('byteOffset',0)
        new=dict(b,byteOffset=len(out))
        out.extend(raw[old:old+b['byteLength']])
        remap[i]=len(kept)
        kept.append(new)
    def fix(obj):
        if isinstance(obj,dict):
            for k,v in obj.items():
                if k=='bufferView':
                    if v not in remap: raise ValueError(f'Unexpected image buffer used by geometry: {path}:{v}')
                    obj[k]=remap[v]
                else: fix(v)
        elif isinstance(obj,list):
            for value in obj: fix(value)
    doc['bufferViews']=kept
    fix(doc)
    bin_path=path.with_suffix('.bin')
    target=path.with_suffix('.gltf')
    bin_path.write_bytes(out)
    doc['buffers'][0].update(uri=bin_path.name,byteLength=len(out))
    target.write_text(json.dumps(doc,separators=(',',':')),encoding='utf-8')
    checked=json.loads(target.read_text())
    for i,b in enumerate(checked['bufferViews']):
        assert b['byteOffset']+b['byteLength'] <= len(out)
    assert all((target.parent / im['uri']).is_file() for im in checked.get('images',[]))
    path.unlink()  # only generated Transfer copies, never the source assets
    print('TEXTURES_EXTERNALIZED',target.name,len(images),len(out),dict(collections.Counter(next(iter(v),'color') for v in usage.values())))

if __name__=='__main__':
    root=pathlib.Path(sys.argv[1]).resolve()
    assert root.name=='Transfer','Use only generated Unity Assets/Transfer'
    paths=sorted(root.rglob('*.glb'))
    assert len(paths)>=10
    for p in paths: externalize(p)
    assert (root/'CopperCrossingWorld.gltf').exists()
    print('UNITY_TEXTURE_TRANSFER_PASS',len(paths))
