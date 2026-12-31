"""Reusable foreground fabric material pass; works on a fresh transfer copy."""
import json,shutil,sys
from pathlib import Path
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


def polish_arm(transfer):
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
        ('Slate ripstop',[.064,.108,.122,1],.86,.85),
        ('Graphite glove',[.077,.071,.066,1],.91,.54),
        ('Cuff webbing',[.028,.050,.060,1],.83,.77),
    ]:
        m=material(j,name);pbr=m['pbrMetallicRoughness']
        pbr['baseColorTexture']={'index':albedo}
        pbr['baseColorFactor']=factor;pbr['roughnessFactor']=roughness
        m['normalTexture']={'index':relief,'scale':detail}
    assert before==json.dumps([j[k] for k in ('meshes','accessors','bufferViews','buffers','nodes')],sort_keys=True)
    save(p,j)
    print('UNITY_FOREARM_TEXTILE_PASS 3 materials geometry_unchanged=true')

if __name__=='__main__':
    polish_arm(Path(sys.argv[1]).resolve())
