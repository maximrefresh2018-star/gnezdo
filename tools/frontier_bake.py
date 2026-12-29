"""Create mobile-oriented baked albedo+AO variants of the credited CC0 structures.

Run in Blender 4.3+: blender -b -t 3 --python tools/frontier_bake.py -- source.glb assets/frontier_saloon_baked.glb saloon
Use channels saloon, hotel, store, wagon, rock. The generated textures derive from credited CC0 sources.
"""
import bpy,sys,os,math,time,random
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pathlib import Path
src,out,channel=sys.argv[sys.argv.index('--')+1:][:3]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=src)
objects=[x for x in bpy.context.scene.objects if x.type=='MESH']
for o in objects:
    bpy.context.view_layer.objects.active=o;o.select_set(True)
bpy.ops.object.join()
obj=bpy.context.object
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
mesh=obj.data
print('SOURCE',obj.name,len(mesh.polygons),flush=True)
# Preserve deliberate architectural edges via planar dissolve then decimate.
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.remove_doubles(threshold=0.00005);bpy.ops.mesh.dissolve_limited(angle_limit=math.radians(1.3));bpy.ops.object.mode_set(mode='OBJECT')
d=obj.modifiers.new('Mobile geometry','DECIMATE');d.ratio=0.32 if channel in ('saloon','hotel','store') else .18
bpy.ops.object.modifier_apply(modifier=d.name)
# Triangulate once for export and deterministic face sampling.
d=obj.modifiers.new('Triangulate','TRIANGULATE');bpy.ops.object.modifier_apply(modifier=d.name)
mesh=obj.data
print('DECIMATED',channel,len(mesh.polygons),flush=True)
# Source colors, UVs and textures remain. Repaint warmth and worn grain from CC0 assets.
asset_dir=Path(__file__).resolve().parents[1]/'assets'
def new_image(p): return bpy.data.images.load(str(asset_dir/p),check_existing=True)
for mat in list(obj.data.materials):
    if not mat: continue
    mat.use_nodes=True;nt=mat.node_tree;nodes=nt.nodes;links=nt.links
    bs=next((x for x in nodes if x.type=='BSDF_PRINCIPLED'),None)
    if bs is None: continue
    k=mat.name.lower()
    tex=None;color=None
    if 'facade_boards' in k:
        tex={'saloon':'aged_teal.jpg','hotel':'aged_blue.jpg','store':'aged_wood.jpg'}.get(channel,'aged_wood.jpg')
        color=(.85,.78,.70,1)
    elif any(x in k for x in ('side_boards','barrel_wood','crate_wood','sign_board','sign_frame','door_x','bed_wood','bows_x','bed_paint')):
        tex='frontier_wood.jpg';color=(.66,.47,.30,1)
    elif any(x in k for x in ('trim_x','beams','reveal','deck','hoops')):
        tex='frontier_dark.jpg';color=(.67,.51,.36,1)
    elif 'glass' in k:
        color=(.055,.085,.075,1)
    elif 'lamp_glow' in k:
        color=(1.0,.62,.18,1)
    elif 'foundation' in k:
        tex='frontier_wall.jpg';color=(.57,.48,.36,1)
    elif 'curtain' in k or 'accent_red' in k:
        tex='frontier_wall.jpg';color=(.39,.10,.045,1)
    if tex:
        for link in list(bs.inputs['Base Color'].links):links.remove(link)
        uv=nodes.new('ShaderNodeUVMap');uv.uv_map=mesh.uv_layers[0].name
        t=nodes.new('ShaderNodeTexImage');t.image=new_image(tex)
        links.new(uv.outputs['UV'],t.inputs['Vector'])
        mix=nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1;mix.inputs[2].default_value=color
        links.new(t.outputs['Color'],mix.inputs[1]);links.new(mix.outputs[0],bs.inputs['Base Color'])
    elif color:
        for link in list(bs.inputs['Base Color'].links):links.remove(link)
        bs.inputs['Base Color'].default_value=color
    # Ensure imported texture nodes use original UV when new atlas UV becomes active.
    for n in list(nodes):
        if n.type=='TEX_IMAGE' and not n.inputs['Vector'].is_linked:
            uv=nodes.new('ShaderNodeUVMap');uv.uv_map=mesh.uv_layers[0].name;links.new(uv.outputs['UV'],n.inputs['Vector'])
    bs.inputs['Roughness'].default_value=.85
    for link in list(bs.inputs['Metallic'].links):links.remove(link)
    bs.inputs['Metallic'].default_value=0.0
    for link in list(bs.inputs['Alpha'].links):links.remove(link)
    bs.inputs['Alpha'].default_value=1.0
# Bake a single albedo atlas. UV islands reflect actual area and retain original texture density.
mesh.uv_layers.new(name='Atlas')
mesh.uv_layers.active_index=len(mesh.uv_layers)-1
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(70),island_margin=.004,area_weight=0.1)
bpy.ops.object.mode_set(mode='OBJECT')
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=6;scene.cycles.use_denoising=False
scene.render.bake.margin=8
scene.render.bake.use_clear=True
res=1024 if channel in ('saloon','hotel','store') else 768
img=bpy.data.images.new('atlas_color',width=res,height=res,alpha=True)
for mat in obj.data.materials:
    nt=mat.node_tree;n=nt.nodes.new('ShaderNodeTexImage');n.image=img;nt.nodes.active=n
bpy.ops.object.select_all(action='DESELECT');bpy.context.view_layer.objects.active=obj;obj.select_set(True)
scene.render.bake.use_pass_direct=False;scene.render.bake.use_pass_indirect=False;scene.render.bake.use_pass_color=True
bpy.ops.object.bake(type='DIFFUSE',pass_filter={'COLOR'})
print('COLOR BAKED',time.time(),flush=True)
# AO in texture, multiplied into base color; gives contact shadows and inset recesses on low-end GPUs.
ao=bpy.data.images.new('atlas_ao',width=res,height=res,alpha=False)
for mat in obj.data.materials:
    nt=mat.node_tree;n=nt.nodes.new('ShaderNodeTexImage');n.image=ao;nt.nodes.active=n
scene.world.color=(1,1,1)
scene.cycles.samples=8
# AO ray distance controlled by material AO shader bake pass; use local model scale.
bpy.ops.object.bake(type='AO')
print('AO BAKED',time.time(),flush=True)
rgb=np.empty(len(img.pixels),dtype=np.float32);img.pixels.foreach_get(rgb)
oc=np.empty(len(ao.pixels),dtype=np.float32);ao.pixels.foreach_get(oc)
rgb=rgb.reshape(-1,4);oc=oc.reshape(-1,4)
# AO bake linear data and subtle painted warmth; retain readable surfaces in shade.
shade=np.clip(.30+.70*np.power(np.clip(oc[:,:1],0,1),.85),.30,1)
rgb[:,:3]*=shade
rgb[:,3]=1
img.pixels.foreach_set(rgb.reshape(-1))
# Save linear pixels via PNG with standard transform and pack JPEG-independent data.
img.filepath_raw=out+'.png';img.file_format='PNG';img.save()
# Consolidate into ONE opaque material; baked atlas explicitly UV mapped.
mat=bpy.data.materials.new('Frontier baked '+channel);mat.use_nodes=True
bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.88
n=mat.node_tree.nodes.new('ShaderNodeTexImage');n.image=img;img.pack()
mat.node_tree.links.new(n.outputs['Color'],bs.inputs['Base Color'])
obj.data.materials.clear();obj.data.materials.append(mat)
for p in obj.data.polygons:p.material_index=0
# Only new desired UV atlas exported.
for uv in list(mesh.uv_layers):
    if uv.name!='Atlas':mesh.uv_layers.remove(uv)
mesh.uv_layers.active_index=0
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',use_selection=True,export_image_format='AUTO')
print('DONE',out,len(mesh.polygons),flush=True)
