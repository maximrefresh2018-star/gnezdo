import bpy, json, os, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
path=sys.argv[sys.argv.index('--')+1]
bpy.ops.import_scene.gltf(filepath=path)
meshes=[o for o in bpy.data.objects if o.type=='MESH']
triangles=0
for obj in meshes:
    obj.data.calc_loop_triangles()
    triangles+=len(obj.data.loop_triangles)
print('TRANSFER_IMPORT',len(meshes),triangles,len(bpy.data.materials),len(bpy.data.images))
assert len(meshes)>=740 and triangles>=140000 and len(bpy.data.materials)>70
print('TRANSFER_IMPORT_PASS')
