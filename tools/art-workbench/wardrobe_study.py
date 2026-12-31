import bpy,math,sys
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
# Isolated actual 3D asset render, matching the game's camera convention.
C=Matrix(((-1,0,0),(0,0,-1),(0,1,0))).to_4x4();T=Matrix.Translation(Vector((.25,-.25,.67)))@Matrix.Rotation(math.radians(-8),4,'Y')@Matrix.Translation(Vector((0,0,.08)))@Matrix.Scale(.88,4);F=C@T@C.inverted();place(foreground,F)
bpy.ops.object.camera_add(location=(0,0,0));cam=bpy.context.object;cam.rotation_euler=Vector((0,-1,0)).to_track_quat('-Z','Y').to_euler();cam.data.sensor_fit='VERTICAL';cam.data.angle_y=math.radians(60);cam.data.clip_start=.04;scene.camera=cam
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.19,.25,.34,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.5
for pos,target,power,color,size in [((.4,-.7,1.3),(-.3,-1,-.2),110,(1,.86,.67),1.6),((-1.4,-.25,.25),(-.3,-1,-.2),65,(.62,.76,1),1.3),((-.1,-2,.55),(-.3,-1,-.2),65,(1,.64,.38),.8)]:
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.color=color;o.data.shape='DISK';o.data.size=size
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False;scene.render.resolution_x=960;scene.render.resolution_y=540;scene.render.resolution_percentage=100;scene.render.filepath=str(r/'wardrobe-cup.png');scene.view_settings.view_transform='AgX';bpy.ops.wm.save_as_mainfile(filepath=str(r/'wardrobe-cup.blend'));bpy.ops.render.render(write_still=True)
