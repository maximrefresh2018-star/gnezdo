"""Generate actual gloved, anatomically modeled first-person arms from CC0 base."""
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix
base,out = sys.argv[sys.argv.index('--')+1:][:2]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=os.path.join(base,'Superhero_Male_FullBody.gltf'))
arm=bpy.data.objects['Armature'];body=bpy.data.objects['SuperHero_Male']
def material(name,c,rough):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1)
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;return m
fabric=material('Slate ripstop',(.045,.085,.12),.89)
glove=material('Graphite glove',(.022,.035,.041),.75)
trim=material('Cuff webbing',(.065,.083,.086),.83)
def aim(name,v):
    bpy.context.view_layer.update()
    b=arm.pose.bones[name];m=b.matrix.copy();q=(m.to_quaternion()@Vector((0,1,0))).rotation_difference(Vector(v).normalized())
    b.matrix=Matrix.Translation(m.translation)@(q@m.to_quaternion()).to_matrix().to_4x4()
    bpy.context.view_layer.update()
pieces=[]
for side,sign,target,fore,hand in [
    ('r',-1,(-.045,.115,-.255),(.25,-.84,.48),(.34,-.16,.93)),
    ('l',1,(.065,-.21,-.135),(-.32,-.84,.44),(-.63,-.44,.63))]:
    for b in arm.pose.bones:b.matrix_basis=Matrix.Identity(4)
    aim('upperarm_'+side,(.26*sign,-.77,.58))
    aim('lowerarm_'+side,fore)
    aim('hand_'+side,hand)
    for finger in ['index','middle','ring','pinky']:
        for j in [1,2,3]:
            p=arm.pose.bones[f'{finger}_{j:02d}_{side}'];p.rotation_mode='XYZ';p.rotation_euler.x=math.radians(42 if j==1 else 48)
    bpy.context.view_layer.update()
    d=body.copy();d.data=body.data.copy();bpy.context.scene.collection.objects.link(d)
    d.data.materials.clear()
    for m in [fabric,glove,trim]:d.data.materials.append(m)
    for p in d.data.polygons:
        c=sum([d.data.vertices[i].co for i in p.vertices],Vector())/len(p.vertices)
        dist=abs(c.x);p.material_index=1 if dist>.708 else 2 if dist>.663 else 0
    bm=bmesh.new();bm.from_mesh(d.data)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.x*sign<.235],context='VERTS')
    bm.to_mesh(d.data);bm.free()
    for v in d.data.vertices:v.co+=v.normal*(.011 if abs(v.co.x)<.70 else .006)
    bpy.context.view_layer.update()
    dg=bpy.context.evaluated_depsgraph_get();ev=d.evaluated_get(dg)
    mesh=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=dg)
    obj=bpy.data.objects.new('Gloved arm '+side,mesh);bpy.context.scene.collection.objects.link(obj)
    delta=Vector(target)-arm.pose.bones['hand_'+side].head
    for v in mesh.vertices:v.co+=delta
    pieces.append(obj);bpy.data.objects.remove(d,do_unlink=True)
bpy.ops.object.select_all(action='DESELECT')
for o in pieces:o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out,'view_arms.glb'),export_format='GLB',use_selection=True)
