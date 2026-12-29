"""Original fictional toy/simulation pulse emitter geometry, not a physical weapon design."""
import bpy, math, sys, os
from mathutils import Vector
out=sys.argv[sys.argv.index('--')+1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c,rough,metal=0):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1)
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    tex_name={'Graphite polymer':'graphite','Anodized titanium':'metal','Amber enamel':'orange','Textured grip':'grip','Machined highlight':'white'}.get(name)
    if tex_name:
        location=os.path.abspath(os.path.join(out,'../../arena-quality/paint',tex_name+'.jpg'))
        if os.path.exists(location):
            tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(location);tex.image.pack();m.node_tree.links.new(tex.outputs['Color'],p.inputs['Base Color'])
    return m
dark=mat('Graphite polymer',(.032,.046,.054),.59,.05)
gray=mat('Anodized titanium',(.12,.14,.15),.40,.63)
gold=mat('Amber enamel',(.83,.27,.055),.47,.22)
cyan=mat('Cool indicator',(.64,.12,.05),.38,.1)
lens=mat('Optic glass',(.22,.57,.72),.18,0)
rubber=mat('Textured grip',(.014,.019,.023),.88)
steel=mat('Machined highlight',(.72,.70,.65),.37,.46)
def finish(o,n,m):
    o.name=n;o.data.materials.append(m);return o
def box(n,pos,size,m,bev=.012,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos,rotation=rot);o=bpy.context.object;o.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    b=o.modifiers.new('Soft faceted edge','BEVEL');b.width=min(bev,min(size)*.4);b.segments=4
    bpy.ops.object.modifier_apply(modifier=b.name);norm=o.modifiers.new('Surface normals','WEIGHTED_NORMAL');bpy.ops.object.modifier_apply(modifier=norm.name)
    return finish(o,n,m)
def cyl(n,pos,r,length,m,rot=(math.pi/2,0,0),count=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=count,radius=r,depth=length,location=pos,rotation=rot)
    o=bpy.context.object;b=o.modifiers.new('Soft rim','BEVEL');b.width=.003;b.segments=2;bpy.ops.object.modifier_apply(modifier=b.name)
    return finish(o,n,m)
def ell(n,pos,dim,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=12,location=pos,rotation=rot);o=bpy.context.object;o.dimensions=dim
    for p in o.data.polygons:p.use_smooth=True
    return finish(o,n,m)
# Blender forward -Y, translated to Godot +Z; game rotates by PI.
box('Long sculpted receiver',(0,-.08,0),(.175,.62,.205),dark,.03)
box('Upper contrasting shell',(0,-.1,.07),(.18,.49,.098),gold,.035)
box('Ceramic inset fairing',(0,-.19,.102),(.178,.26,.055),steel,.02)
box('Rear marked panel',(0,.13,.106),(.172,.14,.05),gold,.015)
box('Rear shoulder shell',(0,.22,-.045),(.135,.115,.145),gray,.017)
box('Rear padded grip',(0,.292,-.055),(.115,.018,.155),rubber,.008)
for s in [-1,1]:
    box('Inlaid metal cheek',(s*.103,-.057,.022),(.028,.343,.077),gray,.01)
    box('White shell overlay',(s*.113,-.132,.063),(.025,.19,.082),steel,.014,rot=(0,s*.14,0))
    box('Orange rear accent',(s*.115,.105,.038),(.027,.16,.075),gold,.013)
    box('Recessed panel',(s*.123,-.12,.025),(.011,.17,.039),dark,.005)
    for k in range(5):
        box('Decorative vents',(s*.131,-.189+k*.024,.025),(.008,.009,.040),steel,.003,rot=(math.pi*.2,0,0))
    box('Color indicator',(s*.127,.025,.02),(.012,.065,.028),cyan,.004)
    for y in [-.24,.105,.18]:cyl('Decorative fastener',(s*.121,y,.022),.013,.009,steel,(0,math.pi/2,0),8)
box('Forward shield',(0,-.36,0),(.158,.24,.15),gray,.02)
for y in [-.31,-.36,-.41]:
    box('Heat shell stripe',(0,y,.003),(.169,.018,.165),dark,.005)
cyl('Rounded luminous cap',(0,-.505,.006),.067,.105,dark)
cyl('End cap luminous disk',(0,-.562,.006),.048,.014,cyan)
cyl('End cap inset',(0,-.572,.006),.027,.007,gray)
box('Lower shell',(0,.005,-.126),(.112,.21,.115),gray,.022)
box('Hand grip',(0,.105,-.2),(.097,.107,.18),rubber,.012,rot=(.25,0,0))
box('Angular energy module',(0,-.086,-.175),(.122,.178,.14),gray,.018,rot=(-.14,0,0))
box('Module accent',(0,-.086,-.245),(.11,.15,.035),gold,.007)
for j in range(4):box('Grip rib',(0,.15,-.17-j*.028),(.105,.014,.017),dark,.004)
box('Top rail',(0,-.09,.135),(.095,.38,.034),dark,.006)
for j in range(9):box('Rail rib',(0,.07-j*.038,.159),(.10,.017,.024),gray,.003)
box('Compact electronic sight base',(0,.06,.182),(.118,.15,.044),gray,.008)
box('Sight housing left',(-.045,.06,.235),(.032,.106,.08),dark,.009)
box('Sight housing right',(.045,.06,.235),(.032,.106,.08),dark,.009)
box('Sight crown',(0,.06,.275),(.10,.11,.025),gold,.008)
box('Fictional targeting glass',(0,.06,.235),(.056,.013,.047),lens,.003)
# export selected parts combined by material
groups={}
for o in bpy.data.objects:
    if o.type=='MESH':groups.setdefault(o.data.materials[0].name,[]).append(o)
for m,objs in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();objs[0].name=m
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(out,'pulse_emitter.glb'),export_format='GLB',use_selection=True,export_image_format='AUTO')
