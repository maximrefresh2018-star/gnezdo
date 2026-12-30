"""CC0 Grab3D source mesh optimization and original grounded shooter locomotion.
Usage: blender -b --python prepare_grounded_rangers.py -- source.glb output.glb
The gait is generated in-place from measured skeleton joint lengths; each stance
ankle travels with a constant slope equal to the nominal character speed.
"""
import bpy,sys,os,math,json
from mathutils import Vector, Matrix, Quaternion
src,out=sys.argv[sys.argv.index('--')+1:]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
detail=os.getenv("ARENA_DETAIL_RIG")=="1"
bpy.ops.import_scene.gltf(filepath=src,merge_vertices=detail)
arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
mesh=max((o for o in bpy.context.scene.objects if o.type=='MESH'),key=lambda o:len(o.data.polygons))
for o in list(bpy.data.objects):
 if o.type=='MESH' and o!=mesh: bpy.data.objects.remove(o,do_unlink=True)
# 14k triangles per mobile actor instead of 30k. Collapse preserves normals, UVs and vertex groups.
if arm.animation_data:
 arm.animation_data.action=None
 for track in list(arm.animation_data.nla_tracks):arm.animation_data.nla_tracks.remove(track)
bpy.ops.object.select_all(action='DESELECT');mesh.select_set(True);bpy.context.view_layer.objects.active=mesh
dec=mesh.modifiers.new('Mobile LOD','DECIMATE');dec.ratio=.125 if detail else .047
bpy.ops.object.modifier_move_up(modifier=dec.name);bpy.ops.object.modifier_apply(modifier=dec.name)
for f in mesh.data.polygons:f.use_smooth=True
print('DECIMATED',len(mesh.data.polygons),flush=True)
rest={b.name:b.matrix_local.copy() for b in arm.data.bones}
legs={}
for side,sign in [('Left',1),('Right',-1)]:
 nameA=side+'UpLeg';nameB=side+'Leg';nameC=side+'Foot';nameD=side+'ToeBase'
 h=[rest[n].translation.copy() for n in [nameA,nameB,nameC,nameD]]
 legs[side]={'n':(nameA,nameB,nameC,nameD),'h':h,'lengths':((h[1]-h[0]).length,(h[2]-h[1]).length),'sign':sign}
# Sole vertices: topology stable after applying decimation, mesh coordinates in cm.
sole={}
for side,sgn in [('Left',1),('Right',-1)]:
 foot_name=side+'Foot';toe_name=side+'ToeBase'
 target={g.index for g in mesh.vertex_groups if g.name in (foot_name,toe_name)}
 idx=[]
 for v in mesh.data.vertices:
  weight=sum(g.weight for g in v.groups if g.group in target)
  if v.co.x*sgn>5 and v.co.z<8 and weight>.25:idx.append(v.index)
 if not idx:
  idx=[v.index for v in mesh.data.vertices if v.co.x*sgn>5 and v.co.z<6]
 sole[side]=idx
 print('SOLE',side,len(idx),flush=True)
fps=30
scene=bpy.context.scene
scene.render.fps=fps
scene.render.fps_base=1
arm.animation_data_create()
def update():bpy.context.view_layer.update()
def reset():
 for b in arm.pose.bones:b.rotation_mode='QUATERNION';b.matrix_basis=Matrix.Identity(4)
 update()
def set_world_bone(name,rot):
 b=arm.pose.bones[name]
 b.matrix=Matrix.Translation(b.head.copy())@rot.to_matrix().to_4x4()
 update()
def aim_joint(name,child,target):
 b=arm.pose.bones[name]; m=b.matrix.copy()
 curr=arm.pose.bones[child].head-b.head
 dest=Vector(target)-b.head
 if curr.length>.01 and dest.length>.01:
  q=curr.normalized().rotation_difference(dest.normalized())
  b.matrix=Matrix.Translation(m.translation)@(q@m.to_quaternion()).to_matrix().to_4x4()
  update()
def aim_direction(name,direction):
 b=arm.pose.bones[name];m=b.matrix.copy()
 curr=m.to_quaternion()@Vector((0,1,0))
 q=curr.rotation_difference(Vector(direction).normalized())
 b.matrix=Matrix.Translation(m.translation)@(q@m.to_quaternion()).to_matrix().to_4x4()
 update()
def solve_leg(side,target,pitch=0):
 leg=legs[side];u,l,f,t=leg['n'];L1,L2=leg['lengths']
 hip=arm.pose.bones[u].head.copy();target=Vector(target)
 v=target-hip;dist=min(max(v.length,abs(L1-L2)+.1),L1+L2-.1)
 axis=v.normalized();goal=hip+axis*dist
 a=(L1*L1-L2*L2+dist*dist)/(2*dist)
 height=math.sqrt(max(0,L1*L1-a*a))
 # Knees always face forward (negative Y), slight outward deviation avoids mirrored knee collapse.
 pole=Vector((.12*leg['sign'],-1,0));pole-=axis*pole.dot(axis)
 pole.normalize()
 knee=hip+axis*a+pole*height
 aim_joint(u,l,knee);aim_joint(l,f,goal)
 # Foot orientation uses rest pose (flat sole), optional small pitch only during swing.
 q=Quaternion((1,0,0),pitch)@rest[f].to_quaternion()
 set_world_bone(f,q)
 return (arm.pose.bones[f].head-target).length
def mesh_soles():
 dep=bpy.context.evaluated_depsgraph_get();obj=mesh.evaluated_get(dep);m=obj.to_mesh()
 minima={side:min((m.vertices[i].co.z for i in idx),default=0) for side,idx in sole.items()}
 obj.to_mesh_clear()
 return minima
def hermite(t,a,b,ma,mb):
 return (2*t**3-3*t*t+1)*a+(t**3-2*t*t+t)*ma+(-2*t**3+3*t*t)*b+(t**3-t*t)*mb
def foot_target(side,phase,nominal,cycle,stance,lift,ready=False):
 leg=legs[side];phase%=1;ankle=leg['h'][2];sgn=leg['sign']
 x=sgn*(abs(leg['h'][0].x)+2.5)
 if ready:
  return Vector((x,-8 if side=='Left' else 11,ankle.z)),0,True
 travel=nominal*100*cycle*stance
 start=-travel*.5-2.0;end=travel*.5-2.0
 if phase<stance:
  y=start+nominal*100*cycle*phase
  return Vector((x,y,ankle.z)),0,True
 k=(phase-stance)/(1-stance)
 slope=nominal*100*cycle*(1-stance)
 y=hermite(k,end,start,slope,slope)
 z=ankle.z+lift*math.sin(math.pi*k)**1.35
 pitch=.22*math.sin(2*math.pi*k)
 return Vector((x,y,z)),pitch,False

def pose_frame(mode,phase,nominal,cycle,stance,lift):
 ready=mode=='Ready'
 reset()
 # Hips centered above support feet. Drop is determined from limb lengths and reach.
 targets={}
 for side,offset in [('Left',0),('Right',.5)]:
  targets[side]=foot_target(side,phase+offset,nominal,cycle,stance,lift,ready)
 hip_b=arm.pose.bones['Hips']
 hips=rest['Hips'].translation.copy()
 hips.x+=0 if ready else 1.15*math.sin(2*math.pi*phase)
 hips.y-=2.0 if ready else 3.5
 # A bent shooter stance, with a gentle twice-per-cycle pelvis bounce.
 preferred=hips.z-(6.0 if ready else (11.8 if mode=='Walk' else 15.0))
 preferred+=.25*math.sin(2*math.pi*phase) if ready else (1.0 if mode=='Walk' else 1.7)*math.cos(4*math.pi*phase)
 permitted=preferred
 for side,(target,pitch,support) in targets.items():
  leg=legs[side];base=leg['h'][0];offset=base-rest['Hips'].translation
  horizontal=math.hypot(target.x-(hips.x+offset.x),target.y-(hips.y+offset.y))
  reach=sum(leg['lengths'])*.975
  maxz=target.z+math.sqrt(max(1,reach*reach-horizontal*horizontal))-offset.z
  permitted=min(permitted,maxz)
 hips.z=permitted
 # This world location sets root motion only in a tiny cyclic bob, no net translation.
 hip_b.matrix=Matrix.Translation(hips)@rest['Hips'].to_quaternion().to_matrix().to_4x4()
 update()
 # Torso leans forward a little without forcing the pelvis and legs off their planted targets.
 spine='Spine01' if 'Spine01' in rest else 'Spine'
 lean=(.055 if ready else (.085 if mode=='Walk' else .12))
 set_world_bone(spine,Quaternion((1,0,0),lean)@rest[spine].to_quaternion())
 reach_error={}
 for side,(target,pitch,support) in targets.items():
  reach_error[side]=solve_leg(side,target,pitch)
 # Measure actual skinned boot soles and adjust ankle targets so stance is physically at ground.
 for _ in range(2):
  mins=mesh_soles()
  for side,(target,pitch,support) in targets.items():
   # Swing foot follows its intended lift; at heel-strike and toe-off all points touch the ground.
   desirable=0.25 if support else max(.25,target.z-legs[side]['h'][2].z)
   correction=desirable-mins[side]
   if abs(correction)>.13:
    adjusted=arm.pose.bones[legs[side]['n'][2]].head.copy()
    adjusted.z+=correction
    reach_error[side]=solve_leg(side,adjusted,pitch)
 # Fixed tactical grip, independent of stride. Head looks forwards, shoulders settle with subtle breathing.
 aim_direction('RightArm',(-.18,-.58,-.80))
 aim_direction('RightForeArm',(.63,-.74,.19))
 aim_direction('RightHand',(.26,-.95,.05))
 aim_direction('LeftArm',(.14,-.72,-.68))
 aim_direction('LeftForeArm',(-.67,-.74,.08))
 aim_direction('LeftHand',(-.33,-.94,.08))
 mins=mesh_soles()
 report={}
 for side,(_,_,support) in targets.items():
  f=arm.pose.bones[legs[side]['n'][2]]
  report[side]={'support':support,'ankle_cm':list(f.head),'sole_z_cm':mins[side],'reach_error_cm':reach_error[side]}
 return report

tracks=[];summary={}
def bake(mode,frames,nominal,stance,lift):
 cycle=frames/fps
 act=bpy.data.actions.new(mode)
 rows=[]
 arm.animation_data.action=None
 # Bake matrix basis at each frame; values are exact endpoints, no interpolation discontinuity.
 for i in range(frames+1):
  arm.animation_data.action=None
  scene.frame_set(i+1)
  row=pose_frame(mode,(i%frames)/frames,nominal,cycle,stance,lift)
  values={b.name:b.matrix_basis.copy() for b in arm.pose.bones}
  arm.animation_data.action=act
  for b in arm.pose.bones:
   b.rotation_mode='QUATERNION';b.matrix_basis=values[b.name]
   for prop in ['location','rotation_quaternion','scale']:b.keyframe_insert(prop,frame=i+1,group=b.name)
  rows.append(row)
 arm.animation_data.action=None
 track=arm.animation_data.nla_tracks.new();track.name=mode;track.strips.new(mode,1,act);track.mute=True;tracks.append(track)
 planted=[row[side]['sole_z_cm'] for row in rows for side in ['Left','Right'] if row[side]['support']]
 # Frame-to-frame horizontal plant slip for adjacent support frames.
 slip=[]
 if nominal:
  for a,b in zip(rows,rows[1:]):
   for side in ['Left','Right']:
    if a[side]['support'] and b[side]['support']:
     travel=b[side]['ankle_cm'][1]-a[side]['ankle_cm'][1]
     slip.append(travel-nominal*100/fps)
 summary[mode]={'cycle_s':cycle,'nominal_m_s':nominal,'stance_fraction':stance,'blender_support_sole_z_cm_range':[min(planted),max(planted)],'mean_abs_contact_slip_cm_per_frame':sum(map(abs,slip))/len(slip) if slip else 0,'max_abs_contact_slip_cm_per_frame':max(map(abs,slip),default=0),'frame_samples':rows}
 print('BAKED',mode,cycle,'sole_cm',min(planted),max(planted),'slip_cm',summary[mode]['mean_abs_contact_slip_cm_per_frame'],flush=True)
 return track
ready=bake('Ready',30,0,1,0)
walk=bake('Walk',28,1.4,.60,10)
jog=bake('Stride',21,2.8,.48,18)
for tr in tracks:tr.mute=False
for img in bpy.data.images:
 if img.size[0]>1024 or img.size[1]>1024:img.scale(1024,1024)
 if img.source=='FILE':img.pack()
bpy.ops.object.select_all(action='DESELECT');arm.select_set(True);mesh.select_set(True)
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_apply=True,export_image_format='AUTO',export_all_influences=False)
summary['triangles']=len(mesh.data.polygons)
with open(out+'.motion.json','w') as f:json.dump(summary,f,indent=2)
print('EXPORT_SUCCESS',out,flush=True)
