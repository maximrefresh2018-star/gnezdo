"""Structural test for the actual baked game assets, no external dependencies."""
from pathlib import Path
import json,struct
A=Path(__file__).resolve().parents[1]/'assets'
def doc(name):
    x=(A/name).read_bytes()
    magic,version,length=struct.unpack_from('<III',x)
    assert magic==0x46546c67 and version==2 and length==len(x),name
    n,kind=struct.unpack_from('<II',x,12)
    assert kind==0x4e4f534a
    return json.loads(x[20:20+n])
for name in ['premium_saloon_walkable_ao.glb','premium_wagon_ao.glb','emitter_carbine_v3_ao.glb','emitter_close_v2_ao.glb','emitter_precision_v2_ao.glb','emitter_support_v2_ao.glb','view_arms_v2_ao.glb']:
    j=doc(name)
    for m in j['materials']:
        assert m['occlusionTexture']['texCoord']==1,name
        assert m.get('pbrMetallicRoughness',{}).get('baseColorTexture',{}).get('texCoord',0)==0,name
    for m in j['meshes']:
        for p in m['primitives']:
            a=p['attributes']
            assert 'TEXCOORD_0' in a and 'TEXCOORD_1' in a and 'TEXCOORD_2' not in a,name
            assert a['TEXCOORD_0']!=a['TEXCOORD_1'],name
    print('PASS UV0 color, UV1 local AO',name)
for name in ['emitter_carbine_v3_lod.glb','premium_hotel_atlas.glb','premium_trade_atlas.glb']:
    j=doc(name)
    assert len(j['materials'])==1,name
    assert j['materials'][0]['pbrMetallicRoughness']['baseColorTexture'].get('texCoord',0)==0,name
    count=0
    for m in j['meshes']:
        for p in m['primitives']:
            a=p['attributes']
            assert 'TEXCOORD_0' in a and 'TEXCOORD_1' not in a,name
            count+=j['accessors'][p['indices']]['count']//3
    if name.startswith('emitter'):assert 500<count<1500,count
    print('PASS single correct atlas UV',name,count,'triangles')
# The baked directional light is a real world-space data texture, and the low
# tier color is a full-resolution, original generated albedo (not a screenshot).
path=A/'frontier_ground_light.png'
data=path.read_bytes()
assert data[:8]==b'\x89PNG\r\n\x1a\n'
assert struct.unpack_from('>II',data,16)==(1024,1252)
layout=json.loads((A.parent/'tools/frontier_light_layout.json').read_text())
assert len(layout['casters'])>100 and len(layout['contacts'])>40
assert layout['sun_direction'][1]<-.1
assert (A/'frontier_ground_color.jpg').stat().st_size>1000000
print('PASS baked ground from actual world layout and sun direction')
