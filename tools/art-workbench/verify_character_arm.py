"""Reimport the interchange art and validate the neutral attachment in motion."""
import bpy,sys,math
from pathlib import Path
from mathutils import Quaternion,Vector
r=Path(sys.argv[-1]);bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(r/'character-arm-bind.glb'))
bpy.context.view_layer.update()
s=bpy.data.objects['CharacterSleevesRig']
pairs=[]
for side,prefix in [('L','Left'),('R','Right')]:
    g=bpy.data.objects['CharacterGloveRig_'+side]
    assert g.parent==s and g.parent_bone==prefix+'Hand'
    assert len(g.pose.bones)==26
    cuff=bpy.data.objects['Tailored wrist cuff '+side]
    assert cuff.parent==s and cuff.parent_bone==prefix+'ForeArm'
    pairs.append((s.pose.bones[prefix+'ForeArm'],s.pose.bones[prefix+'Hand'],g,g.pose.bones['Wrist_'+side]))
base=[f.matrix_basis.copy() for f,*_ in pairs]
max_gap=0.0
max_length_error=0.0
for step in range(25):
    a=math.sin(2*math.pi*step/24)*.30
    for (f,_,_,_),m in zip(pairs,base):
        f.matrix_basis=m@Quaternion((1,0,0),a).to_matrix().to_4x4()
    bpy.context.view_layer.update()
    for f,h,g,b in pairs:
        gap=((s.matrix_world@h.head)-(g.matrix_world@b.head)).length
        length_error=abs((h.head-f.head).length-(h.bone.head_local-f.bone.head_local).length)
        max_gap=max(max_gap,gap);max_length_error=max(max_length_error,length_error)
        assert gap<.0005,(step,gap)
        assert length_error<.0005,(step,length_error)
for (f,*_),m in zip(pairs,base):f.matrix_basis=m
bpy.context.view_layer.update()
print('CHARACTER_ART_ROUNDTRIP_PASS',25,'max_wrist_gap_m',max_gap,'max_forearm_length_error_m',max_length_error,flush=True)
scene=bpy.context.scene
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.16,.19,.24,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.65
for pos,power,size in [((.45,-1,1.3),130,1.6),((-1,-.15,.45),90,1.3),((.2,.9,.8),120,.8)]:
    bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.size=size
bpy.ops.object.camera_add(location=(1.6,-.55,.3));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=1.12;cam.rotation_euler=(Vector((0,.06,.025))-cam.location).to_track_quat('-Z','Y').to_euler();scene.camera=cam
scene.render.engine='CYCLES';scene.cycles.samples=20;scene.cycles.use_denoising=False;scene.render.resolution_x=1000;scene.render.resolution_y=680;scene.render.resolution_percentage=100;scene.view_settings.view_transform='AgX';scene.render.filepath=str(r/'character-arm-roundtrip.png');bpy.ops.render.render(write_still=True)
# First-person neutral silhouette check. The camera deliberately excludes
# the cut shoulder ends. No map, HUD, prop, or match simulation is loaded.
cam.data.type='PERSP';cam.data.sensor_fit='VERTICAL';cam.data.angle_y=math.radians(60)
cam.location=(0,.24,.34);cam.rotation_euler=Vector((0,-1,-.38)).to_track_quat('-Z','Y').to_euler()
scene.render.resolution_x=1280;scene.render.resolution_y=576
scene.render.filepath=str(r/'character-arm-firstperson.png');bpy.ops.render.render(write_still=True)
