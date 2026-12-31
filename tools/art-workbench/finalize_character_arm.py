"""Bake the neutral character-only pose into bind pose before interchange."""
import bpy,sys,os
from pathlib import Path
from mathutils import Vector
r=Path(sys.argv[-1])
variant=os.environ.get('COPPER_CHARACTER_VARIANT','arm')
if variant not in ('arm','full'):raise ValueError('Unknown character variant')
bpy.ops.wm.open_mainfile(filepath=str(r/f'character-{variant}-neutral.blend'))
s=bpy.data.objects['CharacterSleevesRig']
rigs=[s]+[bpy.data.objects['CharacterGloveRig_'+side] for side in 'LR']
links=[]
for side in 'LR':
    for name in ['CharacterGloveRig_'+side,'Tailored wrist cuff '+side]:
        o=bpy.data.objects[name]
        links.append((o,o.parent,o.parent_bone,o.matrix_world.copy()))
        world=o.matrix_world.copy()
        o.parent=None;o.matrix_world=world
bpy.context.view_layer.update()
# Freeze the visible neutral vertex coordinates, retaining topology, UVs,
# vertex weights and materials. Then make the displayed rig pose its bind pose.
for rig in rigs:
    meshes=[o for o in bpy.data.objects if o.type=='MESH' and any(m.type=='ARMATURE' and m.object==rig for m in o.modifiers)]
    evaluated={}
    for o in meshes:
        eo=o.evaluated_get(bpy.context.evaluated_depsgraph_get());data=eo.to_mesh()
        assert len(data.vertices)==len(o.data.vertices)
        evaluated[o]=[v.co.copy() for v in data.vertices]
        eo.to_mesh_clear()
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='POSE');bpy.ops.pose.armature_apply(selected=False);bpy.ops.object.mode_set(mode='OBJECT')
    for o,vs in evaluated.items():
        for v,co in zip(o.data.vertices,vs):v.co=co
        o.data.update()
    bpy.context.view_layer.update()
for o,parent,bone,world in links:
    o.parent=parent;o.parent_type='BONE';o.parent_bone=bone;o.matrix_world=world
bpy.context.view_layer.update()
for side,prefix in [('L','Left'),('R','Right')]:
    g=bpy.data.objects['CharacterGloveRig_'+side]
    gap=((s.matrix_world@s.pose.bones[prefix+'Hand'].head)-(g.matrix_world@g.pose.bones['Wrist_'+side].head)).length
    print('BIND_POSE_GAP',side,gap,flush=True)
    assert gap<.0005
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.data.objects:
    if o in rigs or (o.type=='MESH' and ('mesh_Glove_' in o.name or 'Tailored wrist cuff' in o.name or any(m.type=='ARMATURE' and m.object==s for m in o.modifiers))):
        o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(r/f'character-{variant}-bind.glb'),export_format='GLB',use_selection=True,export_animations=False,export_all_influences=False,export_apply=True)
