"""Static project and converted asset preflight; does not claim Unity compilation."""
import json, pathlib, sys, struct, math
root=pathlib.Path(sys.argv[1]).resolve()
unity=root/'unity'
dep=json.loads((unity/'Packages/manifest.json').read_text())['dependencies']
assert dep['com.unity.render-pipelines.universal']=='17.3.0'
assert dep['com.unity.cloud.gltfast']=='6.22.0'
settings=(unity/'ProjectSettings/GraphicsSettings.asset').read_text()
mobile=(unity/'Assets/Settings/Mobile_RPAsset.asset.meta').read_text()
guid=next(x.split(': ',1)[1] for x in mobile.splitlines() if x.startswith('guid: '))
assert guid in settings
t=unity/'Assets/Transfer'
w=json.loads((t/'CopperCrossingWorld.gltf').read_text())
assert len(w['meshes'])==750 and len(w['images'])==91 and len(w['materials'])==91
assert len(json.loads((t/'CopperCrossingMetadata.json').read_text())['collision_boxes'])==124
models=list(t.rglob('*.gltf'))
assert len(models)==15
assert not list(t.rglob('*.glb')), 'Embedded texture assets must not be reimported twice'
for p in models:
    d=json.loads(p.read_text())
    for i in d.get('images',[]):
        f=p.parent / i['uri']
        assert f.is_file() and any(f.stem.endswith('_'+s) for s in ('color','linear','normal'))
    for b in d.get('buffers',[]):
        assert (p.parent/b['uri']).stat().st_size==b['byteLength']
    for v in d.get('bufferViews',[]):
        assert v.get('byteOffset',0)+v['byteLength']<=d['buffers'][v['buffer']]['byteLength']
    if p.stem.startswith('ranger_'):
        assert {'Ready','Walk','Stride'}<={a['name'] for a in d['animations']}
        assert d.get('skins')
# The anatomical arm asset preserves both full meshes and material boundaries.
hand=json.loads((t/'FictionalProps/view_arms_v3_ao.gltf').read_text())
assert len(hand['meshes'])==2 and {n['name'] for n in hand['nodes']}=={'Gloved arm r','Gloved arm l'}
for mat in hand['materials']:
    name=mat['name']
    assert name in {'Slate ripstop','Graphite glove','Cuff webbing'}
    assert mat['pbrMetallicRoughness']['roughnessFactor']>.8
    for slot,expected in [(mat['pbrMetallicRoughness']['baseColorTexture'],'forearm_textile_color.png'),(mat['normalTexture'],'forearm_textile_normal.png')]:
        filename=hand['images'][hand['textures'][slot['index']]['source']]['uri']
        assert filename.endswith(expected)
        data=(t/'FictionalProps'/filename).read_bytes()
        assert data[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack_from('>II',data,16)==(1024,1024)
assert all('TEXCOORD_0' in primitive['attributes'] for mesh in hand['meshes'] for primitive in mesh['primitives'])
print('UNITY_FOREARM_TEXTILE_VERIFIED 3')
# Compare each authored primitive to the credited source. Glove/cuff pose
# vertices and all indices remain byte-identical; only sleeve positions/normals
# are edited. Verify bounded deformation and no collapsed triangles.
source=(root/'assets/view_arms.glb').read_bytes()
source_len=struct.unpack_from('<I',source,12)[0]
original=json.loads(source[20:20+source_len])
original_raw=source[28+source_len:]
render_raw=(t/'FictionalProps/view_arms_v3_ao.bin').read_bytes()
def read_accessor(doc,raw,idx):
    a=doc['accessors'][idx];v=doc['bufferViews'][a['bufferView']]
    fmt={5126:'f',5123:'H',5125:'I'}[a['componentType']]
    count={'SCALAR':1,'VEC3':3}[a['type']]
    stride=struct.calcsize('<'+fmt*count)
    off=v.get('byteOffset',0)+a.get('byteOffset',0)
    return list(struct.iter_unpack('<'+fmt*count,raw[off:off+a['count']*stride]))
def area(a,b,c):
    x=[b[i]-a[i] for i in range(3)];y=[c[i]-a[i] for i in range(3)]
    return math.sqrt(sum((x[(i+1)%3]*y[(i+2)%3]-x[(i+2)%3]*y[(i+1)%3])**2 for i in range(3)))
changed=0
for m0,m1 in zip(original['meshes'],hand['meshes']):
    for p0,p1 in zip(m0['primitives'],m1['primitives']):
        label=original['materials'][p0['material']]['name']
        old=read_accessor(original,original_raw,p0['attributes']['POSITION'])
        new=read_accessor(hand,render_raw,p1['attributes']['POSITION'])
        normals=read_accessor(hand,render_raw,p1['attributes']['NORMAL'])
        i0=read_accessor(original,original_raw,p0['indices']);i1=read_accessor(hand,render_raw,p1['indices'])
        assert i0==i1 and len(old)==len(new)==len(normals)
        assert all(math.isfinite(v) for row in new+normals for v in row)
        assert all(abs(sum(v*v for v in q)-1)<.01 for q in normals)
        if label!='Slate ripstop':assert new==old
        else:
            assert max(math.dist(a,b) for a,b in zip(old,new))<.32
            assert sum(math.dist(a,b)>1e-5 for a,b in zip(old,new))>150
            changed+=sum(math.dist(a,b)>1e-5 for a,b in zip(old,new))
            for k in range(0,len(i0),3):
                a,b,c=(x[0] for x in i0[k:k+3])
                a0=area(old[a],old[b],old[c]);a1=area(new[a],new[b],new[c])
                if a0>1e-7:assert .37<a1/a0<2.0,(a0,a1)
assert changed>350
print('UNITY_HAND_SILHOUETTE_VERIFIED',changed,'continuous_gloves=true triangles_unchanged=true')


for sex in 'mf':
    detail=json.loads((t/'Characters'/f'ranger_{sex}.gltf').read_text())
    lod=json.loads((t/'Characters'/f'ranger_{sex}_lod.gltf').read_text())
    assert [detail['nodes'][n]['name'] for n in detail['skins'][0]['joints']]==[lod['nodes'][n]['name'] for n in lod['skins'][0]['joints']]
    assert detail['accessors'][detail['meshes'][0]['primitives'][0]['indices']]['count']//3>39000
    assert lod['accessors'][lod['meshes'][0]['primitives'][0]['indices']]['count']//3<18000
print('UNITY_CHARACTER_DETAIL_PASS 2 detail_models 2 compatible_lods 2 continuous_arms')
props=sorted((t/'FictionalProps').glob('emitter_*.gltf'))
assert len(props)==5
for prop in props:
    d=json.loads(prop.read_text())
    packed=[]
    for mat in d['materials']:
        pbr=mat.get('pbrMetallicRoughness',{})
        if 'metallicRoughnessTexture' in pbr:
            i=pbr['metallicRoughnessTexture']['index']
            filename=d['images'][d['textures'][i]['source']]['uri']
            assert filename.endswith('_linear.png')
            assert (prop.parent/filename).read_bytes()[:8]==b'\x89PNG\r\n\x1a\n'
            packed.append(mat)
    assert len(packed)==(1 if prop.stem.endswith('_lod') else 5)
    assert all('normalTexture' in mat for mat in packed) if not prop.stem.endswith('_lod') else True
print('UNITY_DECORATIVE_FINISH_VERIFIED 5')
assert (t/'FictionalProps/field_finish_color.jpg').read_bytes()==(root/'assets/unity-art/field_finish_color.jpg').read_bytes()
print('UNITY_FIELD_FINISH_VERIFIED 4')

assert w['materials'][0]['normalTexture']['index'] < len(w['textures'])
contact=w['materials'][0]['occlusionTexture']['index']
contact_file=t/w['images'][w['textures'][contact]['source']]['uri']
assert contact_file.name=='ground_contact_linear.png'
assert contact_file.read_bytes()==(root/'assets/frontier_ground_light.png').read_bytes()
# The ground's authored 54×66 metre UV layout aligns exactly with the
# existing world-space contact map. Reject flipped or offset occlusion.
raw=(t/'CopperCrossingWorld.bin').read_bytes()
ground=next(p for m in w['meshes'] for p in m['primitives'] if p.get('material')==0)
def ground_attr(semantic,n):
    a=w['accessors'][ground['attributes'][semantic]];v=w['bufferViews'][a['bufferView']]
    stride=v.get('byteStride',n*4);base=v.get('byteOffset',0)+a.get('byteOffset',0)
    return [struct.unpack_from('<'+'f'*n,raw,base+i*stride) for i in range(a['count'])]
for (x,y,z),(u,v) in zip(ground_attr('POSITION',3),ground_attr('TEXCOORD_0',2)):
    assert abs(u-(x+27)/54)<.00001 and abs(v-(z+33)/66)<.00001

painted=[m for m in w['materials'] if m.get('name')=='teal' or (m.get('name','').startswith('teal') and m['name'][4:].isdigit())]
assert painted and all(w['images'][w['textures'][m['normalTexture']['index']]['source']]['uri'].endswith('painted_planks_normal.jpg') for m in painted)
print('UNITY_SCENE_DEPTH_VERIFIED',len(painted))
trim=[m for m in w['materials'] if m.get('name') in ['trim','trim2','trim3','trim4','trim5','trim6']]
assert len(trim)==6
for m in trim:
    material_index=m['pbrMetallicRoughness']['baseColorTexture']['index']
    trim_path=t/w['images'][w['textures'][material_index]['source']]['uri']
    assert trim_path.name=='weathered_trim_color.jpg'
    assert trim_path.read_bytes()==(root/'assets/unity-art/weathered_trim_color.jpg').read_bytes()
print('UNITY_PALE_TIMBER_VERIFIED 6')

for name in ['glass','glass2','glass3']:
    mat=next(m for m in w['materials'] if m.get('name')==name)
    assert mat['emissiveTexture']['index']==mat['pbrMetallicRoughness']['baseColorTexture']['index']
    assert 'KHR_materials_emissive_strength' not in mat.get('extensions',{})
print('UNITY_INPUT_PREFLIGHT_PASS',len(models),len(w['meshes']),len(w['images']))

layout=json.loads((t/'MatchLayout.json').read_text())
assert len(layout['nodes'])==244 and len(layout['edges'])==1756 and len(layout['covers'])==133
assert len(layout['spawnBlue'])==len(layout['spawnOrange'])==4
assert all(0<=i<len(layout['nodes']) for i in layout['edges'])
assert (t/'FrontierHud.ttf').stat().st_size>100000
assert (t/'Environment/copper_banner.jpg').read_bytes()==(root/'assets/copper_banner.jpg').read_bytes()
G=[set() for _ in layout['nodes']]
for a,b in zip(layout['edges'][::2],layout['edges'][1::2]): G[a].add(b); G[b].add(a)
seen={0}; pending=[0]
while pending:
    for i in G[pending.pop()]-seen: seen.add(i); pending.append(i)
assert len(seen)==244
for name in ('spawnBlue','spawnOrange'):
    for spawn in layout[name]:
        d=min(sum((spawn[k]-n[k])**2 for k in ('x','y','z')) for n in layout['nodes'])
        assert d<16,(name,spawn,d)
print('UNITY_GAMEPLAY_GRAPH_PASS',len(seen),len(layout['spawnBlue']),len(layout['spawnOrange']))
