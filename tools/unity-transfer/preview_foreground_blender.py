"""Offline material/geometry preview of the actual Unity transfer, not Unity.
Usage: blender -b -P tools/unity-transfer/preview_foreground_blender.py -- <Transfer> <output.png>
No Unity license or build minutes are required. Uses the exact transfer meshes,
palette, camera transform, rigged character poses and world geometry.
"""
import bpy, math, sys, json
from pathlib import Path
from mathutils import Vector, Matrix, Euler
folder,output=map(Path,sys.argv[sys.argv.index('--')+1:][:2])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
scene=bpy.context.scene
def imp(path):
    before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(path));return list(set(bpy.data.objects)-before)
def place(obs,mat):
    for o in obs:
        if o.parent not in obs:o.matrix_world=mat@o.matrix_world
C=Matrix(((-1,0,0),(0,0,-1),(0,1,0))).to_4x4()
obs=imp(folder/'CopperCrossingWorld.gltf')
assert len([o for o in obs if o.type=='MESH'])>=740
# Unity's reference camera pose and first-person local transform.
cam_pos=Vector((-3,-9,1.72));cam_fwd=Vector((math.sin(.30)*math.cos(.025),math.cos(.30)*math.cos(.025),math.sin(.025)))
bpy.ops.object.camera_add(location=cam_pos);cam=bpy.context.object
cam.rotation_euler=cam_fwd.to_track_quat('-Z','Y').to_euler()
cam.data.sensor_fit='VERTICAL';cam.data.angle_y=math.radians(60);cam.data.clip_start=.04;cam.data.clip_end=96;scene.camera=cam
base=Vector((0,-1,0)).to_track_quat('-Z','Y').to_matrix().to_4x4()
T=Matrix.Translation(Vector((.39,-.23,.84)))@Matrix.Rotation(math.radians(-16),4,'Y')@Matrix.Translation(Vector((0,0,.08)))@Matrix.Scale(.88,4)
bpy.context.view_layer.update()
F=cam.matrix_world@base.inverted()@C@T@C.inverted()
for f in ('emitter_carbine_v3_ao.gltf','view_arms_v3_ao.gltf'):
    place(imp(folder/'FictionalProps'/f),F)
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
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
scene.render.resolution_x=1440;scene.render.resolution_y=648;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG';scene.render.filepath=str(output.resolve())
scene.view_settings.view_transform='AgX';bpy.ops.render.render(write_still=True)
print('TRANSFER_PREVIEW_SAVED',str(output))
