"""Unity-only PBR improvements for the original Copper Crossing scene.
Keep source world geometry, gameplay collision, human assets and Godot fallback intact.
The new textures are authored color remaps and a baked normal blend from the
project's credited/original existing materials; no third-party art is downloaded.
"""
import json,sys,shutil,struct,zlib,math,random
from pathlib import Path
root=Path(sys.argv[1]).resolve()
transfer=root/'unity/Assets/Transfer'
source=root/'assets'
art=source/'unity-art'

def load(p): return json.loads(p.read_text(encoding='utf-8'))
def save(p,j): p.write_text(json.dumps(j,separators=(',',':')),encoding='utf-8')
def texture(j,p,filepath,name):
    out=p.parent/(p.stem+'_textures')/name
    if filepath.resolve()!=out.resolve(): shutil.copyfile(filepath,out)
    j.setdefault('images',[]).append({'uri':f'{p.stem}_textures/{name}'})
    j.setdefault('samplers',[{'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497}])
    j.setdefault('textures',[]).append({'source':len(j['images'])-1,'sampler':0})
    return len(j['textures'])-1

def material(j,name): return next(m for m in j['materials'] if m.get('name')==name)
def base_path(j,p,m):
    idx=m['pbrMetallicRoughness']['baseColorTexture']['index']
    return p.parent/j['images'][j['textures'][idx]['source']]['uri']

p=transfer/'CopperCrossingWorld.gltf';j=load(p)
g=material(j,'CopperCrossingGround')
normal=texture(j,p,art/'ground_normal.jpg','ground_detail_normal.jpg')
g['normalTexture']={'index':normal,'scale':.78}
g['pbrMetallicRoughness']['roughnessFactor']=.88
# Existing exact-world light map: red holds contact shading and green the
# directional shadow. The glTF AO slot reads red only, so the real-time
# directional shadow is not applied twice. No additional vertices or draw calls.
contact=texture(j,p,source/'frontier_ground_light.png','ground_contact_linear.png')
g['occlusionTexture']={'index':contact,'strength':1.0}
# Bind the painted plank relief to all of the original near-field teal boards.
# The image is baked from original albedo; no imported geometry changes.
planks=texture(j,p,art/'teal_planks_normal.jpg','painted_planks_normal.jpg')
painted=[]
for m in j['materials']:
    name=m.get('name','')
    if name=='teal' or (name.startswith('teal') and name[4:].isdigit()):
        m['normalTexture']={'index':planks,'scale':.72}
        pbr=m['pbrMetallicRoughness'];pbr['roughnessFactor']=.91
        pbr['baseColorFactor']=[.86,.94,.96,1.]
        painted.append(name)
assert painted, 'Missing near-field painted board materials'
print('UNITY_SCENE_SURFACE_DEPTH_PASS',len(painted),'contact=red_only')
for name in ['glass','glass2','glass3']:
    m=material(j,name)
    # Godot emits a sub-one emissive-strength extension; some import paths
    # clamp it to one, resulting in flat white glass. Use the actual warm
    # colored glazing texture for emission and a bounded RGB factor.
    m['emissiveTexture']={'index':m['pbrMetallicRoughness']['baseColorTexture']['index']}
    m['emissiveFactor']=[.90,.57,.29]
    m.get('extensions',{}).pop('KHR_materials_emissive_strength',None)
    if not m.get('extensions'):m.pop('extensions',None)
    m['pbrMetallicRoughness']['roughnessFactor']=.55
for name in ['light','light2','light3']:
    m=material(j,name);m['emissiveFactor']=[1.,.51,.13]
    m['extensions']['KHR_materials_emissive_strength']['emissiveStrength']=1.5
# Near-field trim and canvas get neutral worn fabric/paint values, not the
# same orange-brown value as the wooden structural pieces.
trim_index=texture(j,p,art/'weathered_trim_color.jpg','weathered_trim_color.jpg')
for name in ['trim','trim2','trim3','trim4','trim5','trim6']:
    m=material(j,name);pbr=m['pbrMetallicRoughness']
    # Preserve the original texture coordinate selection and separate AO.
    pbr['baseColorTexture']['index']=trim_index
    pbr['baseColorFactor']=[.95,.97,1.,1.]
    pbr['roughnessFactor']=.89
for name in ['canvas','canvas2']:
    m=material(j,name);m['pbrMetallicRoughness']['baseColorFactor']=[1.,.98,.94,1.]
    m['pbrMetallicRoughness']['roughnessFactor']=.93
save(p,j)

# Original fictional decorative prop surfaces only. Keep every generated vertex,
# index, mesh, UV, animation and silhouette unchanged. A tiny packed material
# texture gives the painted, ceramic and brushed surfaces distinct responses
# without relying on a glossy uniform material. PNG is generated with stdlib.
def finish_map(path,roughness,metallic,seed,brushed=False):
    size=128;rng=random.Random(seed)
    scan=[]
    noise=[rng.uniform(-1,1) for _ in range(size)]
    for y in range(size):
        row=bytearray([0])
        for x in range(size):
            coarse=math.sin(x*.17+y*.09)+.55*math.sin(y*.35-x*.07)
            grain= rng.uniform(-1,1)*.040
            if brushed: grain+=noise[y]*.034
            wear=max(0,math.sin(x*.55+y*.76)-.94)*.90
            r=max(.25,min(.95,roughness+coarse*.032+grain-wear*.23))
            m=max(0,min(1,metallic+coarse*.016+grain*.25+wear*.08))
            row.extend((255,round(r*255),round(m*255)))
        scan.append(row)
    def chunk(t,data):
        return struct.pack('>I',len(data))+t+data+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',size,size,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(scan),9))+chunk(b'IEND',b''))

finish={
    'Copper-orange field enamel':('copper_color.jpg',.57,.14,'visual_copper_n.jpg',.64,[.84,.92,.97,1.]),
    'Ivory weathered ceramic':('ivory_color.jpg',.61,.12,'visual_ivory_n.jpg',.62,[.93,.95,.98,1.]),
    'Graphite forged ceramic':(None,.60,.21,'visual_graphite_n.jpg',.53,[1.04,1.04,1.04,1.]),
    'Exposed brushed edge metal':(None,.44,.69,'visual_edge_n.jpg',.48,None),
    'Dark rubberized shell':(None,.86,.025,'visual_weave_n.jpg',.36,None),
}
props=sorted((transfer/'FictionalProps').glob('emitter_*.gltf'))
assert len(props)==5
for p in props:
    j=load(p)
    before=json.dumps([j[k] for k in ('meshes','accessors','bufferViews','buffers','nodes')],sort_keys=True)
    made=0
    for m in j['materials']:
        name=m.get('name','')
        if name.startswith('Premium atlas '):
            # One compact atlas for distance. No per-material normal textures.
            new,rough,metal,detail,scale,factor=None,.74,.06,None,0,None
        elif name in finish:
            new,rough,metal,detail,scale,factor=finish[name]
        else:
            continue
        pbr=m['pbrMetallicRoughness']
        if new: shutil.copyfile(art/new,base_path(j,p,m))
        if factor:
            # glTF factors are clamped to valid [0,1] range.
            pbr['baseColorFactor']=[min(1,x) for x in factor]
        key='surface_%02d'%made
        path=p.parent/(p.stem+'_textures')/(key+'_linear.png')
        finish_map(path,rough,metal,127+made,name=='Exposed brushed edge metal')
        t=texture(j,p,path,path.name)
        pbr['metallicRoughnessTexture']={'index':t}
        pbr['metallicFactor']=1.
        pbr['roughnessFactor']=1.
        if detail:
            t=texture(j,p,source/detail,detail.replace('_n.jpg','_normal.jpg'))
            m['normalTexture']={'index':t,'scale':scale}
        made+=1
    assert made==(1 if p.stem.endswith('_lod') else 5),(p.name,made)
    assert before==json.dumps([j[k] for k in ('meshes','accessors','bufferViews','buffers','nodes')],sort_keys=True)
    save(p,j)
print('UNITY_DECORATIVE_FINISH_PASS 5 variants geometry_unchanged=true')
p=transfer/'FictionalProps/view_arms_v3_ao.gltf';j=load(p)
from forearm_textile import bake
before=json.dumps([j[k] for k in ('meshes','accessors','bufferViews','buffers','nodes')],sort_keys=True)
folder=p.parent/(p.stem+'_textures')
folder.mkdir(exist_ok=True)
bake(folder/'forearm_textile_color.png',folder/'forearm_textile_normal.png')
albedo=texture(j,p,folder/'forearm_textile_color.png','forearm_textile_color.png')
relief=texture(j,p,folder/'forearm_textile_normal.png','forearm_textile_normal.png')
# The real source mesh already has separate glove, sleeve and cuff surfaces.
# Use original subdued slate/charcoal/cognac textile colors, distinct from
# the shiny field finish. All six existing material primitives share one atlas.
for name,factor,roughness,detail in [
    ('Slate ripstop',[.104,.175,.192,1],.86,.85),
    ('Graphite glove',[.077,.071,.066,1],.91,.54),
    ('Cuff webbing',[.091,.134,.142,1],.83,.77),
]:
    m=material(j,name);pbr=m['pbrMetallicRoughness']
    pbr['baseColorTexture']={'index':albedo}
    pbr['baseColorFactor']=factor;pbr['roughnessFactor']=roughness
    m['normalTexture']={'index':relief,'scale':detail}
assert before==json.dumps([j[k] for k in ('meshes','accessors','bufferViews','buffers','nodes')],sort_keys=True)
save(p,j)
print('UNITY_FOREARM_TEXTILE_PASS 3 materials geometry_unchanged=true')
for sex in 'mf':
    p=transfer/'Characters'/f'ranger_{sex}.gltf';j=load(p)
    base=base_path(j,p,j['materials'][0])
    shutil.copyfile(base,transfer/'Characters'/f'ranger_{sex}_a.jpg')
print('UNITY_CHARACTER_TEXTURE_PASS 2')
print('UNITY_VISUAL_POLISH_PASS ground_normal, warm_glass, warm_lanterns, authored_foreground_materials')

# Flatten the validated original map graph for Unity JsonUtility.
layout=load(transfer/'CopperCrossingMetadata.json')
def points(key):
    return [dict(x=-v[0],y=v[1],z=v[2]) for v in layout[key]]
# The original export has one isolated node (142, behind saloon collision).
# Never let nearest-waypoint search select an unreachable node. Keep the 244
# connected nodes and all 878 valid edges; remap rather than adding fake links.
original=points('navigation_nodes');neighbors=[set() for _ in original]
for a,b in layout['navigation_edges']:neighbors[a].add(b);neighbors[b].add(a)
active=[i for i,n in enumerate(neighbors) if n];remap={old:new for new,old in enumerate(active)}
assert len(original)==245 and len(active)==244 and len(layout['navigation_edges'])==878
match=dict(nodes=[original[i] for i in active],covers=points('cover_anchors'),spawnBlue=points('spawn_blue'),spawnOrange=points('spawn_orange'),edges=[remap[x] for e in layout['navigation_edges'] for x in e])
assert len(match['nodes'])==244 and len(match['edges'])==1756 and len(match['covers'])==133
assert len(match['spawnBlue'])==len(match['spawnOrange'])==4
save(transfer/'MatchLayout.json',match)
shutil.copyfile(source/'hud-bold-italic.ttf',transfer/'FrontierHud.ttf')
print('UNITY_MATCH_LAYOUT_PASS',len(match['nodes']),len(match['edges'])//2,len(match['covers']))
