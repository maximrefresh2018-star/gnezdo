"""Refine the original CC0-derived first-person arms for the Unity composition.
The fingers, glove, cuff, UVs and index topology are preserved. The old sleeve
was broad and bowed at the elbow; both sleeves now have a tapered, continuous
line out of frame. Apply a differentiable deformation to the sleeve positions
and transform its normals with the inverse-transpose Jacobian.
"""
import json,struct,sys,math
from pathlib import Path
src,dst=map(Path,sys.argv[1:3])
b=src.read_bytes()
n,t=struct.unpack_from('<II',b,12)
j=json.loads(b[20:20+n])
assert t==0x4e4f534a and len(j['meshes'])==2
binary=bytearray(b[20+n:])
bl,bt=struct.unpack_from('<II',binary,0)
assert bt==0x004e4942 and bl==len(binary)-8
names={node['name']:node for node in j['nodes']}
assert set(names)=={'Gloved arm r','Gloved arm l'}
# Preserve each complete hand; place the support glove a little outward
# and downward so its silhouette is visible instead of buried in the prop.
names['Gloved arm r']['translation']=[.062,.065,-.095]
names['Gloved arm l']['translation']=[.150,-.010,-.085]
def vecs(idx):
    a=j['accessors'][idx];v=j['bufferViews'][a['bufferView']]
    assert a['componentType']==5126 and a['type']=='VEC3' and v.get('byteStride',12)==12
    start=8+v.get('byteOffset',0)+a.get('byteOffset',0)
    return list(struct.iter_unpack('<fff',binary[start:start+12*a['count']])),start
def smooth(t):return t*t*(3-2*t)
# Measured cross-section centers of the original mesh, toward the wrist.
profiles={
 'Gloved arm r':([(-.545,-.091,-.495),(-.518,-.091,-.489),(-.464,-.094,-.476),(-.410,-.095,-.454),(-.356,-.105,-.409),(-.302,-.112,-.381),(-.247,-.111,-.339),(-.193,-.094,-.319),(-.139,-.069,-.282)],-.193,-.545,(-.212,-.540)),
 'Gloved arm l':([(-.220,.128,-.365),(-.193,.128,-.359),(-.139,.131,-.346),(-.084,.132,-.334),(-.030,.142,-.282),(.024,.147,-.252),(.078,.143,-.212),(.132,.123,-.194),(.186,.099,-.159)],.132,-.220,(.380,-.480))
}
def oldcenter(table,z):
    for (a,x,y),(b,u,v) in zip(table,table[1:]):
        if z<=b:
            r=max(0,min(1,(z-a)/(b-a)))
            return x+(u-x)*r,y+(v-y)*r
    return table[-1][1:]
def profile(name,z):
    table,cut,far,end=profiles[name]
    if z>=cut:return 1.,0.,0.
    k=max(0,min(1,(cut-z)/(cut-far)))
    w=oldcenter(table,cut);x,y=oldcenter(table,z)
    # Match the wrist tangent exactly and smoothly relax toward a straight
    # forearm. No S-shaped interpolated offset or stretched hand.
    eps=.001
    px,py=oldcenter(table,cut-eps)
    d0=((px-w[0])*(cut-far)/eps,(py-w[1])*(cut-far)/eps)
    delta=(end[0]-w[0],end[1]-w[1])
    cx=w[0]+delta[0]*k+(d0[0]-delta[0])*k*(1-k)**2
    cy=w[1]+delta[1]*k+(d0[1]-delta[1])*k*(1-k)**2
    # Keep the torso-facing part of a cloth sleeve full, but taper the
    # inflated middle cross-section. No thinning of the wrist or glove.
    scale=1.-smooth(min(1,k/.28))*(.08+.07*math.sin(math.pi*k))
    return scale,cx-scale*x,cy-scale*y
def map_pos(name,p):
    x,y,z=p;s,dx,dy=profile(name,z)
    return s*x+dx,s*y+dy,z
def map_normal(name,p,n):
    x,y,z=p;s,_,_=profile(name,z)
    e=1e-5
    lm=map_pos(name,(x,y,z-e));rm=map_pos(name,(x,y,z+e))
    dx=(rm[0]-lm[0])/(2*e);dy=(rm[1]-lm[1])/(2*e)
    a=n[0]/s;b=n[1]/s;c=n[2]-dx*a-dy*b
    l=math.sqrt(a*a+b*b+c*c)
    return a/l,b/l,c/l
changed=0
for name,node in names.items():
    mesh=j['meshes'][node['mesh']]
    for primitive in mesh['primitives']:
        attrs=primitive['attributes']
        for channel in ('COLOR_0','COLOR_1','COLOR_2'):
            attrs.pop(channel,None)
        # Cuff and fingers retain their exact authored geometry. All seam
        # vertices adjacent to the cuff remain untouched by the profile.
        if j['materials'][primitive['material']]['name']!='Slate ripstop':continue
        pos,pa=vecs(attrs['POSITION']);nor,na=vecs(attrs['NORMAL'])
        assert len(pos)==len(nor)
        out=[]
        for i,(p,no) in enumerate(zip(pos,nor)):
            q=map_pos(name,p);nn=map_normal(name,p,no)
            if p[2]>=profiles[name][1]:assert max(abs(q[k]-p[k]) for k in range(3))<1e-7
            else:changed+=1
            struct.pack_into('<fff',binary,pa+12*i,*q)
            struct.pack_into('<fff',binary,na+12*i,*nn)
            out.append(q)
        a=j['accessors'][attrs['POSITION']]
        a['min']=[min(p[i] for p in out) for i in range(3)]
        a['max']=[max(p[i] for p in out) for i in range(3)]
assert changed>350
for m in j['materials']:
    p=m['pbrMetallicRoughness']
    if m['name']=='Slate ripstop':p['baseColorFactor']=[.035,.068,.085,1];p['roughnessFactor']=.88
    elif m['name']=='Graphite glove':p['baseColorFactor']=[.031,.037,.044,1];p['roughnessFactor']=.82
    elif m['name']=='Cuff webbing':p['baseColorFactor']=[.042,.055,.064,1];p['roughnessFactor']=.87
s=json.dumps(j,separators=(',',':')).encode();s+=b' '*((-len(s))%4)
dst.parent.mkdir(parents=True,exist_ok=True)
dst.write_bytes(struct.pack('<III',0x46546c67,2,20+len(s)+len(binary))+struct.pack('<II',len(s),0x4e4f534a)+s+binary)
print('UNITY_HAND_ANATOMY_PASS continuous_arms=2 meshes=2 sleeves_refined=%d gloves_cuffs_unchanged=true'%changed)
