"""Visual-only adaptation of SatySaty's CC0 fictional game art.
Use raster maps and exterior meshes only; no gameplay or physical design.
"""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector
r=Path(sys.argv[-2]);variant=sys.argv[-1]
scene=bpy.context.scene
objects=[o for o in bpy.context.view_layer.objects if o.type=='MESH' and o.visible_get() and not o.hide_render]
for o in list(scene.objects):
 if o not in objects:bpy.data.objects.remove(o,do_unlink=True)
bpy.context.view_layer.update()
for m in bpy.data.materials:
 if m.name not in ('canon matel','paint'):continue
 prefix='canon_matel' if m.name=='canon matel' else 'paint'
 m.use_nodes=True;nt=m.node_tree;nt.nodes.clear();out=nt.nodes.new('ShaderNodeOutputMaterial');p=nt.nodes.new('ShaderNodeBsdfPrincipled');nt.links.new(p.outputs['BSDF'],out.inputs['Surface'])
 def image_node(suffix,linear=False,override=None):
  node=nt.nodes.new('ShaderNodeTexImage');name=override or f'{prefix}_{suffix}.png';node.image=bpy.data.images.load(str(r/'maps'/name), check_existing=True)
  if linear:node.image.colorspace_settings.name='Non-Color'
  return node
 c=image_node('Base_Color',override=f'paint_{variant}_Base_Color.png' if prefix=='paint' else None);nt.links.new(c.outputs['Color'],p.inputs['Base Color'])
 n=image_node('Normal_OpenGL',True);norm=nt.nodes.new('ShaderNodeNormalMap');norm.inputs['Strength'].default_value=.8;nt.links.new(n.outputs['Color'],norm.inputs['Color']);nt.links.new(norm.outputs['Normal'],p.inputs['Normal'])
 rough=image_node('Roughness',True);nt.links.new(rough.outputs['Color'],p.inputs['Roughness'])
 metal=image_node('Metallic',True);nt.links.new(metal.outputs['Color'],p.inputs['Metallic'])
 em=image_node('Emissive',True);nt.links.new(em.outputs['Color'],p.inputs['Emission Color']);p.inputs['Emission Strength'].default_value=.16
# Center the complete art silhouette and normalize to an arbitrary studio size.
pts=[o.matrix_world@Vector(v) for o in objects for v in o.bound_box]
lo=Vector([min(v[i] for v in pts) for i in range(3)]);hi=Vector([max(v[i] for v in pts) for i in range(3)])
print("ART_BOUNDS",list(lo),list(hi), "mesh objects",len(objects),flush=True)
ctr=(lo+hi)/2
from mathutils import Matrix
scale=1.1/max(hi-lo)
M=Matrix.Scale(scale,4)@Matrix.Translation(-ctr)
for o in objects:
 if o.parent not in objects:o.matrix_world=M@o.matrix_world
bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for o in objects:o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(r/f'candidate-{variant}.glb'),export_format='GLB',use_selection=True,export_animations=False,export_apply=True)
scene.world=bpy.data.worlds.new('Studio neutral');scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.16,.19,.24,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.65
for pos,power,color,size in [((1,-1.2,1.5),145,(1,.91,.83),1.6),((-1,-.15,.45),90,(.75,.85,1),1.3),((.2,.9,.8),120,(1,.78,.62),.8)]:
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.size=size
# Pick broad visual face using the longest world axis.
axis=max(range(3),key=lambda i:(hi-lo)[i]);campos=(.38,-1.6,.37) if axis==0 else (1.6,-.38,.37)
bpy.ops.object.camera_add(location=campos);cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=1.3;cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();scene.camera=cam
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False;scene.render.resolution_x=1200;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.view_settings.view_transform='AgX';scene.render.filepath=str(r/f'candidate-{variant}.png');bpy.ops.render.render(write_still=True)
