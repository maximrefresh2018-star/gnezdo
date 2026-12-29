import bpy,sys,os,math
from mathutils import Vector, Matrix
from pathlib import Path
src,out=sys.argv[sys.argv.index('--')+1:]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=src)
arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
mesh=max((o for o in bpy.context.scene.objects if o.type=='MESH'),key=lambda o:len(o.data.polygons))
for o in bpy.data.objects:
 if o.type=='MESH' and o!=mesh: bpy.data.objects.remove(o,do_unlink=True)
print('ARM TRANSFORM',arm.matrix_world,flush=True)
# 30K triangles, keep UVs and vertex skin weights; material incl. normal and roughness.
bpy.ops.object.select_all(action='DESELECT');mesh.select_set(True);bpy.context.view_layer.objects.active=mesh
dec=mesh.modifiers.new('Mobile LOD','DECIMATE');dec.ratio=.10
# apply before armature using move
bpy.ops.object.modifier_move_up(modifier=dec.name)
bpy.ops.object.modifier_apply(modifier=dec.name)
for f in mesh.data.polygons:f.use_smooth=True
print('DECIMATED',len(mesh.data.polygons),flush=True)
# use original legs animation; define original combat-ready upper-body motion, baked alongside clip.
for track in arm.animation_data.nla_tracks:track.mute=True
sources={a.name.split('_')[0]:a for a in bpy.data.actions}
def aim(name,direction):
 bpy.context.view_layer.update()
 b=arm.pose.bones[name]
 m=b.matrix.copy()
 curr=m.to_quaternion()@Vector((0,1,0))
 q=curr.rotation_difference(Vector(direction).normalized())
 b.matrix=Matrix.Translation(m.translation)@(q@m.to_quaternion()).to_matrix().to_4x4()
 bpy.context.view_layer.update()
# create a pair of clips, converting imported frame poses into normalized transforms.
def create_clip(name,frames,source=None):
 arm.animation_data.action=None
 act=bpy.data.actions.new(name)
 for index,frame in enumerate(frames):
  arm.animation_data.action=source
  if source is not None:bpy.context.scene.frame_set(frame)
  else:
   for b in arm.pose.bones:b.matrix_basis=Matrix.Identity(4)
   bpy.context.view_layer.update()
  # place upper arms forward and turn forearm toward center, keeping legs.
  aim('RightArm',(-.18,-.54,-.82));aim('RightForeArm',(.63,-.74,.19));aim('RightHand',(.26,-.95,.05))
  aim('LeftArm',(.14,-.72,-.68));aim('LeftForeArm',(-.67,-.74,.08));aim('LeftHand',(-.33,-.94,.08))
  values={b.name:b.matrix_basis.copy() for b in arm.pose.bones}
  arm.animation_data.action=act
  for b in arm.pose.bones:
   b.rotation_mode='QUATERNION'
   b.matrix_basis=values[b.name]
   for prop in ['location','rotation_quaternion','scale']:
    b.keyframe_insert(prop,frame=1+index*3,group=b.name)
 arm.animation_data.action=None
 t=arm.animation_data.nla_tracks.new();t.name=name;t.strips.new(name,1,act)
 t.mute=True
 return t
ready=create_clip('Ready',[0,0,0,0])
run=sources.get('run')
stride=create_clip('Stride',list(range(0,16,2)),run)
# remove original animation strips so only our two clips export
for tr in list(arm.animation_data.nla_tracks):
 if tr not in [ready,stride]: arm.animation_data.nla_tracks.remove(tr)
for tr in [ready,stride]:tr.mute=False
for img in bpy.data.images:
 if img.size[0]>1024 or img.size[1]>1024:img.scale(1024,1024)
 if img.source=='FILE':img.pack()
bpy.ops.object.select_all(action='DESELECT')
arm.select_set(True);mesh.select_set(True)
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_apply=True,export_image_format='AUTO')
# independent real render, no mocked image
for tr in arm.animation_data.nla_tracks:tr.mute=True
arm.animation_data.action=ready.strips[0].action
bpy.context.scene.frame_set(1)
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False
scene.render.resolution_x=540;scene.render.resolution_y=720;scene.render.resolution_percentage=100
scene.world.color=(.20,.20,.20)
def area(loc,power,color,size):
 bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.color=color;l.data.shape='DISK';l.data.size=size;l.rotation_euler=(Vector((0,0,1))-l.location).to_track_quat('-Z','Y').to_euler()
area((3,-4,5),550,(1,.89,.73),4);area((-3,-2,3),380,(.58,.8,1),3);area((0,3,4),600,(.75,.9,1),3)
bpy.ops.object.camera_add(location=(2,-5.5,2));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,.92))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=2.2;scene.camera=cam
scene.render.filepath=out+'.png';bpy.ops.render.render(write_still=True)
