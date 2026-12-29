"""Original cosmetic meshes for Arena; game-space art only, not functional weapons.
Blender -b --python tools/build_emitters.py -- /path/to/assets /path/to/previews
The shapes, seams, rings and fictional light modules are ornamental and nonfunctional.
"""
import bpy, math, sys, os, struct, random
import numpy as np
from mathutils import Vector
from mathutils.noise import noise_vector
OUT, PREVIEW=sys.argv[sys.argv.index('--')+1:][:2]
os.makedirs(OUT,exist_ok=True); os.makedirs(PREVIEW,exist_ok=True)
RNG=np.random.default_rng(18085)
MATS={}
def clear():
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
def image_tex(name, rgb, wear=.035, direction=False):
    # Small art-only pigment sheet: cloth/paint grain with naturally irregular scuffs.
    S=256
    color=np.array(rgb,np.float32)
    y,x=np.mgrid[0:S,0:S].astype(np.float32)
    grain=RNG.normal(0,.015,(S,S))
    broad=.015*np.sin(x*.035+1.4*np.sin(y*.045))+.009*np.cos(y*.11+x*.033)
    if direction:broad+=.007*np.sin(x*1.72)+.005*np.sin(x*.52)
    variation=grain+broad
    tex=np.clip(color+variation[:,:,None],0,1)
    for i in range(54):
        sx=int(RNG.integers(0,S-1));sy=int(RNG.integers(0,S-1));n=int(RNG.integers(2,13))
        slope=float(RNG.uniform(-.25,.25));d=float(RNG.uniform(.015,wear))*(-1 if i%4==0 else 1)
        for t in range(n):
            tx=(sx+t)%S;ty=int(sy+t*slope)%S
            tex[ty,tx]=np.clip(tex[ty,tx]+d,0,1)
    im=bpy.data.images.new(name+' pigment',width=S,height=S,alpha=True)
    pixels=np.empty((S,S,4),dtype=np.float32);pixels[:,:,:3]=tex;pixels[:,:,3]=1
    im.pixels.foreach_set(pixels.reshape(-1));im.pack()
    return im

def material(name,rgb,rough,metal,grain=True,emission=0):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*rgb,1)
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*rgb,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    if grain:
        node=m.node_tree.nodes.new('ShaderNodeTexImage');node.image=image_tex(name,rgb,wear=.075 if "enamel" in name else .045,direction=("alloy" in name));m.node_tree.links.new(node.outputs['Color'],p.inputs['Base Color'])
    if emission:
        p.inputs['Emission Color'].default_value=(*rgb,1);p.inputs['Emission Strength'].default_value=emission
    MATS[name]=m;return m
GRAPH=material('Charcoal anodized alloy',(.071,.088,.096),.44,.38)
DARK=material('Obsidian elastomer',(.039,.046,.054),.82,.05)
SIL=material('Warm worn ivory enamel',(.64,.62,.55),.48,.24)
COPPER=material('Copper-orange weathered enamel',(.60,.17,.041),.43,.27)
METAL=material('Brushed exposed alloy',(.24,.28,.30),.33,.68)
TEAL=material('Cyan ceramic status strip',(.027,.42,.49),.30,.12,False,.45)
LABEL=material('Faded cream print',(.71,.69,.60),.62,.0,False)

def finish(o,name,mat):
    o.name=name;o.data.materials.append(mat);return o

def bevel(o,amount=.005,segments=2):
    if amount>0:
        b=o.modifiers.new('Art edge bevel','BEVEL');b.width=amount;b.segments=segments;b.affect='EDGES';b.limit_method='ANGLE';b.angle_limit=.25
        bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=b.name)
    n=o.modifiers.new('Weighted art normals','WEIGHTED_NORMAL');n.keep_sharp=True
    bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=n.name)
    return o

def box(name,p,d,mat,bev=.004,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p,rotation=rot);o=bpy.context.object;o.dimensions=d
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    bevel(o,min(bev,min(d)*.32),2);return finish(o,name,mat)

def loft(name,sections,mat,cut=.30,bev=.0035):
    # Lofted, chamfered hard-surface panels. Sections are visible art silhouette only.
    v=[]
    for y,hw,bottom,top in sections:
        c=hw*cut;dz=(top-bottom)*cut*.7
        v.extend([( -hw+c,y,bottom), (hw-c,y,bottom),(hw,y,bottom+dz),(hw,y,top-dz),(hw-c,y,top),(-hw+c,y,top),(-hw,y,top-dz),(-hw,y,bottom+dz)])
    f=[tuple(reversed(range(8)))]
    for i in range(len(sections)-1):
        for j in range(8):f.append((i*8+j,i*8+(j+1)%8,(i+1)*8+(j+1)%8,(i+1)*8+j))
    f.append(tuple(range((len(sections)-1)*8,len(sections)*8)))
    me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update()
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.select_set(True);bpy.context.view_layer.objects.active=o
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    boxuv(o);bevel(o,bev,1);finish(o,name,mat);o.select_set(False);return o

def boxuv(o):
    mesh=o.data
    if not mesh.uv_layers:mesh.uv_layers.new(name='Art UV')
    uv=mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n=poly.normal;axis=max(range(3),key=lambda i:abs(n[i]))
        for li in poly.loop_indices:
            p=mesh.vertices[mesh.loops[li].vertex_index].co
            if axis==0:a,b=p.y,p.z
            elif axis==1:a,b=p.x,p.z
            else:a,b=p.x,p.y
            uv[li].uv=((a*4.3+.5)%1,(b*4.3+.5)%1)

def sidepanel(name,x,profile,thick,mat):
    # Thin sculpted accent shell, silhouette based only on the art concept.
    a=x-thick/2;b=x+thick/2;n=len(profile)
    v=[(a,y,z) for y,z in profile]+[(b,y,z) for y,z in profile]
    f=[tuple(reversed(range(n))),tuple(range(n,n*2))]
    for i in range(n):f.append((i,(i+1)%n,(i+1)%n+n,i+n))
    me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update()
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.select_set(True);bpy.context.view_layer.objects.active=o
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    boxuv(o);bevel(o,min(.0025,thick*.3),1);finish(o,name,mat);o.select_set(False);return o

def cylinder(name,pos,r,length,mat,axis='Y',n=16,bev=.002):
    rot=(math.pi/2,0,0) if axis=='Y' else (0,math.pi/2,0) if axis=='X' else (0,0,0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=length,location=pos,rotation=rot)
    o=bpy.context.object;bevel(o,bev,1)
    for poly in o.data.polygons:poly.use_smooth=len(poly.vertices)==4 and abs(poly.normal.z)<.5
    return finish(o,name,mat)

def optic_ring(name,pos,outer,inner,depth,mat,n=24):
    # Decorative open ring like a futuristic interface frame; no real-optics model.
    x,y,z=pos
    vs=[]
    for yy,r in [(y-depth/2,outer),(y+depth/2,outer),(y-depth/2,inner),(y+depth/2,inner)]:
        for i in range(n):
            t=math.pi*2*i/n;vs.append((x+r*math.cos(t),yy,z+r*math.sin(t)))
    ff=[]
    for i in range(n):
        j=(i+1)%n
        ff.extend([(i,j,n+j,n+i),(2*n+i,3*n+i,3*n+j,2*n+j),(i,2*n+i,2*n+j,j),(n+i,n+j,3*n+j,3*n+i)])
    me=bpy.data.meshes.new(name);me.from_pydata(vs,[],ff);me.update()
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.select_set(True);bpy.context.view_layer.objects.active=o
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    boxuv(o);bevel(o,.0017,1);finish(o,name,mat);o.select_set(False)
    return o

def emblem(name,side,y,z,x=.112,scale=.020):
    # A fictional triangle-chevron brand mark on the exterior surface.
    p=[(y,z+scale),(y-scale*.72,z-scale*.60),(y+scale*.72,z-scale*.60)]
    sidepanel(name,side*x,p,.0015,LABEL)

def label(text,side,y,z,x=.111,size=.022):
    # Nonfunctional stencilled game skin serial; convert to actual geometry.
    data=bpy.data.curves.new('Fictional skin marking','FONT');data.body=text;data.align_x='CENTER';data.align_y='CENTER';data.size=size;data.extrude=0
    o=bpy.data.objects.new(text,data);bpy.context.collection.objects.link(o);o.location=(side*x,y,z)
    # Plane local +Z outward, X along body, Y up. Rotate around global Z then X.
    o.rotation_euler=(math.pi/2,0,side*math.pi/2)
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o=bpy.context.object;finish(o,text,LABEL);o.select_set(False)

def score_side(side,ys,z,x,profile='stripe'):
    for idx,y in enumerate(ys):
        if profile=='stripe':
            box('Etched contrasting line',(side*x,y,z),(.004,.012,.034),METAL,.0018,(side*.20,0,0))
        else:
            box('Glow decorative register',(side*x,y,z),(.004,.027,.014),TEAL,.0016)

def finger_hold():
    # Keep visual handholding anchor compatible with existing animated gloves.
    loft('Curved glove rest',[(-.01,.050,-.282,-.096),(.075,.052,-.288,-.094),(.16,.047,-.277,-.108),(.19,.035,-.229,-.104)],DARK,.45,.008)
    for j in range(3):
        box('Fine elastomer grip detail',(0,.158,-.252+j*.035),(.084,.017,.007),GRAPH,.0018)
    # broad palm cover, under the central front shell.
    loft('Fore-hand soft inset',[(-.37,.046,-.139,-.047),(-.32,.072,-.157,-.047),(-.15,.090,-.158,-.043),(-.08,.063,-.143,-.044)],DARK,.34,.005)

def rear_plate(y=.31,w=.098,z=-.015):
    loft('Rear protective shell',[(y-.10,w*.78,z-.107,z+.065),(y-.047,w,z-.122,z+.090),(y+.01,w*.95,z-.117,z+.076)],GRAPH,.36,.005)
    box('Rear elastomer face',(0,y+.016,z-.010),(w*1.77,.018,.174),DARK,.008)

def carbine():
    # Long stepped plates and fine material breaks, orange accent concentrated in rear.
    loft('Graphite core',[(-.60,.062,-.066,.070),(-.53,.088,-.093,.110),(-.38,.092,-.088,.119),(-.10,.104,-.098,.124),(.12,.115,-.111,.118),(.245,.085,-.110,.095)],GRAPH,.27,.005)
    loft('Sculpted top half-shell',[(-.53,.067,.033,.114),(-.40,.085,.039,.135),(-.16,.101,.060,.155),(.005,.102,.069,.153),(.075,.090,.048,.119)],SIL,.35,.006)
    loft('Rear copper accent plate',[(.074,.095,.044,.123),(.122,.114,.041,.159),(.211,.090,.039,.127),(.267,.069,.020,.096)],COPPER,.33,.007)
    loft('Lower fascia',[(-.47,.067,-.120,-.050),(-.33,.091,-.147,-.053),(-.064,.101,-.129,-.054),(.003,.084,-.110,-.06)],METAL,.37,.004)
    loft('Terminal ornament',[(-.67,.048,-.055,.052),(-.655,.061,-.067,.067),(-.58,.073,-.077,.080),(-.555,.080,-.082,.085)],GRAPH,.22,.006)
    cylinder('Terminal ceramic button',(0,-.674,-.006),.043,.009,TEAL,n=20)
    # Fine side panels / layered surface trims.
    for s in [-1,1]:
        sidepanel('Ivory inset panel',s*.105,[(-.33,-.01),(-.26,.085),(-.085,.10),(-.032,.025),(-.125,-.025),(-.31,-.033)],.013,SIL)
        sidepanel('Copper armor stripe',s*.118,[(.006,-.03),(.048,.074),(.111,.103),(.198,.060),(.151,-.061),(.057,-.054)],.012,COPPER)
        sidepanel('Dark rim detail',s*.104,[(-.44,-.027),(-.33,.011),(-.14,.005),(-.10,-.035),(-.16,-.077),(-.39,-.07)],.007,DARK)
        score_side(s,[-.39,-.35,-.31,-.27,-.23],-.036,.109)
        box('Status color inset',(s*.117,.022,.035),(.006,.057,.024),TEAL,.002,(0,0,0))
        emblem('Skin triangular logo',s,.114,.045,.125,.024)
        for y,z,x in [(-.20,.054,.113),(-.43,.045,.087),(.19,-.065,.104)]:cylinder('External decorative coin',(s*x,y,z),.008,.004,METAL,'X',10,.0006)
    finger_hold();rear_plate(.31,.086)
    # Thin articulated looking shell at the top, with a large open decorative aperture.
    loft('Low ribbed upper spine',[(-.40,.037,.135,.158),(-.34,.051,.138,.169),(.11,.057,.135,.164),(.19,.036,.116,.139)],DARK,.27,.003)
    for y in [-.31,-.27,-.23,-.19,-.15,-.11,-.07]:box('Upper rib detail',(0,y,.169),(.099,.018,.013),METAL,.002)
    box('Interface foot',(0,.105,.174),(.106,.133,.036),GRAPH,.004)
    optic_ring('Open rear interface frame',(0,.105,.240),.064,.045,.065,GRAPH,8)
    optic_ring('Copper visor trim',(0,.143,.240),.064,.055,.014,COPPER,8)
    return 'carbine'

def close():
    # Short, broad-bodied silhouette; separate palette with weathered metal cheeks.
    loft('Wide central body',[(-.46,.092,-.077,.084),(-.40,.125,-.124,.122),(-.22,.131,-.121,.134),(.075,.113,-.103,.118),(.22,.086,-.091,.082)],GRAPH,.30,.008)
    loft('Shell top',[(-.405,.098,.045,.118),(-.30,.123,.048,.153),(-.17,.132,.065,.166),(.015,.102,.060,.146),(.08,.079,.031,.106)],SIL,.37,.006)
    loft('Flat decorative cap',[(-.49,.065,-.066,.067),(-.475,.081,-.084,.078),(-.39,.11,-.091,.095)],METAL,.30,.007)
    # Recessed luminous ornamental end face.
    optic_ring('Outer ornament ring',(0,-.493,-.006),.054,.036,.025,DARK,12)
    cylinder('Inset decorative status plate',(0,-.508,-.006),.032,.006,TEAL,n=12)
    loft('Curved power skin',[(-.28,.101,-.16,-.075),(-.19,.128,-.19,-.079),(.015,.109,-.164,-.056),(.073,.073,-.12,-.056)],COPPER,.42,.006)
    for s in [-1,1]:
        sidepanel('Sculpted dark cheek',s*.135,[(-.36,-.030),(-.30,.080),(-.16,.098),(-.08,.023),(-.11,-.057),(-.29,-.081)],.015,DARK)
        for y in [-.289,-.255,-.220,-.185]:
            box('Fine ornamental groove',(s*.145,y,.018),(.005,.013,.052),METAL,.002,rot=(s*.30,0,0))
        sidepanel('Ivory side accent',s*.122,[(.008,.024),(.065,.065),(.167,.052),(.139,-.067),(.056,-.056)],.012,SIL)
        score_side(s,[-.28,-.235,-.19],-.105,.13,'glow')
        emblem('Short prop mark',s,.092,-.005,.13,.021)
    rear_plate(.245,.095);finger_hold()
    # Low-profile interface with a clear notch; compact silhouette.
    box('Notch plinth',(0,.05,.158),(.142,.088,.026),GRAPH,.005)
    for s in [-1,1]:box('Notch side cheek',(s*.048,.05,.192),(.027,.067,.042),METAL,.004)
    box('Low cap front',(0,-.34,.161),(.032,.024,.021),COPPER,.003)
    return 'close'

def precision():
    # Slim long precision silhouette with a large ornamental cylindrical viewer.
    loft('Long thin core',[(-.71,.045,-.066,.045),(-.65,.063,-.084,.063),(-.46,.073,-.090,.090),(-.22,.091,-.104,.106),(.065,.091,-.103,.098),(.23,.071,-.101,.062)],GRAPH,.3,.004)
    loft('Sculpted ivory receiver skin',[(-.48,.072,.020,.099),(-.25,.090,.033,.125),(-.09,.095,.046,.133),(.12,.092,.032,.106),(.19,.073,.02,.08)],SIL,.35,.006)
    loft('Long front ornamental spine',[(-.72,.035,-.026,.036),(-.63,.042,-.030,.053),(-.45,.058,-.043,.065),(-.36,.063,-.051,.075)],METAL,.31,.004)
    loft('Terminal ornament',[(-.77,.039,-.05,.05),(-.755,.052,-.062,.062),(-.69,.06,-.068,.068),(-.665,.063,-.067,.065)],DARK,.25,.004)
    cylinder('Ceramic end emblem',(0,-.777,.004),.027,.007,TEAL,n=16)
    finger_hold();rear_plate(.31,.071)
    for s in [-1,1]:
        sidepanel('Textured copper side plate',s*.097,[(-.23,-.053),(-.184,.054),(-.07,.073),(.055,.016),(.046,-.071),(-.115,-.077)],.009,COPPER)
        sidepanel('Dark lower inset',s*.080,[(-.42,-.033),(-.32,.031),(-.24,.037),(-.235,-.042),(-.30,-.064),(-.39,-.056)],.007,DARK)
        score_side(s,[-.387,-.349,-.311,-.273],-.012,.088)
        box('Side status panel',(s*.104,.027,.013),(.005,.043,.018),TEAL,.0018)
        emblem('Precision skin emblem',s,-.11,.015,.106,.019)
    box('Viewer base',(0,.01,.141),(.084,.265,.027),GRAPH,.004)
    # Decorative nonfunctional cylindrical visual body (not real optical internals).
    cylinder('Viewer main cosmetic casing',(0,.005,.222),.064,.245,GRAPH,n=24)
    cylinder('Viewer rear flared casing',(0,.139,.222),.077,.032,DARK,n=24)
    cylinder('Viewer front flared casing',(0,-.148,.222),.078,.057,DARK,n=24)
    optic_ring('Viewer ornamental rear lip',(0,.167,.222),.076,.054,.022,METAL,24)
    optic_ring('Viewer ornamental front lip',(0,-.184,.222),.073,.052,.022,METAL,24)
    # Dark ceramic appearance beneath an embossed outer ring, no actual lens.
    cylinder('Viewer tinted cosmetic badge',(0,.159,.222),.05,.004,DARK,n=24)
    cylinder('Viewer blue reflection accent',(0,.162,.222),.043,.002,TEAL,n=24)
    for y in [-.093,-.036,.068,.107]:optic_ring('Viewer contrasting shell band',(0,y,.222),.066,.061,.014,METAL,20)
    box('Viewer copper mark',(0,-.045,.288),(.042,.046,.009),COPPER,.003)
    return 'precision'

def support():
    # Heavy emitter art: broad asymmetrical battery-like housing and large side accents.
    loft('Heavy deep art core',[(-.64,.077,-.091,.079),(-.52,.118,-.113,.105),(-.29,.129,-.142,.127),(.05,.130,-.128,.128),(.20,.112,-.104,.094)],GRAPH,.29,.007)
    loft('Heavy ivory top cover',[(-.50,.107,.04,.109),(-.34,.125,.056,.152),(-.11,.133,.075,.164),(.065,.129,.068,.154),(.12,.103,.057,.135)],SIL,.25,.006)
    loft('Heavy rear copper shell',[(.08,.122,.039,.153),(.15,.128,.045,.160),(.25,.105,.022,.108)],COPPER,.38,.008)
    loft('Heavy terminal shell',[(-.70,.049,-.056,.063),(-.66,.08,-.091,.079),(-.575,.107,-.113,.104)],DARK,.32,.005)
    optic_ring('Heavy luminous casing',(0,-.707,-.002),.041,.029,.013,METAL,14)
    cylinder('Heavy status face',(0,-.719,-.002),.025,.004,TEAL,n=14)
    # Distinct offset fictional energy panel, intentionally solid decorative assembly.
    loft('Wide lower ornament',[(-.28,.105,-.18,-.087),(-.20,.148,-.224,-.075),(-.07,.151,-.251,-.075),(.051,.114,-.208,-.056)],COPPER,.40,.009)
    for s in [-1,1]:
        sidepanel('Graphite side shell',s*.132,[(-.44,-.044),(-.39,.078),(-.20,.091),(-.052,.035),(-.13,-.087),(-.36,-.087)],.014,DARK)
        score_side(s,[-.39,-.35,-.31,-.27,-.23,-.19],-.03,.144)
        sidepanel('Copper accent stripe',s*.139,[(-.04,-.048),(.02,.076),(.133,.069),(.168,.015),(.121,-.068),(.007,-.072)],.008,COPPER)
        box('Heavy inset status stripe',(s*.144,.026,-.013),(.005,.06,.021),TEAL,.002)
        emblem('Heavy decorative skin icon',s,.095,.022,.148,.023)
    rear_plate(.30,.107);finger_hold()
    box('Heavy upper spine',(0,-.04,.17),(.102,.39,.029),DARK,.004)
    for y in [-.19,-.13,-.07,-.01,.05]:box('Upper accent rib',(0,y,.19),(.107,.025,.014),METAL,.002)
    box('Open interface base',(0,.089,.2),(.111,.104,.035),GRAPH,.004)
    optic_ring('Heavy frame',(0,.089,.267),.066,.047,.061,GRAPH,8)
    optic_ring('Copper frame rim',(0,.124,.267),.066,.057,.016,COPPER,8)
    return 'support'

def merge():
    groups={}
    for o in bpy.context.scene.objects:
        if o.type=='MESH' and o.data.materials:groups.setdefault(o.data.materials[0].name,[]).append(o)
    for name,objs in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        if len(objs)>1:bpy.ops.object.join()
        ob=objs[0];ob.name=name
    bpy.ops.object.select_all(action='DESELECT')
    for o in bpy.context.scene.objects:
        if o.type=='MESH':o.select_set(True)
    # Apply consistent world origin for all groups; no exaggerated transform.
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    return sum(len(o.data.loop_triangles) for o in bpy.context.scene.objects if o.type=='MESH')

def setup_render(name):
    scene=bpy.context.scene
    scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
    scene.render.resolution_x=850;scene.render.resolution_y=480;scene.render.resolution_percentage=100
    scene.world.color=(.16,.16,.16)
    for loc,power,color,size in [((2,-2,3),470,(1,.86,.72),3),((-2,1.3,1.6),380,(.76,.86,1),2.6),((0,2,2.4),230,(1.0,.95,.9),2.0)]:
        bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.color=color;l.data.shape='DISK';l.data.size=size
        l.rotation_euler=(Vector((0,-.1,0))-l.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add(location=(1.52,1.1,1.05));cam=bpy.context.object
    cam.rotation_euler=(Vector((0,-.15,.0))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=1.35;scene.camera=cam
    scene.render.filepath=os.path.join(PREVIEW,name+'-product.png');bpy.ops.render.render(write_still=True)
    # A real viewmodel framing render with the project's existing gloves, proportionally aligned.
    arms=os.path.join(OUT,'view_arms.glb')
    if os.path.exists(arms):bpy.ops.import_scene.gltf(filepath=arms)
    cam.location=(.43,.72,.34);cam.rotation_euler=Vector((0,-1,-.035)).to_track_quat('-Z','Y').to_euler();cam.data.type='PERSP';cam.data.lens=18
    scene.render.filepath=os.path.join(PREVIEW,name+'-firstperson.png');bpy.ops.render.render(write_still=True)

for maker in [carbine,close,precision,support]:
    clear()
    if '--preview-only' in sys.argv:
        name=maker.__name__
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT,'emitter_'+name+'.glb'))
        setup_render(name)
        continue
    name=maker();tri=merge()
    print('MODEL',name,'TRIANGLES',tri,'DRAW_GROUPS',len([o for o in bpy.context.scene.objects if o.type=='MESH']),flush=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,'emitter_'+name+'.glb'),export_format='GLB',use_selection=True,export_image_format='AUTO',export_apply=True)
    setup_render(name)
