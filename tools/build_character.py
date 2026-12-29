"""Generate original fictional action-sports character using Quaternius CC0 rig.
Run: blender -b -t 4 --python tools/build_character.py -- <base directory> <output dir>
"""
import bpy, math, sys, os
from mathutils import Vector, Quaternion, Matrix
from math import sin, cos, pi
base,out = sys.argv[sys.argv.index('--')+1:][:2]
os.makedirs(out,exist_ok=True)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=os.path.join(base,'Superhero_Male_FullBody.gltf'))
arm=bpy.data.objects['Armature']
body=bpy.data.objects['SuperHero_Male']
# Tightly controlled PBR colors designed for sunlight.
def material(name,rgb,rough=.75,metal=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*rgb,1)
    p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    return m
fabric=material('Uniform charcoal-blue',(.035,.065,.083),.9)
pants=material('Ripstop slate',(.09,.12,.13),.88)
dark=material('Boots and gloves',(.026,.037,.045),.76)
team=material('TEAM_Enamel',(.012,.22,.34),.53,.1)
armor=material('Ballistic ceramic',(.21,.26,.27),.68)
trim=material('Webbing',(.065,.08,.08),.86)
tan=material('Tan canvas utility',(.26,.205,.135),.86)
silver=material('Brushed alloy',(.30,.35,.36),.48,.5)
glow=material('Glow seal',(.06,.68,.78),.35)
# preserve face, replace the rest of original skin with uniform + lightly inflate for fabric
for m in (fabric,pants,dark,team):body.data.materials.append(m)
offset=len(body.data.materials)-4
for p in body.data.polygons:
    c=sum([body.data.vertices[i].co for i in p.vertices],Vector())/len(p.vertices)
    x,y,z=c
    if z>1.55 and abs(x)<.14:continue
    p.material_index=offset+(2 if z<.18 or abs(x)>.69 else 1 if z<1.04 else 0)
for v in body.data.vertices:
    x,y,z=v.co
    if not(z>1.53 and abs(x)<.145):
        v.co+= v.normal*(.011 if z>.17 and abs(x)<.69 else .008)
# accessory meshes skinned to particular bones; group by material later
parts=[]
def finish(o,name,mat,bone=None):
    o.name=name
    o.data.materials.clear();o.data.materials.append(mat)
    if bone:
        # apply transforms so vertices live in armature rest space
        bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        g=o.vertex_groups.new(name=bone);g.add(list(range(len(o.data.vertices))),1.0,'REPLACE')
        mod=o.modifiers.new('Skin','ARMATURE');mod.object=arm
        o.parent=arm
        parts.append(o)
    return o
def rounded(name,loc,dimensions,mat,bone=None,bevel=.015,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot)
    o=bpy.context.object;o.dimensions=dimensions
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    b=o.modifiers.new('Rounded fabricated edges','BEVEL');b.width=min(bevel,min(dimensions)*.46);b.segments=2
    b.affect='EDGES';bpy.ops.object.modifier_apply(modifier=b.name)
    n=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL');bpy.ops.object.modifier_apply(modifier=n.name)
    return finish(o,name,mat,bone)
def ellipsoid(name,loc,dim,mat,bone=None,rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,location=loc,rotation=rot)
    o=bpy.context.object;o.dimensions=dim
    for p in o.data.polygons:p.use_smooth=True
    return finish(o,name,mat,bone)
def link(name,p1,p2,diam,mat,bone):
    p1,p2=Vector(p1),Vector(p2);d=p2-p1
    bpy.ops.mesh.primitive_cylinder_add(vertices=10,radius=diam/2,depth=d.length,location=(p1+p2)/2)
    o=bpy.context.object;o.rotation_euler=d.to_track_quat('Z','Y').to_euler()
    return finish(o,name,mat,bone)
def patch(name,loc,dim,mat,bone,rot=(0,0,0)):
    return rounded(name,loc,dim,mat,bone,bevel=.01,rot=rot)
# Layered soft armor: contoured breast/back panels with seam and small reflective accents.
ellipsoid('Contoured chest shell',(0,-.074,1.34),(.37,.191,.35),armor,'spine_03')
ellipsoid('Back support',(0,.115,1.33),(.37,.15,.39),armor,'spine_03')
rounded('Chest accent',(0,-.188,1.39),(.24,.018,.085),team,'spine_03',.023)
rounded('Identification badge',(.095,-.205,1.405),(.073,.010,.038),silver,'spine_03')
for s in [-1,1]:
    rounded('Shoulder webbing',(s*.151,-.11,1.455),(.055,.032,.24),trim,'spine_03',.009,rot=(0,s*.19,s*.1))
    rounded('Vest side panel',(s*.168,-.015,1.25),(.074,.21,.23),trim,'spine_02',.02)
    rounded('Edge seal',(s*.147,-.157,1.26),(.018,.019,.19),tan,'spine_02')
    for j in range(3):
        rounded('Horizontal webbing',(s*.08,-.159,1.267+j*.041),(.12,.026,.014),trim,'spine_03',.004)
    for j in range(2):
        rounded('Utility pocket',(s*(.045+j*.072),-.151,1.16),(.066,.080,.13),tan,'spine_02',.014)
        rounded('Pocket flap',(s*(.045+j*.072),-.196,1.2),(.071,.014,.032),trim,'spine_02',.005)
    side='l' if s>0 else 'r'
    ellipsoid('Shoulder protection',(s*.273,.064,1.482),(.13,.14,.12),armor,'upperarm_'+side)
    rounded('Arm cuff',(s*.454,.068,1.46),(.04,.125,.133),trim,'upperarm_'+side,.012)
    ellipsoid('Elbow protection',(s*.463,.127,1.45),(.16,.082,.14),armor,'lowerarm_'+side)
    rounded('Forearm protective shell',(s*.585,-.007,1.49),(.13,.04,.075),armor,'lowerarm_'+side,.022)
    rounded('Sleeve cuff edge',(s*.675,.062,1.455),(.025,.107,.094),trim,'lowerarm_'+side,.005)
    rounded('Arm insignia',(s*.32,-.035,1.48),(.055,.024,.062),silver,'upperarm_'+side,.007)
    rounded('Outer trousers seam',(s*.178,.052,.77),(.016,.020,.28),trim,'thigh_'+side,.004)
    rounded('Thigh cargo pocket',(s*.198,.02,.78),(.08,.13,.18),tan,'thigh_'+side,.02)
    rounded('Cargo flap',(s*.218,-.025,.85),(.085,.12,.043),trim,'thigh_'+side)
    ellipsoid('Knee reinforcement',(s*.114,-.065,.55),(.166,.059,.174),armor,'calf_'+side)
    ellipsoid('Knee insert',(s*.114,-.107,.55),(.116,.027,.123),trim,'calf_'+side)
    rounded('Shin guard',(s*.114,-.052,.365),(.125,.065,.225),armor,'calf_'+side,.022)
    rounded('Boot toe',(s*.114,-.056,.065),(.146,.215,.082),dark,'foot_'+side,.026)
    rounded('Tread',(s*.114,-.041,.025),(.152,.22,.029),trim,'foot_'+side,.008)
    for j in range(3):
        rounded('Lace strip',(s*.114,-.045,.11+j*.016),(.1,.014,.01),silver,'foot_'+side,.003)
# Waist pack, belt, back pack
rounded('Belt',(0,.035,.994),(.354,.25,.084),trim,'pelvis',.031)
rounded('Belt clasp',(0,-.098,.994),(.06,.018,.036),silver,'pelvis',.006)
for x in [-.15,.15]:
    rounded('Hip pouch',(x,.115,1.015),(.11,.125,.135),tan,'pelvis',.02)
rounded('Compact backpack',(0,.21,1.305),(.29,.175,.34),trim,'spine_03',.039)
rounded('Pack center panel',(0,.302,1.32),(.161,.035,.23),team,'spine_03',.02)
for z in [1.24,1.38]:
    rounded('Pack strap',(0,.324,z),(.23,.021,.036),tan,'spine_03',.008)
# Helmet, exposed realistic face with original textures
ellipsoid('Rounded helmet crown',(0,.026,1.781),(.252,.247,.155),armor,'Head')
ellipsoid('Helmet rear shell',(0,.100,1.69),(.238,.135,.155),armor,'Head')
rounded('Helmet brim',(0,-.099,1.754),(.215,.083,.022),armor,'Head',.014)
for s in [-1,1]:
    ellipsoid('Earpiece',(s*.129,.031,1.69),(.052,.126,.136),armor,'Head')
    ellipsoid('Ear cap',(s*.151,.031,1.69),(.021,.076,.084),trim,'Head')
    link('Chin strap',(s*.115,.024,1.65),(s*.058,-.065,1.602),.017,trim,'Head')
rounded('Visor rim',(0,-.097,1.727),(.212,.022,.014),dark,'Head',.006)
# Join accessory objects by material, preserving weights while minimizing draw calls.
groups={}
for o in parts:groups.setdefault(o.data.materials[0].name,[]).append(o)
for name,objs in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.join()
    objs[0].name='Equipment_'+name
# Remove imported custom bone shape
for o in list(bpy.data.objects):
    if o.type=='MESH' and o.name=='Icosphere':bpy.data.objects.remove(o,do_unlink=True)
# compact source textures. retain realistic head details.
for img in list(bpy.data.images):
    if img.size[0]>512 and img.size[1]>512:
        img.scale(512,512)
    try: img.pack()
    except: pass
# pose by rotating the current bone in armature space, preserving anatomical hierarchy.
def aim(bone,vec):
    bpy.context.view_layer.update()
    b=arm.pose.bones[bone];m=b.matrix.copy();curr=m.to_quaternion()@Vector((0,1,0))
    q=curr.rotation_difference(Vector(vec).normalized())
    b.matrix=Matrix.Translation(m.translation)@(q@m.to_quaternion()).to_matrix().to_4x4()
    bpy.context.view_layer.update()
def pose(phase=0,run=False):
    for b in arm.pose.bones:b.matrix_basis=Matrix.Identity(4)
    bpy.context.view_layer.update()
    # posture, arms directed down and forward, hands curled.
    aim('upperarm_r',(-.12,-.38,-.92));aim('lowerarm_r',(.68,-.70,.22))
    aim('upperarm_l',(.10,-.61,-.79));aim('lowerarm_l',(-.78,-.60,.15))
    aim('hand_r',(.31,-.92,.16));aim('hand_l',(-.46,-.87,.12))
    for side in ['r','l']:
        for f in ['index','middle','ring','pinky']:
            for n in [1,2,3]:
                p=arm.pose.bones.get(f+'_%02d_'%n+side)
                if p:
                    p.rotation_mode='XYZ';p.rotation_euler.x=math.radians(33 if n==1 else 40)
    for side,s in [('r',-1),('l',1)]:
        stride=(sin(phase)*.52*s if run else .06*s)
        aim('thigh_'+side,(s*.05,-stride,-1))
        aim('calf_'+side,(0,max(.08,-stride)*.95,-1))
        aim('foot_'+side,(0,-.95,-.35 if run else -.48))
    bpy.context.view_layer.update()
# create looping two animation actions, key all pose transform channels.
def action(name,frames,run):
    act=bpy.data.actions.new(name);arm.animation_data_create();arm.animation_data.action=act
    for f,phase in frames:
        bpy.context.scene.frame_set(f);pose(phase,run)
        for b in arm.pose.bones:
            b.rotation_mode='QUATERNION'
            b.keyframe_insert('rotation_quaternion',frame=f,group=b.name)
            b.keyframe_insert('location',frame=f,group=b.name)
    arm.animation_data.action=None
    t=arm.animation_data.nla_tracks.new();t.name=name;t.strips.new(name,1,act)
    return t
action('Ready',[(1,0),(31,0)],False)
action('Stride',[(1,0),(7,pi/2),(13,pi),(19,pi*1.5),(25,pi*2)],True)
for tr in arm.animation_data.nla_tracks:tr.mute=True
pose()
print('POSED_HANDS', [(b.name,tuple(b.head),tuple(b.tail)) for b in arm.pose.bones if b.name in ['hand_l','hand_r']])
# Rig preview and GLB; export scene animation tracks as separate actions.
for tr in arm.animation_data.nla_tracks:tr.mute=False
bpy.ops.object.select_all(action='DESELECT')
arm.select_set(True)
for o in bpy.data.objects:
    if o.type=='MESH' and o.parent==arm:o.select_set(True)
# GLB from rest pose, with the original rig plus skin and animations.
bpy.ops.export_scene.gltf(filepath=os.path.join(out,'operative.glb'),export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_apply=True,export_image_format='AUTO')
for tr in arm.animation_data.nla_tracks:tr.mute=True
pose()
# studio proof rendered from actual exportable model
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
scene.render.resolution_x=540;scene.render.resolution_y=720;scene.render.resolution_percentage=100
scene.world.color=(.16,.19,.24)
scene.view_settings.view_transform='AgX'
bpy.ops.mesh.primitive_plane_add(size=20)
floor=bpy.context.object;floor.location.z=-.045;floor.data.materials.append(material('Studio',(.17,.21,.23)))
def area(loc,power,color,size):
    bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.color=color;l.data.shape='DISK';l.data.size=size
    l.rotation_euler=(Vector((0,0,1))-l.location).to_track_quat('-Z','Y').to_euler()
area((3,-4,5),550,(1,.89,.73),4);area((-3,-2,3),380,(.58,.8,1),3);area((0,3,4),600,(.75,.9,1),3)
bpy.ops.object.camera_add(location=(2.7,-5.5,2.1));cam=bpy.context.object
cam.rotation_euler=(Vector((0,0,.92))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO';cam.data.ortho_scale=2.05;scene.camera=cam
scene.render.filepath=os.path.join(out,'operative-preview.png');bpy.ops.render.render(write_still=True)
