"""Non-functional original stylized game art exterior, studio comparison only.
No physical construction, internal mechanism or gameplay changes.
"""
import bpy,math,sys
from pathlib import Path
from mathutils import Vector
r=Path(sys.argv[-1]);bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
scene=bpy.context.scene
def material(name,col,metal,rough):
 # Original raster surface maps: exportable color, normal and metallic/roughness.
 # They communicate the look of painted and worn game-art surfaces only.
 import numpy as np
 N=512
 seed=sum(ord(c) for c in name)
 rng=np.random.default_rng(seed)
 yy,xx=np.mgrid[0:N,0:N]/N
 from PIL import Image,ImageFilter,ImageDraw
 low=np.asarray(Image.fromarray(np.uint8(rng.random((32,32))*255)).resize((N,N),Image.Resampling.BICUBIC))/255
 fine=rng.normal(0,.026,(N,N))
 scratches=Image.new("L",(N,N),0);d=ImageDraw.Draw(scratches)
 for i in range(165):
  x=int(rng.integers(0,N));y=int(rng.integers(0,N));length=int(rng.integers(10,55))
  d.line((x,y,x+length,y+int(rng.integers(-2,3))),fill=int(rng.integers(25,125)),width=1)
 scratch=np.asarray(scratches)/255
 v=np.clip(.92+.20*(low-.5)+fine+.35*scratch,.35,1.35)
 # Blender expects sRGB for the color texture: convert from the linear palette.
 linear=np.clip(v[...,None]*np.array(col)[None,None,:],0,1)
 srgb=np.where(linear<=.0031308,12.92*linear,1.055*linear**(1/2.4)-.055)
 texdir=r/'fictional-art-textures';texdir.mkdir(exist_ok=True)
 slug=name.lower().replace(" ","-")
 Image.fromarray(np.uint8(np.clip(srgb*255,0,255))).save(texdir/(slug+"-color.png"))
 height=low*.16+fine*.12-scratch*.06
 dx=(np.roll(height,-1,1)-np.roll(height,1,1))*2
 dy=(np.roll(height,-1,0)-np.roll(height,1,0))*2
 normal=np.stack([-dx,-dy,np.ones_like(height)],axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
 Image.fromarray(np.uint8(np.clip((normal*.5+.5)*255,0,255))).save(texdir/(slug+"-normal.png"))
 orm=np.stack([np.full_like(low,1),np.clip(rough+.12*(low-.5)-.08*scratch,0,1),np.full_like(low,metal)],axis=-1)
 Image.fromarray(np.uint8(orm*255)).save(texdir/(slug+"-orm.png"))
 m=bpy.data.materials.new(name);m.use_nodes=True;nt=m.node_tree;p=nt.nodes.get('Principled BSDF')
 def node(suffix,linear=False):
  o=nt.nodes.new('ShaderNodeTexImage');o.image=bpy.data.images.load(str(texdir/(slug+"-"+suffix+".png")))
  if linear:o.image.colorspace_settings.name='Non-Color'
  return o
 c=node('color');nt.links.new(c.outputs['Color'],p.inputs['Base Color'])
 n=node('normal',True);norm=nt.nodes.new('ShaderNodeNormalMap');norm.inputs['Strength'].default_value=.5;nt.links.new(n.outputs['Color'],norm.inputs['Color']);nt.links.new(norm.outputs['Normal'],p.inputs['Normal'])
 orm=node('orm',True);rgb=nt.nodes.new('ShaderNodeSeparateColor');nt.links.new(orm.outputs['Color'],rgb.inputs['Color']);nt.links.new(rgb.outputs['Green'],p.inputs['Roughness']);nt.links.new(rgb.outputs['Blue'],p.inputs['Metallic'])
 return m
graphite=material('Graphite satin',(.043,.047,.05),.48,.46)
slate=material('Blued grey enamel',(.14,.16,.17),.6,.41)
steel=material('Soft alloy accent',(.37,.40,.42),.72,.38)
grip=material('Dark matte coating',(.029,.032,.028),.02,.86)
sand=material('Muted olive panel',(.17,.18,.12),.12,.62)
accent=material('Subtle warm marking',(.32,.23,.09),.12,.56)
def bevel(o,amount):
 b=o.modifiers.new('Art edge highlights','BEVEL');b.width=amount;b.segments=3
 n=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
 for p in o.data.polygons:p.use_smooth=True
def profile(name,outline,depth,mat,x=0,edge=.008):
 # Solid decorative exterior section, arbitrary game art units, no internals.
 vs=[(x+s*depth/2,y,z) for s in (-1,1) for y,z in outline];N=len(outline)
 fs=[tuple(reversed(range(N))),tuple(range(N,2*N))]
 fs.extend((i,(i+1)%N,(i+1)%N+N,i+N) for i in range(N))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(vs,[],fs);mesh.update()
 o=bpy.data.objects.new(name,mesh);scene.collection.objects.link(o);o.data.materials.append(mat)
 bevel(o,edge);return o
def cube(name,loc,dimensions,mat,edge=.006):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=name;o.dimensions=dimensions
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(mat);bevel(o,edge);return o
# Original visual style: a slender stepped shell, clearer negative space,
# layered matte armour, dark worn accents and a distinct rear silhouette.
profile('Main angular outer shell',[(-.27,-.095),(-.28,.075),(-.15,.095),(.15,.077),(.20,.022),(.17,-.066),(.02,-.087)],.105,slate)
profile('Forward sculpted exterior',[(-.54,-.055),(-.55,.055),(-.28,.073),(-.25,.044),(-.27,-.068),(-.47,-.073)],.087,graphite)
profile('Forward highlight panel',[(-.52,.045),(-.47,.07),(-.27,.065),(-.28,.015),(-.50,.005)],.084,steel)
profile('Rear upper sculpted section',[(.13,.052),(.19,.084),(.38,.083),(.43,.03),(.39,.012),(.29,.027),(.17,.01)],.080,graphite)
profile('Rear angular decorative strut',[(.24,.037),(.29,.03),(.39,-.09),(.35,-.10),(.26,-.045)],.060,sand)
profile('Lower central exterior',[(-.04,-.069),(.115,-.063),(.14,-.12),(.08,-.20),(.025,-.18),(-.025,-.12)],.085,grip)
profile('Swept dark lower silhouette',[(.105,-.044),(.172,-.033),(.20,-.15),(.135,-.19),(.115,-.13)],.081,graphite)
# Low-profile decorative upper arc with warm muted details, entirely opaque.
profile('Upper emblem ridge',[(-.19,.083),(-.13,.123),(.03,.121),(.075,.085)],.078,graphite,edge=.004)
profile('Slate accent flank',[(-.20,.025),(-.13,.059),(.045,.054),(.075,.025),(.04,-.006),(-.15,-.017)],.109,sand)
profile('Inset exterior shadow',[(-.25,-.045),(-.10,-.032),(.145,-.038),(.13,-.057),(-.18,-.068)],.112,graphite,edge=.002)
for side in (-1,1):
 for j in range(4):
  cube('Dark exterior stripe',(side*.045,-.40+j*.036,-.018),(.012,.018,.056),grip,.003)
 for j in range(2):
  cube('Small muted marking',(side*.056,.071+j*.027,.031),(.005,.014,.013),accent,.001)
profile('Front sculpted graphite cap',[(-.61,-.028),(-.61,.032),(-.54,.046),(-.53,-.043)],.070,graphite)
profile('Rear dark textured accent',[(.398,.045),(.438,.020),(.438,-.085),(.391,-.105)],.087,grip)
profile('Rear lower outline',[(.25,-.068),(.35,-.083),(.40,-.095),(.38,-.115),(.25,-.105)],.064,graphite)
bpy.ops.object.select_all(action='DESELECT')
for o in list(bpy.data.objects):
 if o.type!='MESH':continue
 bpy.context.view_layer.objects.active=o;o.select_set(True)
 bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.uv.smart_project(island_margin=.025);bpy.ops.object.mode_set(mode='OBJECT');o.select_set(False)
for o in bpy.data.objects:
 if o.type=='MESH':o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(r/'frontier-art-concept.glb'),export_format='GLB',use_selection=True,export_animations=False,export_apply=True)
scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.16,.19,.24,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.65
for pos,power,color,size in [((1,-1.2,1.5),145,(1,.91,.83),1.6),((-1,-.15,.45),90,(.75,.85,1),1.3),((.2,.9,.8),120,(1,.78,.62),.8)]:
 bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler();o.data.energy=power;o.data.size=size
bpy.ops.object.camera_add(location=(1.6,-.55,.3));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=1.30;cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();scene.camera=cam
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False;scene.render.resolution_x=1200;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.view_settings.view_transform='AgX';scene.render.filepath=str(r/'frontier-art-concept.png');bpy.ops.render.render(write_still=True)
