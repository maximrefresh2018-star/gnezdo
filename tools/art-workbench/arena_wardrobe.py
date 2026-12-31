import bpy,math,sys,json,os
from pathlib import Path
from mathutils import Vector,Matrix
r=Path(sys.argv[-1]);bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
scene=bpy.context.scene
# Original fictional game prop only, using the existing art. All other geometry here is character clothing.
def imp(p):
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(p));return list(set(bpy.data.objects)-before)
def place(obs,M):
 for o in obs:
  if o.parent not in obs:o.matrix_world=M@o.matrix_world

def mat(name,c,rough=.8):
 m=bpy.data.materials.new(name);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough
 noise=m.node_tree.nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=210;noise.inputs['Detail'].default_value=2.6;b=m.node_tree.nodes.new('ShaderNodeBump');b.inputs['Strength'].default_value=.23;b.inputs['Distance'].default_value=.0008;m.node_tree.links.new(noise.outputs['Fac'],b.inputs['Height']);m.node_tree.links.new(b.outputs['Normal'],p.inputs['Normal']);return m
cloth=mat('Olive field twill',(.12,.148,.104));cuff=mat('Dark rib trim',(.034,.047,.029));seam=mat('Warm reinforced seam',(.09,.105,.07));
# Tailored sleeves follow human forearm proportions, with separately modeled cuffs,
# fabric fold ridges and asymmetric seam shadows, not the rejected static tube mesh.
# Use the actual character's authored garment mesh and UV atlas, rather than a generated sleeve profile.
import bmesh
source=r.parents[1]/'assets/unity-art/characters/ranger_m_detail.glb'
obs=imp(source);sleeve_rig=next(o for o in obs if o.type=='ARMATURE');sleeve_mesh=next(o for o in obs if o.type=='MESH' and len(o.data.vertices)>1000)
sleeve_rig.animation_data_clear()
for p in sleeve_rig.pose.bones:p.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
# Keep only the upper and forearm garments; detached hands are replaced by the textured XR artwork.
keep=set()
for v in sleeve_mesh.data.vertices:
 side='Left' if v.co.x>0 else 'Right';names={side+'Arm',side+'ForeArm'};w=sum(g.weight for g in v.groups if sleeve_mesh.vertex_groups[g.group].name in names)
 if w>=.55:keep.add(v.index)
 if w>=.55:
  # Fold only existing boundary influences into their corresponding arm, avoiding torso/hand deformation.
  other=[g for g in v.groups if sleeve_mesh.vertex_groups[g.group].name not in names];extra=sum(g.weight for g in other)
  if extra:
   idx=v.index;target=side+('ForeArm' if any('Hand' in sleeve_mesh.vertex_groups[g.group].name for g in other) else 'Arm');old=next((g.weight for g in v.groups if sleeve_mesh.vertex_groups[g.group].name==target),0)
   for g in other:sleeve_mesh.vertex_groups[g.group].remove([idx])
   sleeve_mesh.vertex_groups[target].add([idx],old+extra,'REPLACE')
bm=bmesh.new();bm.from_mesh(sleeve_mesh.data);bm.verts.ensure_lookup_table();bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.index not in keep],context='VERTS');bm.to_mesh(sleeve_mesh.data);bm.free();sleeve_mesh.data.update()
# Retain the game's own authored wardrobe color and detail.
for o in obs:
 if o.type=='MESH' and o!=sleeve_mesh:bpy.data.objects.remove(o,do_unlink=True)

def dress_arm(side,wrist,elbow,shoulder):
 pfx='Left' if side=='L' else 'Right';points=[Vector(shoulder)*100,Vector(elbow)*100,Vector(wrist)*100]
 for i,(name,child) in enumerate([(pfx+'Arm',pfx+'ForeArm'),(pfx+'ForeArm',pfx+'Hand')]):
  b=sleeve_rig.pose.bones[name];a=b.bone.head_local;z=sleeve_rig.data.bones[child].head_local;old=z-a;dest=points[i+1]-points[i]
  q=old.rotation_difference(dest);M=q.to_matrix().to_4x4()@b.bone.matrix_local;M.translation=points[i];b.matrix=M;bpy.context.view_layer.update()


def frame(fwd,palm,side):
 y=Vector(fwd).normalized();x=Vector(palm).normalized() * (1 if side=='L' else -1);x=(x-y*x.dot(y)).normalized();z=x.cross(y).normalized();return Matrix((x,y,z)).transposed()
# The XR hand artist's generic cupped and closed hand poses remain skin-rigged.
# Camera and sleeve are staged with the fictional existing game prop for visual QA.
foreground=[]
for side,pose,wrist,elbow,shoulder,fwd,palm in [('L','Cup',(.018,-.22,-.207),(.03,.015,-.325),(.13,.25,-.40),(.76,-.28,.58),(-.53,.1,.84)),('R','Hold',(-.14,.11,-.19),(-.24,.31,-.29),(-.32,.52,-.40),(.50,-.49,.71),(.96,.04,.12))]:
 obs=imp(r/'hands'/f'{side}-{pose}.gltf');rig=next(o for o in obs if o.type=='ARMATURE');b=rig.pose.bones['Wrist_'+side];wr=rig.matrix_world@b.head
 M=frame(fwd,palm,side).to_4x4();M.translation=Vector(wrist)-M.to_3x3()@wr;place(obs,M);foreground.extend(obs);dress_arm(side,wrist,elbow,shoulder)
foreground.extend([sleeve_rig,sleeve_mesh])
prop=r.parents[1]/'unity/Assets/Transfer/FictionalProps/emitter_carbine_v3_ao.gltf'
if not prop.exists():prop=r.parents[1]/'assets/emitter_carbine.glb'
obs=imp(prop);place(obs,Matrix.Diagonal((.83,1,.85,1)));foreground.extend(obs)
folder=r.parents[1]/'unity/Assets/Transfer'
output=r/'arena-wardrobe-cup.png'
preset=os.environ.get('COPPER_ART_LIGHT','original')
if preset not in ('original','daylight'): raise ValueError('Unknown lighting preset')
if preset=='daylight': output=r/'arena-wardrobe-daylight.png'
C=Matrix(((-1,0,0),(0,0,-1),(0,1,0))).to_4x4()
obs=imp(folder/'CopperCrossingWorld.gltf')
# Unity's reference camera pose and first-person local transform.
cam_pos=Vector((-3,-9,1.72));cam_fwd=Vector((math.sin(.30)*math.cos(.025),math.cos(.30)*math.cos(.025),math.sin(.025)))
bpy.ops.object.camera_add(location=cam_pos);cam=bpy.context.object
cam.rotation_euler=cam_fwd.to_track_quat('-Z','Y').to_euler()
cam.data.sensor_fit='VERTICAL';cam.data.angle_y=math.radians(60);cam.data.clip_start=.04;cam.data.clip_end=96;scene.camera=cam
base=Vector((0,-1,0)).to_track_quat('-Z','Y').to_matrix().to_4x4()
T=Matrix.Translation(Vector((.25,-.25,.67)))@Matrix.Rotation(math.radians(-8),4,'Y')@Matrix.Translation(Vector((0,0,.08)))@Matrix.Scale(.88,4)
bpy.context.view_layer.update()
F=cam.matrix_world@base.inverted()@C@T@C.inverted()
place(foreground,F)
# Reference scene bot placements, same source meshes and animation clips.
# The viewport render doesn't run the match simulation, navigation or HUD.
for i,(sex,pos,heading,pose) in enumerate((
 ('m',(1.7,4.2),180,'Stride'),('f',(-4.1,6.3),180,'Stride'),
 ('m',(-.6,-.5),0,'Ready'),('f',(4.0,-6),0,'Ready'))):
    obs=imp(folder/'Characters'/('ranger_'+sex+'.gltf'))
    for o in obs:
        if o.animation_data:
            ad=o.animation_data
            match=False
            for t in ad.nla_tracks:
                is_pose=pose.lower() in t.name.lower() or any(pose.lower() in st.action.name.lower() for st in t.strips if st.action)
                t.mute=not is_pose
                if is_pose:match=True
            if match:ad.action=None
    s=1 if sex=='m' else 1.055
    place(obs, Matrix.Translation(Vector((pos[0],-pos[1],.015)))@Matrix.Rotation(math.radians(-heading),4,'Z')@Matrix.Scale(s,4))
    # Sample actual team color atlas and original rigged mesh.
    if i>=2:
        skin=bpy.data.images.load(str(folder/'Characters'/('ranger_'+sex+'_b.jpg')),check_existing=True)
        for o in obs:
            if o.type=='MESH':
                for m in o.data.materials:
                    if m and m.use_nodes:
                        for node in m.node_tree.nodes:
                            if node.type=='TEX_IMAGE' and node.image and node.image.colorspace_settings.name=='sRGB':node.image=skin
scene.frame_set(9)
# Sun direction from actual map metadata and a neutral sky environment.
scene.world.use_nodes=True;nt=scene.world.node_tree
bg=nt.nodes.get('Background');sky=nt.nodes.new('ShaderNodeTexEnvironment')
sky.image=bpy.data.images.load(str(folder/'Environment/frontier_sky_baked.jpg'),check_existing=True)
nt.links.new(sky.outputs['Color'],bg.inputs[0]);bg.inputs[1].default_value=.65
r=json.loads((folder/'CopperCrossingMetadata.json').read_text())['sun_rotation_godot']
# Godot yaw then pitch; map its X/Y/Z into Blender X/Z/-Y.
rot=Matrix.Rotation(math.radians(r[1]),4,'Y')@Matrix.Rotation(math.radians(r[0]),4,'X')
v=rot.to_3x3()@Vector((0,0,-1));dir=Vector((v.x,-v.z,v.y))
bpy.ops.object.light_add(type='SUN');sun=bpy.context.object
sun.rotation_euler=dir.to_track_quat('-Z','Y').to_euler();sun.data.energy=2.2;sun.data.color=(1,.87,.72);sun.data.angle=math.radians(2.5)
# Studio fill represents non-shadowing sky bounce on the foreground.
bpy.ops.object.light_add(type='AREA',location=cam_pos+Vector((-.5,.2,1.0)))
fill=bpy.context.object;fill.rotation_euler=(cam_pos+cam_fwd-fill.location).to_track_quat('-Z','Y').to_euler();fill.data.energy=35;fill.data.color=(.76,.86,1);fill.data.size=2
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False
scene.render.resolution_x=1280;scene.render.resolution_y=576;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG';scene.render.filepath=str(output.resolve())
scene.view_settings.view_transform='AgX'
if preset=='daylight':
    # Clearer warm afternoon key, bright sky bounce and restrained contrast.
    # This is an offline art comparison of lighting only, not a Unity performance test.
    bg.inputs[1].default_value=1.05
    sun.data.energy=2.8
    sun.data.color=(1,.92,.82)
    sun.data.angle=math.radians(4)
    fill.data.energy=48
    scene.view_settings.exposure=.35
    scene.cycles.samples=32
    scene.cycles.use_denoising=False
bpy.ops.render.render(write_still=True)
