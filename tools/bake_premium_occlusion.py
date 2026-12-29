"""Bake local ambient occlusion into UV2 without sacrificing original authored textures.
All inputs are project-created original decorative scenery.
blender -b -t 5 --python tools/bake_premium_occlusion.py -- source.glb output.glb 2048 .75
"""
import bpy,sys,math,json,struct
from pathlib import Path
src,out,res,dist=sys.argv[sys.argv.index('--')+1:][:4]
src=Path(src).resolve();out=Path(out).resolve();res=int(res);dist=float(dist)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(src))
bpy.ops.object.select_all(action='DESELECT')
parts=[o for o in bpy.context.scene.objects if o.type=='MESH']
for o in parts:o.select_set(True)
bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
obj=bpy.context.object;bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
mesh=obj.data
orig=mesh.uv_layers[0]
mesh.uv_layers.new(name='Local ambient occlusion')
mesh.uv_layers.active_index=len(mesh.uv_layers)-1
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(70),island_margin=.004,area_weight=.18)
bpy.ops.object.mode_set(mode='OBJECT')
# Target UV2 only. The original source art remains bound to UV0.
for u in mesh.uv_layers:u.active_render=(u.name=='Local ambient occlusion')
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=10;scene.cycles.use_denoising=False
scene.render.bake.margin=8;scene.render.bake.use_clear=True
ao=bpy.data.images.new('Local AO',width=res,height=res,alpha=True)
restore=[]
for mat in obj.data.materials:
    nt=mat.node_tree
    output=next(x for x in nt.nodes if x.type=='OUTPUT_MATERIAL')
    old=output.inputs['Surface'].links[0].from_socket
    n=nt.nodes.new('ShaderNodeTexImage');n.image=ao;nt.nodes.active=n
    node=nt.nodes.new('ShaderNodeAmbientOcclusion');node.inputs['Distance'].default_value=dist
    em=nt.nodes.new('ShaderNodeEmission');nt.links.new(node.outputs['AO'],em.inputs['Color'])
    nt.links.new(em.outputs[0],output.inputs['Surface'])
    restore.append((nt,output,old,n,node,em))
bpy.ops.object.bake(type='EMIT')
print('LOCAL AO BAKED',src.name,flush=True)
for nt,output,old,*nodes in restore:
    nt.links.new(old,output.inputs['Surface'])
    for n in nodes:nt.nodes.remove(n)
mesh.uv_layers.active_index=0
mesh.uv_layers[0].active_render=True
ao.filepath_raw=str(out)+'.jpg';ao.file_format='JPEG';ao.save()
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_image_format='AUTO',export_texcoords=True)
# Add standard glTF occlusion texture referencing the second UV map.
data=out.read_bytes();jlen,jtyp=struct.unpack_from('<II',data,12);doc=json.loads(data[20:20+jlen])
off=20+jlen;blen,btyp=struct.unpack_from('<II',data,off);binary=bytearray(data[off+8:off+8+blen])
assert all('TEXCOORD_1' in x['attributes'] for m in doc['meshes'] for x in m['primitives']), 'UV2 not exported'
offset=len(binary);image=Path(str(out)+'.jpg').read_bytes();binary.extend(image)
while len(binary)%4:binary.append(0)
view=len(doc['bufferViews']);doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(image)})
im=len(doc.setdefault('images',[]));doc['images'].append({'bufferView':view,'mimeType':'image/jpeg','name':'local_ambient_occlusion'})
tex=len(doc.setdefault('textures',[]));doc['textures'].append({'source':im})
for mat in doc['materials']:
    mat['occlusionTexture']={'index':tex,'texCoord':1,'strength':.9}
doc['buffers'][0]['byteLength']=len(binary)
chunk=json.dumps(doc,separators=(',',':')).encode()
chunk+=b' '*((-len(chunk))%4)
out.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(chunk)+8+len(binary))+struct.pack('<II',len(chunk),0x4e4f534a)+chunk+struct.pack('<II',len(binary),0x004e4942)+binary)
print('AO_FINAL',out.name,len(binary),len(doc['materials']),flush=True)

# Godot supports two UV channels: retain base UV0 and the generated AO UV1 (or atlas UV0).
sys.path.insert(0,str(Path(__file__).resolve().parent))
from fix_baked_uv_sets import remap
remap(out,True)
