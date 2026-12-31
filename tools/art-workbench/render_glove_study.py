import bpy,math,sys
from mathutils import Vector,Matrix
from pathlib import Path
r=Path(sys.argv[-1]);bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for i,pose in enumerate(['Default_pose','Cup','Hold','Rounded']):
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(r/'hands'/f'L-{pose}.gltf'));obs=list(set(bpy.data.objects)-before)
 for o in obs:
  if o.parent not in obs:o.location.x+=(i-1.5)*.24
# compose four glove shapes from the side in a studio QA panel (not a game preview)
scene=bpy.context.scene
bpy.ops.object.camera_add(location=(0,-1.15,.42));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,.03))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=1.02;scene.camera=cam
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.16,.19,.23,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.65
for pos,power,size in [((0,-.8,1.3),120,1),((-.7,.45,.6),55,.85)]:
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.rotation_euler=(Vector((0,0,0))-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.size=size
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.render.resolution_x=1200;scene.render.resolution_y=480;scene.render.resolution_percentage=100;scene.render.filepath=str(r/'glove-study.png');scene.view_settings.view_transform='AgX';bpy.ops.render.render(write_still=True)
