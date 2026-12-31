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
# Isolated actual 3D asset render, matching the game's camera convention.
C=Matrix(((-1,0,0),(0,0,-1),(0,1,0))).to_4x4();T=Matrix.Translation(Vector((.25,-.25,.67)))@Matrix.Rotation(math.radians(-8),4,'Y')@Matrix.Translation(Vector((0,0,.08)))@Matrix.Scale(.88,4);F=C@T@C.inverted();place(foreground,F)
bpy.ops.object.camera_add(location=(0,0,0));cam=bpy.context.object;cam.rotation_euler=Vector((0,-1,0)).to_track_quat('-Z','Y').to_euler();cam.data.sensor_fit='VERTICAL';cam.data.angle_y=math.radians(60);cam.data.clip_start=.04;scene.camera=cam
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.19,.25,.34,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.5
for pos,target,power,color,size in [((.4,-.7,1.3),(-.3,-1,-.2),110,(1,.86,.67),1.6),((-1.4,-.25,.25),(-.3,-1,-.2),65,(.62,.76,1),1.3),((-.1,-2,.55),(-.3,-1,-.2),65,(1,.64,.38),.8)]:
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.color=color;o.data.shape='DISK';o.data.size=size
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.render.resolution_x=1200;scene.render.resolution_y=675;scene.render.resolution_percentage=100;scene.render.filepath=str(r/'scene-study-v3.png');scene.view_settings.view_transform='AgX';bpy.ops.wm.save_as_mainfile(filepath=str(r/'scene-study-v3.blend'));bpy.ops.render.render(write_still=True)
