"""Unity-only PBR improvements for the original Copper Crossing scene.
Keep source world geometry, gameplay collision, human assets and Godot fallback intact.
The new textures are authored color remaps and a baked normal blend from the
project's credited/original existing materials; no third-party art is downloaded.
"""
import json,sys,shutil
from pathlib import Path
root=Path(sys.argv[1]).resolve()
transfer=root/'unity/Assets/Transfer'
source=root/'assets'
art=source/'unity-art'

def load(p): return json.loads(p.read_text(encoding='utf-8'))
def save(p,j): p.write_text(json.dumps(j,separators=(',',':')),encoding='utf-8')
def texture(j,p,filepath,name):
    out=p.parent/(p.stem+'_textures')/name
    shutil.copyfile(filepath,out)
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
g['pbrMetallicRoughness']['roughnessFactor']=.85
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
for name in ['trim','trim2','trim3','trim4','trim5','trim6']:
    m=material(j,name);m['pbrMetallicRoughness']['baseColorFactor']=[.94,.89,.82,1.]
for name in ['canvas','canvas2']:
    m=material(j,name);m['pbrMetallicRoughness']['baseColorFactor']=[.98,.93,.87,1.]
    m['pbrMetallicRoughness']['roughnessFactor']=.93
save(p,j)

p=transfer/'FictionalProps/emitter_carbine_v3_ao.gltf';j=load(p)
for name,new,roughness,detail,scale in [
    ('Copper-orange field enamel','copper_color.jpg',.52,'visual_copper_n.jpg',.54),
    ('Ivory weathered ceramic','ivory_color.jpg',.57,'visual_ivory_n.jpg',.52),
    ('Graphite forged ceramic',None,.61,'visual_graphite_n.jpg',.42),
    ('Exposed brushed edge metal',None,.43,'visual_edge_n.jpg',.38),
]:
    m=material(j,name)
    if new:shutil.copyfile(art/new,base_path(j,p,m))
    m['pbrMetallicRoughness']['roughnessFactor']=roughness
    t=texture(j,p,source/detail,detail.replace('_n.jpg','_normal.jpg'))
    m['normalTexture']={'index':t,'scale':scale}
save(p,j)
p=transfer/'FictionalProps/view_arms_v3_ao.gltf';j=load(p)
t=texture(j,p,source/'visual_weave_n.jpg','weave_normal.jpg')
for name in ['Slate ripstop','Graphite glove']:
    m=material(j,name);m['normalTexture']={'index':t,'scale':.44}
save(p,j)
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
