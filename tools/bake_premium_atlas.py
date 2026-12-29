"""Bake the project's own original visual meshes into mobile-friendly atlas derivatives.
Preserve geometry for architecture; simplify only decorative distant character props.
No external assets or operating/functional design data are used.
blender -b -t 5 --python tools/bake_premium_atlas.py -- assets/premium_hotel.glb assets/premium_hotel_atlas.glb 1536 1.0
"""
import bpy,sys,math,time
import numpy as np
from pathlib import Path
src,out,res,ratio=sys.argv[sys.argv.index('--')+1:][:4]
res=int(res);ratio=float(ratio)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(Path(src).resolve()))
bpy.ops.object.select_all(action='DESELECT')
parts=[o for o in bpy.context.scene.objects if o.type=='MESH']
for o in parts:o.select_set(True)
bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
obj=bpy.context.object
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
mesh=obj.data
for mat in obj.data.materials:
    nt=mat.node_tree;bs=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
    for n in list(nt.nodes):
        if n.type=='TEX_IMAGE' and not n.inputs['Vector'].is_linked:
            uv=nt.nodes.new('ShaderNodeUVMap');uv.uv_map=mesh.uv_layers[0].name
            nt.links.new(uv.outputs['UV'],n.inputs['Vector'])
    for link in list(bs.inputs['Metallic'].links):nt.links.remove(link)
    bs.inputs['Metallic'].default_value=0
# Simplify the decorative distance prop before generating atlas islands.
# This keeps the final mesh UVs intact and avoids dark mip borders from
# tiny deleted bevel faces; architecture remains unmodified.
if ratio<1:
    d=obj.modifiers.new('Decorative distance LOD','DECIMATE');d.ratio=ratio
    bpy.ops.object.modifier_apply(modifier=d.name)
    mesh=obj.data
mesh.uv_layers.new(name='Atlas');mesh.uv_layers.active_index=len(mesh.uv_layers)-1
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(72),island_margin=.004,area_weight=.18)
bpy.ops.object.mode_set(mode='OBJECT')
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=6;scene.cycles.use_denoising=False
scene.render.bake.margin=6;scene.render.bake.use_clear=True
color=bpy.data.images.new('atlas_color',width=res,height=res,alpha=True)
for mat in obj.data.materials:
    nt=mat.node_tree;n=nt.nodes.new('ShaderNodeTexImage');n.image=color;nt.nodes.active=n
bpy.ops.object.bake(type='DIFFUSE',pass_filter={'COLOR'})
print('COLOR BAKED',src,flush=True)
# Bake a local AO, not a directional light. Contact shading is visible even on low tier.
ao=bpy.data.images.new('atlas_occlusion',width=res,height=res,alpha=True)
for mat in obj.data.materials:
    nt=mat.node_tree;n=nt.nodes.new('ShaderNodeTexImage');n.image=ao;nt.nodes.active=n
    node=nt.nodes.new('ShaderNodeAmbientOcclusion');node.inputs['Distance'].default_value=.55 if ratio==1 else .13
    em=nt.nodes.new('ShaderNodeEmission');nt.links.new(node.outputs['AO'],em.inputs['Color'])
    output=next(x for x in nt.nodes if x.type=='OUTPUT_MATERIAL')
    nt.links.new(em.outputs[0],output.inputs['Surface'])
bpy.ops.object.bake(type='EMIT')
print('AO BAKED',src,flush=True)
rgb=np.empty(len(color.pixels),dtype=np.float32);color.pixels.foreach_get(rgb)
oc=np.empty(len(ao.pixels),dtype=np.float32);ao.pixels.foreach_get(oc)
rgb=rgb.reshape(-1,4);oc=oc.reshape(-1,4)
rgb[:,:3]*=np.clip(.50+.50*np.power(np.clip(oc[:,:1],0,1),.85),.50,1.0)
rgb[:,3]=1
color.pixels.foreach_set(rgb.reshape(-1))
color.filepath_raw=str(Path(out).resolve())+'.jpg';color.file_format='JPEG';color.save();color.pack()
mat=bpy.data.materials.new('Premium atlas '+Path(src).stem);mat.use_nodes=True
bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.88
n=mat.node_tree.nodes.new('ShaderNodeTexImage');n.image=color
mat.node_tree.links.new(n.outputs['Color'],bs.inputs['Base Color'])
obj.data.materials.clear();obj.data.materials.append(mat)
for p in obj.data.polygons:p.material_index=0
for uv in list(mesh.uv_layers):
    if uv.name!='Atlas':mesh.uv_layers.remove(uv)
mesh.uv_layers.active_index=0
d=obj.modifiers.new('Triangulate','TRIANGULATE');bpy.ops.object.modifier_apply(modifier=d.name)
print('ATLAS_FINAL',src,len(obj.data.polygons),flush=True)
bpy.ops.export_scene.gltf(filepath=str(Path(out).resolve()),export_format='GLB',use_selection=True,export_image_format='JPEG')

# Godot supports two UV channels: retain base UV0 and the generated AO UV1 (or atlas UV0).
sys.path.insert(0,str(Path(__file__).resolve().parent))
from fix_baked_uv_sets import remap
remap(out,False)
