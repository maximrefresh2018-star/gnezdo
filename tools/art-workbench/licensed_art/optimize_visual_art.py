"""Optimize the visible, non-functional exterior artwork for mobile rendering."""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector
r=Path(sys.argv[-1]);bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(r/'candidate-steel.glb'))
obs=[o for o in bpy.context.scene.objects if o.type=='MESH']
def triangles(mesh):
 mesh.calc_loop_triangles();return len(mesh.loop_triangles)
before=sum(triangles(o.data) for o in obs)
for o in obs:
 n=triangles(o.data)
 if n<300:continue
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
 dec=o.modifiers.new('Mobile art simplification','DECIMATE');dec.decimate_type='COLLAPSE';dec.ratio=min(1., max(.22, 200/n))
 bpy.ops.object.modifier_apply(modifier=dec.name)
after=sum(triangles(o.data) for o in obs);print('ART_TRIANGLE_COUNT',before,after,flush=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.export_scene.gltf(filepath=str(r/'candidate-steel-mobile.glb'),export_format='GLB',use_selection=True,export_animations=False,export_apply=True)
scene=bpy.context.scene
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.16,.19,.24,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.65
for pos,power,color,size in [((1,-1.2,1.5),145,(1,.91,.83),1.6),((-1,-.15,.45),90,(.75,.85,1),1.3),((.2,.9,.8),120,(1,.78,.62),.8)]:
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.size=size
bpy.ops.object.camera_add(location=(.38,-1.6,.37));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=1.3;cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();scene.camera=cam
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.render.resolution_x=1200;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.view_settings.view_transform='AgX';scene.render.filepath=str(r/'candidate-steel-mobile.png');bpy.ops.render.render(write_still=True)
