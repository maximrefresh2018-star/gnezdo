import bpy,math,sys,json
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
def sleeve(side,wrist,elbow,shoulder):
 wrist,elbow,shoulder=map(Vector,(wrist,elbow,shoulder));d=(elbow-wrist).normalized();u=d.cross(Vector((0,0,1)));u.normalize();v=d.cross(u).normalized();length=(elbow-wrist).length;N=40;verts=[];faces=[];matids=[]
 # Cuff fit: short rolled lip then tapered sleeve, broadest near the elbow, upper arm extends outside frame.
 for i in range(31):
  t=i/30
  if t<.69:
   a=t/.69;center=wrist.lerp(elbow,a);axis=d
  else:
   a=(t-.69)/.31;center=elbow.lerp(shoulder,a);axis=(shoulder-elbow).normalized()
  x=axis.cross(Vector((0,0,1))).normalized();z=axis.cross(x).normalized()
  rad=.033+.025*math.sin(math.pi*min(1,t)*.68);rad+=.005*math.exp(-((t-.05)/.045)**2)
  for j in range(N):
   th=2*math.pi*j/N;fold=.0020*math.sin(5*th+10*t)*math.sin(math.pi*t)+.0023*math.sin(18*t+2*th)*math.exp(-((t-.22)/.16)**2)+.002*math.exp(-((t-.72)/.1)**2)*math.cos(25*t+th)
   rr=rad+fold+.0015*math.cos(th*2);verts.append(center+x*(rr*math.cos(th))+z*(rr*.88*math.sin(th)))
 for i in range(30):
  for j in range(N):
   faces.append((i*N+j,i*N+(j+1)%N,(i+1)*N+(j+1)%N,(i+1)*N+j));matids.append(1 if i<3 else (2 if j in (0,1) else 0))
 mesh=bpy.data.meshes.new(side+' tailored sleeve');mesh.from_pydata(verts,[],faces);mesh.update();o=bpy.data.objects.new(side+' tailored sleeve',mesh);scene.collection.objects.link(o)
 for m in [cloth,cuff,seam]:mesh.materials.append(m)
 for p,m in zip(mesh.polygons,matids):p.material_index=m;p.use_smooth=True
 sol=o.modifiers.new('Fabric thickness','SOLIDIFY');sol.thickness=.0018;sol.offset=-1
 return o

def frame(fwd,palm,side):
 y=Vector(fwd).normalized();x=Vector(palm).normalized() * (1 if side=='L' else -1);x=(x-y*x.dot(y)).normalized();z=x.cross(y).normalized();return Matrix((x,y,z)).transposed()
# The XR hand artist's generic cupped and closed hand poses remain skin-rigged.
# Camera and sleeve are staged with the fictional existing game prop for visual QA.
foreground=[]
for side,pose,wrist,elbow,shoulder,fwd,palm in [('L','Hold',(.114,-.142,-.140),(.19,.065,-.265),(.30,.24,-.39),(.12,-.40,.908),(-.97,.05,.15)),('R','Hold',(-.14,.11,-.19),(-.24,.31,-.29),(-.32,.52,-.40),(.50,-.49,.71),(.96,.04,.12))]:
 obs=imp(r/'hands'/f'{side}-{pose}.gltf');rig=next(o for o in obs if o.type=='ARMATURE');b=rig.pose.bones['Wrist_'+side];wr=rig.matrix_world@b.head
 M=frame(fwd,palm,side).to_4x4();M.translation=Vector(wrist)-M.to_3x3()@wr;place(obs,M);foreground.extend(obs);foreground.append(sleeve(side,wrist,elbow,shoulder))
prop=r.parents[1]/'unity/Assets/Transfer/FictionalProps/emitter_carbine_v3_ao.gltf'
if not prop.exists():prop=r.parents[1]/'assets/emitter_carbine.glb'
obs=imp(prop);place(obs,Matrix.Diagonal((.83,1,.85,1)));foreground.extend(obs)
folder=r.parents[1]/'unity/Assets/Transfer'
output=r/'arena-study.png'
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
scene.view_settings.view_transform='AgX';bpy.ops.render.render(write_still=True)
