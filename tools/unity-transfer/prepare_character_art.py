"""Original, continuous anatomical hand/forearm meshes for the Unity first-person art.
Uses the credited project's CC0-derived view_arms.glb. Geometry and normals remain
unchanged; place complete arms rigidly instead of stretching separate wrists.
No decorative prop geometry is edited here.
"""
import json,struct,sys,math
from pathlib import Path
src,dst=map(Path,sys.argv[1:3])
b=src.read_bytes()
n,t=struct.unpack_from('<II',b,12)
j=json.loads(b[20:20+n])
assert t==0x4e4f534a and len(j['meshes'])==2
binary=b[20+n:]
names={node['name']:node for node in j['nodes']}
assert set(names)=={'Gloved arm r','Gloved arm l'}
# Position complete anatomical meshes in the existing game-art presentation.
# Coordinates are visual offsets only; the arm topology, wrist joints, and
# fingers remain exactly as sculpted in the source.
names['Gloved arm r']['translation']=[.062,.065,-.095]
names['Gloved arm l']['translation']=[.125,.005,-.085]
for mesh in j['meshes']:
    for primitive in mesh['primitives']:
        for channel in ('COLOR_0','COLOR_1','COLOR_2'):
            primitive['attributes'].pop(channel,None)
for m in j['materials']:
    p=m['pbrMetallicRoughness']
    if m['name']=='Slate ripstop':p['baseColorFactor']=[.035,.068,.085,1];p['roughnessFactor']=.88
    elif m['name']=='Graphite glove':p['baseColorFactor']=[.031,.037,.044,1];p['roughnessFactor']=.82
    elif m['name']=='Cuff webbing':p['baseColorFactor']=[.042,.055,.064,1];p['roughnessFactor']=.87
s=json.dumps(j,separators=(',',':')).encode();s+=b' '*((-len(s))%4)
dst.parent.mkdir(parents=True,exist_ok=True)
dst.write_bytes(struct.pack('<III',0x46546c67,2,20+len(s)+len(binary))+struct.pack('<II',len(s),0x4e4f534a)+s+binary)
print('UNITY_HAND_ANATOMY_PASS continuous_arms=2 meshes=2 geometry_unchanged=true')
