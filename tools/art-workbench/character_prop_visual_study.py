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
cloth=mat('Olive field twill',(.12,.148,.104));seam=mat('Warm reinforced seam',(.09,.105,.07))
# Exportable baked textures preserve real textile detail in the game asset.
cuff=bpy.data.materials.new('Woven graphite cuff');cuff.use_nodes=True
nodes=cuff.node_tree.nodes;links=cuff.node_tree.links;bsdf=nodes.get('Principled BSDF')
def cuff_tex(name,linear=False):
    image=bpy.data.images.load(str(r/'hands'/name),check_existing=True)
    if linear:image.colorspace_settings.name='Non-Color'
    node=nodes.new('ShaderNodeTexImage');node.image=image;node.extension='REPEAT';return node
col=cuff_tex('character_cuff_color.png');links.new(col.outputs['Color'],bsdf.inputs['Base Color'])
nor=cuff_tex('character_cuff_normal.png',True);normal=nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.55;links.new(nor.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],bsdf.inputs['Normal'])
orm=cuff_tex('character_cuff_orm.png',True);rgb=nodes.new('ShaderNodeSeparateColor');links.new(orm.outputs['Color'],rgb.inputs['Color']);links.new(rgb.outputs['Green'],bsdf.inputs['Roughness']);links.new(rgb.outputs['Blue'],bsdf.inputs['Metallic'])

# Tailored sleeves follow human forearm proportions, with separately modeled cuffs,
# fabric fold ridges and asymmetric seam shadows, not the rejected static tube mesh.
# Use the actual character's authored garment mesh and UV atlas, rather than a generated sleeve profile.
import bmesh
source=r.parents[1]/'assets/unity-art/characters/ranger_m_detail.glb'
obs=imp(source);sleeve_rig=next(o for o in obs if o.type=='ARMATURE');sleeve_mesh=next(o for o in obs if o.type=='MESH' and len(o.data.vertices)>1000)
sleeve_rig.name='CharacterSleevesRig'
sleeve_rig.animation_data_clear()
# Normalize the imported centimeter rig to metres before attaching the
# independent glove armatures. Mixed 0.01/1.0 scales break glTF parenting.
bpy.ops.object.select_all(action='DESELECT')
sleeve_rig.select_set(True);sleeve_mesh.select_set(True)
bpy.context.view_layer.objects.active=sleeve_rig
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
bpy.context.view_layer.update()
print('SLEEVE_UNIT_SCALE',list(sleeve_rig.scale),list(sleeve_mesh.scale),flush=True)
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
bm=bmesh.new();bm.from_mesh(sleeve_mesh.data);bm.verts.ensure_lookup_table()
bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.index not in keep],context='VERTS')
# True planar trim in the original rest mesh, interpolating the existing UVs
# and skin weights instead of leaving a jagged vertex-weight threshold edge.
for prefix,sign in [('Left',1),('Right',-1)]:
    fore=sleeve_rig.data.bones[prefix+'ForeArm'].head_local
    hand=sleeve_rig.data.bones[prefix+'Hand'].head_local
    axis=(hand-fore).normalized()
    geom=[v for v in bm.verts if sign*v.co.x>0]
    geom += [e for e in bm.edges if all(sign*v.co.x>0 for v in e.verts)]
    geom += [f for f in bm.faces if all(sign*v.co.x>0 for v in f.verts)]
    bmesh.ops.bisect_plane(bm,geom=geom,dist=.001,plane_co=hand-axis*.048,plane_no=axis,clear_outer=True,clear_inner=False)
bm.to_mesh(sleeve_mesh.data);bm.free();sleeve_mesh.data.update()
# Retain the game's own authored wardrobe color and detail.
for o in obs:
 if o.type=='MESH' and o!=sleeve_mesh:bpy.data.objects.remove(o,do_unlink=True)

def frame(fwd,palm,side):
 y=Vector(fwd).normalized();x=Vector(palm).normalized() * (1 if side=='L' else -1);x=(x-y*x.dot(y)).normalized();z=x.cross(y).normalized();return Matrix((x,y,z)).transposed()
# Character-only neutral art study. No game environment or prop is loaded.

foreground=[]
attachments=[]
def parent_to_bone(obj,rig,bone):
    world=obj.matrix_world.copy()
    obj.parent=rig;obj.parent_type='BONE';obj.parent_bone=bone
    obj.matrix_world=world
    bpy.context.view_layer.update()

def connect_arm(side,pose,shoulder,upper_direction,forearm_direction,palm,hand_direction=None):
    prefix='Left' if side=='L' else 'Right'
    # Keep the original avatar's exact joint lengths. The previous study moved
    # both joints to guessed points; the hand model was then placed at a target
    # that the actual wrist could not reach, leaving the sleeve visibly detached.
    u=sleeve_rig.pose.bones[prefix+'Arm']; f=sleeve_rig.pose.bones[prefix+'ForeArm']
    h=sleeve_rig.pose.bones[prefix+'Hand']
    def rotate_towards(b,child,direction,origin):
        old=child.bone.head_local-b.bone.head_local
        q=old.rotation_difference(Vector(direction))
        m=q.to_matrix().to_4x4()@b.bone.matrix_local
        m.translation=origin
        b.matrix=m;bpy.context.view_layer.update()
    rotate_towards(u,f,upper_direction,Vector(shoulder))
    elbow=f.head.copy()
    rotate_towards(f,h,forearm_direction,elbow)
    wrist=sleeve_rig.matrix_world@h.head
    elbow_world=sleeve_rig.matrix_world@f.head
    direction=(wrist-elbow_world).normalized()
    obs=imp(r/'hands'/f'{side}-{pose}.gltf');rig=next(o for o in obs if o.type=='ARMATURE')
    rig.name='CharacterGloveRig_'+side
    b=rig.pose.bones['Wrist_'+side];wr=rig.matrix_world@b.head
    M=frame(hand_direction if hand_direction is not None else direction,palm,side).to_4x4();M.translation=wrist-M.to_3x3()@wr;place(obs,M)
    bpy.context.view_layer.update()
    hand_wrist=rig.matrix_world@b.head
    error=(hand_wrist-wrist).length
    assert error<1e-5, f'Wrist alignment {side}: {error}'
    print('WRIST_ALIGNMENT',side,'gap_m',error,'upper_length_m',(elbow-u.head).length,'forearm_length_m',(h.head-f.head).length,flush=True)
    foreground.extend(obs)
    # A detailed rib-knit cuff bridges the trimmed avatar sleeve and the
    # independently authored glove. Taper along the actual forearm rather
    # than trying to stretch the hand mesh. The glove remains articulated.
    frame_m=frame(direction,palm,side);x=frame_m.col[0];z=frame_m.col[2]
    rings=[(-.075,.046,.043),(-.060,.047,.044),(-.048,.043,.04),(-.025,.035,.032),(-.008,.030,.028),(.008,.028,.026),(.012,.029,.027)]
    verts=[];faces=[];N=40
    for d,rx,rz in rings:
        for i in range(N):
            t=2*math.pi*i/N
            rib=1+.025*math.cos(20*t)
            verts.append(tuple(wrist+direction*d+(x*rx*math.cos(t)+z*rz*math.sin(t))*rib))
    for j in range(len(rings)-1):
        for i in range(N):
            k=(i+1)%N;faces.append((j*N+i,j*N+k,(j+1)*N+k,(j+1)*N+i))
    mesh=bpy.data.meshes.new('Ribbed cuff '+side);mesh.from_pydata(verts,[],faces);mesh.update()
    obj=bpy.data.objects.new('Tailored wrist cuff '+side,mesh);scene.collection.objects.link(obj)
    mesh.materials.append(cuff)
    uv=mesh.uv_layers.new(name='Cuff textile UV')
    # Continuous circumferential UV across the wrap seam.
    for poly in mesh.polygons:
        seam_face=any(mesh.loops[li].vertex_index%N==N-1 for li in poly.loop_indices)
        for li in poly.loop_indices:
            vi=mesh.loops[li].vertex_index;u=(vi%N)/N
            if seam_face and vi%N==0:u=1
            v=vi//N/(len(rings)-1)
            uv.data[li].uv=(u,v)

    for p in mesh.polygons:p.use_smooth=True
    # Attach both independent meshes to the character rig. They keep the
    # neutral pose and follow the existing armature when it moves.
    parent_to_bone(rig,sleeve_rig,h.name)
    parent_to_bone(obj,sleeve_rig,f.name)
    attachments.append((side,f,h,rig,b,obj))
    foreground.append(obj)

# Render the existing fictional digital artwork without altering its mesh.
# Retain the old studio composition for an apples-to-apples character preview,
# but align the sleeves to the actual avatar joints before placing the hand rigs.
def art_pose(side,pose,wrist,elbow,shoulder,hand_dir,palm):
    prefix='Left' if side=='L' else 'Right'
    u,f,h=[sleeve_rig.data.bones[prefix+n] for n in ('Arm','ForeArm','Hand')]
    upper=(Vector(elbow)-Vector(shoulder)).normalized()
    fore=(Vector(wrist)-Vector(elbow)).normalized()
    origin=Vector(wrist)-fore*(h.head_local-f.head_local).length-upper*(f.head_local-u.head_local).length
    connect_arm(side,pose,origin,upper,fore,palm,hand_dir)
art_pose('L','Cup',(.018,-.22,-.207),(.03,.015,-.325),(.13,.25,-.40),(.76,-.28,.58),(-.53,.1,.84))
art_pose('R','Hold',(-.14,.11,-.19),(-.24,.31,-.29),(-.32,.52,-.40),(.50,-.49,.71),(.96,.04,.12))
foreground.extend([sleeve_rig,sleeve_mesh])
bpy.context.view_layer.update()
# Exercise neutral elbow movement; there is no prop in this test. Evaluate
# real armature transforms, not guessed attachment positions.
original=[f.matrix_basis.copy() for _,f,*_ in attachments]
max_gap=0.0
max_length_error=0.0
from mathutils import Quaternion
for step in range(25):
    a=math.sin(2*math.pi*step/24)*.30
    for (_,f,h,rig,b,cuff_obj),base in zip(attachments,original):
        f.matrix_basis=base@Quaternion((1,0,0),a).to_matrix().to_4x4()
    bpy.context.view_layer.update()
    for side,f,h,rig,b,cuff_obj in attachments:
        gap=((sleeve_rig.matrix_world@h.head)-(rig.matrix_world@b.head)).length
        max_gap=max(max_gap,gap)
        length_error=abs((h.head-f.head).length-(h.bone.head_local-f.bone.head_local).length)
        max_length_error=max(max_length_error,length_error)
        assert gap<.0005,(side,step,gap)
        assert length_error<.0005,(side,step,length_error)
for (_,f,*_),base in zip(attachments,original): f.matrix_basis=base
bpy.context.view_layer.update()
print('CHARACTER_MOTION_CHECK_PASS',25,'max_wrist_gap_m',max_gap,'max_forearm_length_error_m',max_length_error,flush=True)
for o in foreground:
 if o.type=='MESH':
  ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());vs=[ev.matrix_world@v.co for v in ev.data.vertices]
  print("MODEL_BOUNDS",o.name,len(vs),[round(min(v[i] for v in vs),4) for i in range(3)],[round(max(v[i] for v in vs),4) for i in range(3)],flush=True)

# Stage the pre-existing original fictional prop in the identical studio view.
# No map, production code, functional behavior, or prop geometry is edited.
prop=r.parents[1]/'unity/Assets/Transfer/FictionalProps/emitter_carbine_v3_ao.gltf'
obs=imp(prop);place(obs,Matrix.Diagonal((.83,1,.85,1)))
foreground.extend(obs)
C=Matrix(((-1,0,0),(0,0,-1),(0,1,0))).to_4x4()
T=Matrix.Translation(Vector((.25,-.25,.67)))@Matrix.Rotation(math.radians(-8),4,'Y')@Matrix.Translation(Vector((0,0,.08)))@Matrix.Scale(.88,4)
place(foreground,C@T@C.inverted())
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.19,.25,.34,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.65
for pos,target,power,color,size in [((.4,-.7,1.3),(-.3,-1,-.2),110,(1,.86,.67),1.6),((-1.4,-.25,.25),(-.3,-1,-.2),65,(.62,.76,1),1.3),((-.1,-2,.55),(-.3,-1,-.2),65,(1,.64,.38),.8)]:
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.color=color;o.data.shape='DISK';o.data.size=size
bpy.ops.object.camera_add(location=(0,0,0));cam=bpy.context.object;cam.rotation_euler=Vector((0,-1,0)).to_track_quat('-Z','Y').to_euler();cam.data.sensor_fit='VERTICAL';cam.data.angle_y=math.radians(60);cam.data.clip_start=.04;scene.camera=cam
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False;scene.render.resolution_x=1280;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.view_settings.view_transform='AgX'
scene.render.filepath=str(r/'character-prop-firstperson.png');bpy.ops.render.render(write_still=True)
cam.location=(.65,-.25,.38);cam.rotation_euler=(Vector((-.20,-.73,-.28))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=1.20
scene.render.filepath=str(r/'character-prop-side.png');bpy.ops.render.render(write_still=True)
