"""Arena original stylized game-space decorative emitter and glove art pass.
Rebuild: blender -b -t 4 --python tools/refine_emitters.py -- ASSET_DIR PREVIEW_DIR
All geometry is fictional, decorative, solid game art, not a functional device.
Uses the previous original procedural art helper functions.
"""
from pathlib import Path
SOURCE=Path(__file__).with_name('build_emitters.py')
exec(compile(SOURCE.read_text().split('for maker in [carbine,close,precision,support]:')[0],str(SOURCE),'exec'))
import bmesh
from mathutils import Matrix
RNG=np.random.default_rng(850041)

def artist_texture(name,base,style):
    """Seamless original pigment, scratches, paint loss and directional weave."""
    S=512;y,x=np.mgrid[0:S,0:S].astype(np.float32)
    grain=RNG.normal(0,1,(S,S)); broad=(np.sin(x*.021+1.9*np.sin(y*.038)) + .55*np.cos(x*.054-y*.043) + .35*np.sin(x*.12-y*.079+1.8*np.sin(y*.027)))
    speck=(np.sin(x*.37+y*.18)*np.cos(y*.31-x*.081))
    if style=='fabric':
        weave=(np.sin(x*2.9)**5+np.sin(y*2.5)**5)*.013
        val=(.007*grain+.008*broad+.009*speck+weave)
    elif style=='skin':val=.004*grain+.006*broad+.002*speck
    elif style=='metal':val=.006*grain+.018*broad+.014*np.sin(x*1.6+.1*np.sin(y*.5))
    else:val=.012*grain+.021*broad+.011*speck
    tex=np.clip(np.array(base,np.float32)+val[:,:,None],0,1)
    if style in ('paint','metal','graphite'):
      for i in range(420 if style=='paint' else 160):
        xx=int(RNG.integers(0,S));yy=int(RNG.integers(0,S));ln=int(RNG.integers(1,18 if style=='paint' else 10)); slope=RNG.uniform(-.5,.8)
        col=np.array([.18,.18,.16]) if style=='paint' else np.array([.13,.139,.145]); dark=np.array([.025,.027,.03]); chip=(i%4==0 and style=='paint')
        for t in range(ln):
          px=(xx+t)%S;py=int(yy+slope*t)%S
          blend=float(RNG.uniform(.12,.47) if chip else RNG.uniform(.10,.28)); dest=col if chip or i%3==0 else dark
          tex[py,px]=tex[py,px]*(1-blend)+dest*blend
          if chip and t%2==0:tex[(py+1)%S,px]=tex[(py+1)%S,px]*.72+col*.28
    im=bpy.data.images.new(name+' painted surface',width=S,height=S,alpha=False)
    pix=np.ones((S,S,4),np.float32);pix[:,:,:3]=np.clip(tex,0,1);im.pixels.foreach_set(pix.reshape(-1));im.pack();return im

def artmat(name,base,rough,metal,style='paint',emit=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*base,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*base,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    if style:
      tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=artist_texture(name,base,style);m.node_tree.links.new(tex.outputs['Color'],p.inputs['Base Color'])
    if emit:p.inputs['Emission Color'].default_value=(*base,1);p.inputs['Emission Strength'].default_value=emit
    return m
GRAPH=artmat('Graphite forged ceramic',(.048,.053,.058),.72,.15,'graphite')
DARK=artmat('Dark rubberized shell',(.021,.025,.030),.88,.04,'fabric')
SIL=artmat('Ivory weathered ceramic',(.46,.43,.38),.75,.10,'paint')
COPPER=artmat('Copper-orange field enamel',(.42,.111,.023),.70,.12,'paint')
METAL=artmat('Exposed brushed edge metal',(.18,.20,.205),.50,.60,'metal')
TEAL=artmat('Cyan status ceramic',(.023,.36,.42),.42,.12,None,.7)
LABEL=artmat('Warm cream paint detail',(.60,.56,.49),.89,0,None)
AMBER=artmat('Amber luminous ceramic',(.44,.17,.018),.68,.05,None,.7)
GLOVE=artmat('Graphite textile gloves',(.027,.029,.031),.93,0,'fabric')
PAD=artmat('Glove worn palm patches',(.052,.050,.045),.85,0,'fabric')
WEB=artmat('Dark cuff webbing',(.076,.071,.062),.91,0,'fabric')
SKIN=artmat('Natural warm skin under cuff',(.38,.185,.096),.85,0,'skin')
ARMOR=artmat('Burnt orange cuff protection',(.30,.074,.018),.84,.02,'paint')
SLEEVE=artmat('Slate tactical cotton',(.046,.055,.060),.94,0,'fabric')

# Remove prior material placeholders from file; material names remain stable for paint swaps.

def uvs(o,scale=1.5):
    me=o.data
    if not me.uv_layers:me.uv_layers.new(name='Artwork')
    for poly in me.polygons:
      n=poly.normal;axis=max(range(3), key=lambda i: abs(n[i]))
      for li in poly.loop_indices:
        q=me.vertices[me.loops[li].vertex_index].co
        if axis==0:a,b=q.y,q.z
        elif axis==1:a,b=q.x,q.z
        else:a,b=q.x,q.y
        me.uv_layers.active.data[li].uv=(a*scale+.5,b*scale+.5)

def select_mesh(o):
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o

def mesh_art(name,verts,faces,mat,bev=0,smooth=False):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);select_mesh(o)
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(me);bm.free();me.update();uvs(o)
    if bev:bevel(o,bev,1 if bev<.003 else 2)
    for p in me.polygons:p.use_smooth=smooth
    finish(o,name,mat);o.select_set(False);return o

def carved(name,sections,mat,cut=.25,bev=.004):
    """Art-only multi-sectional faceted surface with intentional narrow edge rolloff."""
    vs=[]
    for y,hw,bot,top in sections:
        c=hw*cut;dh=(top-bot)*cut*.7
        vs += [(-hw+c,y,bot),(hw-c,y,bot),(hw,y,bot+dh),(hw,y,top-dh),(hw-c,y,top),(-hw+c,y,top),(-hw,y,top-dh),(-hw,y,bot+dh)]
    ff=[tuple(reversed(range(8)))]
    for i in range(len(sections)-1):
      for j in range(8):ff.append((i*8+j,i*8+(j+1)%8,(i+1)*8+(j+1)%8,(i+1)*8+j))
    ff.append(tuple(range(len(vs)-8,len(vs))))
    return mesh_art(name,vs,ff,mat,bev)

def plate(name,side,x,profile,mat,thick=.009,angle=0):
    """Chamfered silhouette overlay, tilted slightly with surface panels."""
    verts=[];yc=sum(y for y,z in profile)/len(profile);zc=sum(z for y,z in profile)/len(profile)
    for off in [-thick/2,thick/2]:
      verts.extend([(side*(x+off+(y-yc)*angle),y,z) for y,z in profile])
    n=len(profile);faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]
    for i in range(n):faces.append((i,(i+1)%n,(i+1)%n+n,i+n))
    return mesh_art(name,verts,faces,mat,min(.0025,thick*.23))

def frame(name, y, z, w,h, inner_w,inner_h,depth,mat):
    """Decorative eight-sided inset frame (abstract sci-fi art silhouette)."""
    def ring(w,h):
        x=w/2;h=h/2;c=min(x,h)*.35
        return [(-x+c,-h),(x-c,-h),(x,-h+c),(x,h-c),(x-c,h),(-x+c,h),(-x,h-c),(-x,-h+c)]
    vs=[]
    for yy,W,H in [(y-depth/2,w,h),(y+depth/2,w,h),(y-depth/2,inner_w,inner_h),(y+depth/2,inner_w,inner_h)]:vs += [(x,yy,z+zz) for x,zz in ring(W,H)]
    ff=[]
    for i in range(8):
        j=(i+1)%8;ff += [(i,j,8+j,8+i),(16+i,24+i,24+j,16+j),(i,16+i,16+j,j),(8+i,8+j,24+j,24+i)]
    return mesh_art(name,vs,ff,mat,.002)

def wedge_side(name,side,x,y,z,w,h,mat=METAL):
    return plate(name,side,x,[(y-w*.5,z-h*.5),(y+w*.5,z-h*.5),(y+w*.4,z+h*.4),(y-w*.45,z+h*.5)],mat,.0025)

def side_detail(side,center_x,span_start,span_stop,z, count=4):
    for i,y in enumerate(np.linspace(span_start,span_stop,count)):
      wedge_side('Etched decorative notch',side,center_x,float(y),z,.011,.034,DARK)

def logo(side,x,y,z,scale=.023):
    # Hollow triangle mark rather than identical white sticker.
    a=[(y,z+scale),(y-scale*.8,z-scale*.64),(y+scale*.8,z-scale*.64)]
    b=[(y,z+scale*.47),(y-scale*.35,z-scale*.32),(y+scale*.35,z-scale*.32)]
    for i in range(3):plate('Tri-line Arena mark',side,x,[a[i],a[(i+1)%3],b[(i+1)%3],b[i]],LABEL,.0014)

def glove_grip():
    # Shared ergonomic-looking cosmetic outer body and palm rest; no engineering internals.
    carved('Recessed soft hand area',[(-.04,.045,-.248,-.099),(.04,.049,-.285,-.097),(.14,.043,-.272,-.105),(.19,.031,-.214,-.101)],DARK,.36,.005)
    for y in [-.01,.035,.078,.120]:
      box('Soft lower surface ridges',(0,y,-.226),(.085,.021,.016),GRAPH,.003)
    carved('Lower forward decorative grip shell',[(-.36,.047,-.13,-.056),(-.31,.064,-.145,-.05),(-.14,.071,-.150,-.047),(-.07,.06,-.14,-.048)],DARK,.35,.005)

def end_badge(y,z,w=.055):
    # Solid ceramic light ornament visible only on cosmetic models.
    cylinder('Cosmetic alloy seal',(0,y,z),w,.014,METAL,n=16,bev=.0016)
    cylinder('Ceramic color insert',(0,y-.008,z),w*.64,.003,TEAL,n=16,bev=.0007)

def shoulder(y=.31,w=.085):
    carved('Dense dark rear housing',[(y-.11,w*.75,-.091,.077),(y-.06,w,-.112,.092),(y+.005,w*.91,-.122,.073)],GRAPH,.29,.005)
    carved('Darker back pad',[(y-.011,w*.88,-.105,.064),(y+.02,w*.82,-.102,.06)],DARK,.32,.003)
    box('Rear silhouette edge',(0,y-.055,.095),(w*1.4,.07,.020),METAL,.003)

def hero_carbine():
    carved('Main graphite art spine',[(-.64,.058,-.060,.063),(-.60,.078,-.084,.085),(-.50,.091,-.102,.109),(-.33,.101,-.102,.117),(-.11,.103,-.105,.119),(.13,.099,-.104,.112),(.25,.080,-.090,.081)],GRAPH,.22,.005)
    carved('Off-white shoulder body shell',[(-.51,.077,.012,.086),(-.46,.090,.026,.117),(-.32,.106,.035,.133),(-.14,.101,.037,.136),(-.02,.091,.026,.118),(.035,.067,.014,.089)],SIL,.26,.004)
    carved('Orange rear sloped armour',[(-.01,.074,.04,.108),(.035,.109,.057,.140),(.125,.102,.052,.130),(.202,.082,.031,.084),(.254,.075,.008,.063)],COPPER,.29,.004)
    carved('Rear upper graphite crest',[(.13,.06,.075,.092),(.169,.07,.095,.122),(.222,.066,.091,.116),(.25,.043,.071,.089)],GRAPH,.26,.004)
    carved('Lower dark sculpture',[(-.49,.058,-.103,-.042),(-.41,.076,-.131,-.044),(-.23,.071,-.159,-.033),(-.11,.094,-.151,-.037),(.04,.075,-.136,-.035)],DARK,.31,.005)
    carved('Decorative dark front collar',[(-.67,.052,-.050,.05),(-.652,.066,-.061,.061),(-.59,.083,-.082,.079),(-.565,.083,-.096,.091)],GRAPH,.22,.003)
    end_badge(-.676,.004,.043)
    for s in [-1,1]:
      plate('Deep central graphite band',s,.106,[(-.463,-.032),(-.402,.052),(-.275,.049),(-.192,-.007),(-.17,-.063),(-.34,-.089),(-.43,-.080)],GRAPH,.013)
      plate('Weathered ivory side armor',s,.109,[(-.45,.064),(-.40,.112),(-.18,.123),(-.12,.073),(-.19,.013),(-.37,.015),(-.413,.035)],SIL,.013)
      plate('Lower ivory broken silhouette',s,.100,[(-.21,.018),(-.143,.096),(-.059,.094),(-.021,.027),(-.076,-.082),(-.153,-.098),(-.182,-.054)],SIL,.018)
      plate('Recess under light ceramic',s,.111,[(-.135,-.003),(-.076,.051),(-.042,.041),(-.077,-.034),(-.109,-.048)],GRAPH,.012)
      plate('Cyan oblique status trace',s,.120,[(-.119,-.004),(-.079,.040),(-.060,.033),(-.085,-.022),(-.103,-.035)],TEAL,.004)
      plate('Rear orange field plate',s,.113,[(.005,.025),(.062,.105),(.152,.091),(.204,.039),(.163,-.058),(.061,-.061),(.018,-.017)],COPPER,.017)
      plate('Lower dark rear inset',s,.101,[(.02,-.065),(.082,-.051),(.157,-.058),(.22,-.075),(.19,-.119),(.075,-.131)],DARK,.012)
      logo(s,.124,.100,.044,.027)
      side_detail(s,.117,-.416,-.286,-.039,4)
      for y,z,x in [(-.398,.080,.119),(-.201,.097,.12),(.162,.079,.126)]:cylinder('Small exterior contrasting detail',(s*x,y,z),.006,.003,METAL,'X',10,.0004)
      # Deliberately sparse decorative painted wear flecks, artist-composed on front surfaces.
      for y,z in [(-.414,.106),(-.325,.111),(-.245,.101),(-.208,.115)]:wedge_side('Pale worn paint edge',s,.118,y,z,.014,.004,LABEL)
    glove_grip();shoulder(.306,.079)
    carved('Low top graphite ornament',[(-.48,.039,.111,.136),(-.41,.055,.125,.158),(-.18,.043,.136,.160),(-.09,.035,.13,.155)],GRAPH,.28,.003)
    for y in [-.40,-.36,-.32,-.28,-.24]:box('Fine crest contour',(0,y,.158),(.092,.018,.012),METAL,.002)
    box('Frame decorative pedestal',(0,-.015,.154),(.108,.15,.043),GRAPH,.004)
    frame('Rectangular sci-fi interface housing',-.023,.230,.146,.149,.105,.106,.074,GRAPH)
    frame('Amber inner trim',.019,.230,.115,.115,.102,.101,.009,AMBER)
    for s in [-1,1]:
      plate('Orange interface shoulder',s,.071,[(-.059,.190),(.003,.201),(.014,.249),(-.028,.270)],COPPER,.006)
    box('Orange compact rear crest accent',(0,.067,.159),(.109,.060,.027),COPPER,.004)
    return 'carbine'

def hero_close():
    carved('Compact heavy graphite spine',[(-.51,.075,-.078,.077),(-.47,.117,-.108,.102),(-.35,.121,-.132,.121),(-.19,.108,-.125,.113),(.04,.104,-.103,.104),(.215,.071,-.086,.077)],GRAPH,.20,.004)
    carved('Compact cap broad angular shell',[(-.55,.060,-.068,.065),(-.532,.078,-.088,.085),(-.47,.104,-.108,.109),(-.43,.115,-.109,.115)],DARK,.22,.004)
    end_badge(-.558,-.002,.056)
    carved('Broken ivory upper shell',[(-.405,.093,.039,.112),(-.34,.124,.069,.159),(-.23,.111,.043,.153),(-.11,.105,.032,.126),(-.05,.075,.025,.101)],SIL,.26,.004)
    carved('Compact orange front band',[(-.465,.093,.026,.111),(-.417,.12,.036,.146),(-.375,.122,.033,.147)],COPPER,.27,.003)
    carved('Heavy lower ornamental core',[(-.36,.09,-.159,-.076),(-.27,.117,-.195,-.067),(-.125,.108,-.173,-.069),(-.03,.072,-.141,-.044)],DARK,.30,.005)
    for s in [-1,1]:
      plate('Large compact side plate',s,.125,[(-.39,-.014),(-.33,.09),(-.21,.099),(-.12,.015),(-.17,-.06),(-.30,-.094)],GRAPH,.015)
      plate('Orange forward ornament panel',s,.131,[(-.33,-.059),(-.30,.032),(-.27,.077),(-.13,.070),(-.103,.013),(-.17,-.075)],COPPER,.012)
      plate('Charcoal angular surface break',s,.12,[(-.08,.039),(-.027,.091),(.096,.075),(.137,.033),(.087,-.068),(-.019,-.063)],DARK,.013)
      plate('Ivory rear panel',s,.111,[(-.02,.037),(.08,.067),(.154,.033),(.124,-.044),(.048,-.067)],SIL,.012)
      logo(s,.139,-.215,-.005,.024)
      side_detail(s,.139,-.319,-.27,.008,3)
      for y in [-.32,-.265,-.21]:wedge_side('Small cyan register',s,.122,y,-.143,.03,.012,TEAL)
      cylinder('External surface medallion',(s*.127,-.06,.048),.008,.003,METAL,'X',12,.001)
    glove_grip();shoulder(.255,.079)
    carved('Low futuristic upper assembly',[(-.24,.053,.135,.160),(-.15,.064,.145,.179),(-.045,.066,.129,.170),(.055,.044,.105,.139)],GRAPH,.32,.003)
    # Wide, low divided decorative notch silhouette distinct from carbine.
    for s in [-1,1]:
      box('Low interface split ear',(s*.058,-.019,.183),(.027,.084,.044),METAL,.004)
      box('Vivid marker on split ear',(s*.058,.024,.195),(.018,.011,.014),AMBER,.002)
    box('Forward small decoration',(0,-.40,.146),(.042,.054,.018),GRAPH,.003)
    return 'close'

def hero_precision():
    carved('Long slender charcoal outer body',[(-.76,.042,-.046,.047),(-.70,.065,-.063,.062),(-.52,.067,-.083,.075),(-.35,.079,-.087,.089),(-.18,.095,-.101,.101),(.105,.079,-.103,.092),(.245,.063,-.081,.064)],GRAPH,.21,.003)
    carved('Long split ivory spine',[(-.57,.062,.025,.074),(-.44,.074,.038,.101),(-.25,.091,.043,.118),(-.095,.098,.035,.119),(.045,.084,.025,.11),(.158,.071,.018,.081)],SIL,.27,.004)
    carved('Graphite terminal outer sheath',[(-.79,.039,-.043,.042),(-.77,.052,-.061,.06),(-.68,.060,-.069,.068)],DARK,.22,.003)
    end_badge(-.795,.002,.031)
    carved('Lower decorative silver surface',[(-.62,.049,-.079,-.034),(-.48,.062,-.096,-.038),(-.27,.071,-.112,-.043),(-.14,.071,-.124,-.052)],METAL,.32,.004)
    for s in [-1,1]:
      plate('Slim long black cheek',s,.077,[(-.57,-.021),(-.51,.036),(-.34,.050),(-.275,.008),(-.32,-.056),(-.52,-.065)],GRAPH,.012)
      plate('Long ivory side surface',s,.091,[(-.37,.042),(-.28,.093),(-.11,.099),(-.052,.046),(-.108,-.035),(-.236,-.043),(-.30,-.012)],SIL,.015)
      plate('Orange rear split armor',s,.091,[(-.048,.023),(.006,.083),(.118,.071),(.158,.029),(.125,-.055),(.035,-.071),(-.021,-.023)],COPPER,.012)
      logo(s,.099,.075,.016,.018)
      plate('Small ceramic status cell',s,.102,[(-.113,.018),(-.077,.044),(-.053,.027),(-.082,.001)],TEAL,.004)
      side_detail(s,.085,-.525,-.39,-.035,5)
      for y,z in [(-.275,.067),(-.171,.075),(.13,.036)]:cylinder('Exterior accent',(s*.101,y,z),.006,.003,METAL,'X',12,.0007)
    glove_grip();shoulder(.311,.065)
    carved('Precision upper platform',[(-.29,.046,.10,.144),(-.21,.058,.126,.165),(.085,.053,.123,.155),(.16,.046,.111,.127)],GRAPH,.3,.003)
    # Solid stylized viewer casing and decorative reflective face; fictional game art.
    cylinder('Viewer central housing',(0,-.037,.227),.057,.265,GRAPH,n=18,bev=.003)
    cylinder('Viewer broader rear cap',(0,.104,.227),.073,.048,DARK,n=18,bev=.003)
    cylinder('Viewer larger forward cap',(0,-.189,.227),.076,.063,GRAPH,n=18,bev=.003)
    optic_ring('Viewer rear lip',(0,.137,.227),.071,.050,.020,METAL,18)
    cylinder('Tinted viewer decorative badge',(0,.130,.227),.05,.004,DARK,n=18,bev=.0006)
    cylinder('Muted ceramic blue reflection',(0,.133,.227),.044,.002,TEAL,n=18,bev=.0005)
    for y in [-.142,-.071,.027,.071]:optic_ring('Viewer exterior split ring',(0,y,.227),.061,.058,.016,METAL,16)
    box('Orange indicator cover on viewer',(0,-.03,.286),(.042,.053,.011),COPPER,.003)
    return 'precision'

def hero_support():
    carved('Broad heavy main body',[(-.65,.079,-.075,.070),(-.58,.113,-.105,.101),(-.42,.136,-.140,.123),(-.26,.141,-.151,.126),(-.035,.128,-.136,.116),(.15,.113,-.104,.094),(.24,.087,-.091,.073)],GRAPH,.25,.005)
    carved('Heavy front dark collar',[(-.73,.05,-.05,.048),(-.69,.071,-.075,.071),(-.63,.103,-.100,.094),(-.58,.117,-.106,.115)],DARK,.24,.003)
    end_badge(-.737,.0,.047)
    carved('Deep distinctive underside', [(-.42,.084,-.171,-.076),(-.34,.127,-.220,-.076),(-.22,.139,-.229,-.071),(-.10,.111,-.197,-.06),(.03,.087,-.150,-.045)],COPPER,.28,.005)
    carved('Ivory heavy segmented surface',[(-.54,.092,.044,.100),(-.47,.13,.052,.149),(-.33,.143,.070,.171),(-.17,.13,.052,.157),(.02,.102,.04,.119)],SIL,.26,.004)
    carved('Dark rear crest',[(.015,.075,.054,.115),(.07,.105,.055,.151),(.179,.104,.031,.110),(.24,.074,.021,.085)],GRAPH,.25,.005)
    for s in [-1,1]:
      plate('Heavy dark structural cheek',s,.141,[(-.47,-.061),(-.415,.052),(-.29,.119),(-.15,.093),(-.099,.022),(-.143,-.088),(-.305,-.116),(-.425,-.10)],DARK,.016)
      plate('Segmented heavy ivory front plate',s,.149,[(-.47,-.02),(-.40,.078),(-.335,.105),(-.29,.041),(-.338,-.045),(-.425,-.062)],SIL,.012)
      plate('Heavy copper flank panel',s,.144,[(-.26,-.022),(-.195,.096),(-.083,.087),(-.028,.022),(-.075,-.074),(-.19,-.091)],COPPER,.018)
      plate('Rear graphite inset',s,.127,[(-.026,-.032),(.022,.069),(.119,.063),(.18,.013),(.13,-.068),(.03,-.082)],GRAPH,.012)
      side_detail(s,.155,-.279,-.205,-.006,3)
      logo(s,.155,-.12,.024,.027)
      for y in [-.40,-.34,-.28]:wedge_side('Low cyan status segment',s,.128,y,-.178,.032,.015,TEAL)
      for y,z in [(-.405,.047),(-.337,.065),(-.082,.068)]:cylinder('Exterior surface accent',(s*.157,y,z),.007,.0035,METAL,'X',10,.0007)
    glove_grip();shoulder(.306,.096)
    carved('Heavy crest spine',[(-.45,.046,.149,.169),(-.31,.065,.158,.187),(-.14,.067,.161,.198),(.02,.056,.148,.184)],GRAPH,.27,.003)
    for y in [-.36,-.30,-.24,-.18,-.12]:box('Heavy top surface rib',(0,y,.187),(.105,.029,.016),METAL,.0028)
    box('Heavy display ceramic plinth',(0,.036,.183),(.125,.13,.036),GRAPH,.004)
    frame('Wide low heavy decorative aperture',.036,.244,.16,.119,.111,.075,.072,GRAPH)
    frame('Orange aperture inner rim',.075,.244,.12,.085,.105,.069,.009,AMBER)
    return 'support'

# Original organic art mesh. No third-party meshes loaded or required.
def soft_tube(name,sections,mat,n=12,axis=(1,0,0),smooth=True):
    """Elliptic curve skin. Each art-only ring is perpendicular to the path."""
    vs=[];ax=Vector(axis);centers=[Vector(c) for c,a,b in sections]
    for i,(c,a,b) in enumerate(sections):
      c=Vector(c);direction=(centers[min(i+1,len(sections)-1)]-centers[max(i-1,0)]).normalized();u=ax-direction*ax.dot(direction)
      if u.length<.001:u=Vector((0,0,1))-direction*direction.z
      u.normalize();v=direction.cross(u).normalized()
      for j in range(n):
        t=2*math.pi*j/n;vs.append(c+u*a*math.cos(t)+v*b*math.sin(t))
    ff=[tuple(reversed(range(n)))]
    for i in range(len(sections)-1):
      for j in range(n):ff.append((i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j))
    ff.append(tuple(range(len(vs)-n,len(vs))))
    return mesh_art(name,vs,ff,mat,0,smooth)

def ellip(name,c,d,mat,rot=(0,0,0),segments=12,rings=8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,radius=1,location=c,rotation=rot);o=bpy.context.object;o.scale=d;select_mesh(o);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    uvs(o,3.5)
    for p in o.data.polygons:p.use_smooth=True
    return finish(o,name,mat)

def pad_patch(name,c,d,rot,mat):
    # Thin sculpted organic cloth patch with chamfer and edge rolloff.
    return ellip(name,c,d,mat,rot,12,6)

def make_gloves():
    # Visible support forearm from lower left screen, with natural bare wrist interval,
    # closed glove palm and separate wrapped thumb/finger segments.
    soft_tube('Left cotton forearm',[((.46,.28,-.32),.086,.091),((.43,.19,-.27),.089,.09),((.398,.11,-.226),.076,.073),((.376,.061,-.197),.067,.069)],SLEEVE,14)
    soft_tube('Left sleeve orange raised edge',[((.406,.124,-.24),.080,.077),((.390,.087,-.215),.077,.078),((.372,.057,-.195),.072,.071)],ARMOR,14)
    soft_tube('Left visible wrist interval',[((.376,.066,-.199),.067,.061),((.345,.010,-.179),.059,.055),((.318,-.033,-.167),.054,.050)],SKIN,14)
    soft_tube('Left textured glove cuff',[((.326,-.019,-.177),.068,.062),((.299,-.066,-.165),.066,.059),((.269,-.108,-.163),.063,.055)],WEB,14)
    soft_tube('Left glove palm continuous organic pose',[((.276,-.101,-.172),.055,.053),((.229,-.146,-.161),.054,.061),((.176,-.184,-.145),.046,.066),((.136,-.218,-.124),.039,.052),((.113,-.24,-.115),.024,.034)],GLOVE,16)
    # Four closed fingers curve under and partially around cosmetic body. A separate thumb
    # rests naturally on the upper edge, not a gap or inflated hand.
    for i,y in enumerate([-.232,-.202,-.172,-.142]):
      zz=-.139-i*.006
      rr=.0185-i*.0008
      soft_tube('Support curled glove finger %d'%i,[((.14,y,zz-.037),rr,rr*.96),((.101,y-.009,zz-.043),rr*1.05,rr),((.064,y-.005,zz-.033),rr*.95,rr*.9),((.055,y+.003,zz-.004),rr*.82,rr*.83),((.065,y+.007,zz+.018),rr*.54,rr*.46)],GLOVE,10,axis=(0,1,0))
    soft_tube('Support thumb dark proximal',[((.217,-.153,-.145),.028,.028),((.175,-.184,-.106),.028,.026),((.151,-.225,-.072),.027,.025),((.142,-.25,-.050),.024,.022)],GLOVE,12,axis=(0,1,0))
    soft_tube('Support thumb warm exposed tip',[((.146,-.242,-.059),.022,.020),((.140,-.265,-.032),.022,.018),((.138,-.281,-.014),.014,.012),((.134,-.284,-.009),.005,.004)],SKIN,12,axis=(1,0,0))
    pad_patch('Left worn dorsal fabric panel',(.209,-.174,-.124),(.011,.050,.029),(0,-.35,-.35),PAD)
    for i in range(3):pad_patch('Raised glove stitching',(.217,-.201+i*.019,-.109-i*.005),(.004,.014,.003),(0,-.28,-.40),WEB)
    soft_tube('Warm orange trim around glove wrist',[((.305,-.055,-.166),.069,.062),((.294,-.073,-.165),.071,.063),((.281,-.091,-.164),.069,.061)],ARMOR,14)
    pad_patch('Left orange protective backing',(.279,-.146,-.116),(.015,.046,.030),(0,.4,-.42),PAD)
    pad_patch('Left orange protective panel',(.293,-.147,-.116),(.012,.039,.025),(0,.4,-.42),ARMOR)
    pad_patch('Left narrow raised orange cloth stitching',(.300,-.152,-.110),(.004,.027,.005),(0,.4,-.42),ARMOR)
    for i in range(3):pad_patch('Left cuff raised textile loop',(.335-i*.010,-.044-i*.014,-.153+i*.005),(.008,.022,.007),(0,-.55,-.15),PAD)
    # Rear hand is curled around shared dark art grip; forearm entering lower right.
    soft_tube('Right cloth sleeve',[((-.11,.48,-.43),.090,.099),((-.06,.37,-.369),.087,.087),((-.011,.29,-.322),.071,.071),((.019,.233,-.286),.059,.060)],SLEEVE,14)
    soft_tube('Right orange cuff edge',[((-.01,.295,-.327),.075,.073),((.010,.258,-.304),.073,.070),((.024,.23,-.282),.069,.068)],ARMOR,14)
    soft_tube('Right wrist webbing',[((.015,.252,-.300),.062,.058),((.041,.207,-.266),.061,.056),((.048,.179,-.252),.057,.053)],WEB,14)
    soft_tube('Rear gloved palm',[((.053,.186,-.22),.051,.053),((.071,.142,-.205),.054,.055),((.074,.106,-.184),.050,.047),((.056,.075,-.176),.037,.038)],GLOVE,16)
    for i,z in enumerate([-.165,-.191,-.215,-.236]):
      rr=.018-i*.001
      soft_tube('Rear wrapped finger %d'%i,[((.044,.107,z),rr,rr),((.092,.098,z+.006),rr,rr*.96),((.103,.067,z+.011),rr*.93,rr*.91),((.078,.049,z+.018),rr*.76,rr*.70),((.051,.047,z+.018),rr*.48,rr*.45)],GLOVE,10,axis=(0,0,1))
    soft_tube('Right resting gloved thumb',[((.066,.17,-.22),.026,.025),((.093,.138,-.17),.024,.022),((.111,.105,-.138),.021,.019),((.112,.083,-.123),.018,.016)],GLOVE,12,axis=(0,1,0))
    soft_tube('Rear visible warm thumb tip',[((.111,.086,-.128),.018,.016),((.112,.063,-.109),.017,.015),((.097,.051,-.099),.011,.010),((.089,.050,-.096),.005,.005)],SKIN,12,axis=(0,1,0))
    pad_patch('Rear glove dorsal protection',(.109,.151,-.207),(.012,.041,.027),(0,-.45,.23),PAD)
    pad_patch('Rear orange cuff protection',(.098,.185,-.229),(.016,.039,.024),(0,-.35,.4),ARMOR)
    return 'view_arms_v2'

# Export from same world origin as v1 game models. Re-use group merger for small draw count.
def export_prop(name):
    tri=merge();print('ARENA_VISUAL_V2',name,'triangles',tri,'groups',len([o for o in bpy.context.scene.objects if o.type=='MESH']),flush=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,name+'.glb'),export_format='GLB',use_selection=True,export_image_format='JPEG',export_jpeg_quality=91,export_apply=True)

def lights_and_camera():
    scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
    scene.render.resolution_x=960;scene.render.resolution_y=540;scene.render.resolution_percentage=100
    scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.18,.22,.26,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.65
    scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=.08
    for loc,power,color,size in [((1.8,-3.0,3.5),550,(1.0,.82,.65),3.2),((-2,1.1,2.7),380,(.66,.80,1.0),3),((1.5,.3,.6),110,(1,.94,.83),2.2)]:
      bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.color=color;l.data.shape='DISK';l.data.size=size;l.rotation_euler=(Vector((0,-.10,0))-l.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add(location=(1.43,1.0,.95));cam=bpy.context.object;scene.camera=cam
    cam.rotation_euler=(Vector((0,-.14,-.02))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=1.35
    return scene,cam

def render_prop(name,frames=True):
    clear();bpy.ops.import_scene.gltf(filepath=os.path.join(OUT,name+'.glb'));scene,cam=lights_and_camera()
    scene.render.filepath=os.path.join(PREVIEW,name+'-product.png');bpy.ops.render.render(write_still=True)
    if not frames:return
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT,'view_arms_v2.glb'))
    # Existing v0.6.4 viewmodel offset, Godot y-FOV 68 degrees, in local coordinates.
    cam.data.type='PERSP';cam.data.sensor_fit='VERTICAL';cam.data.lens=cam.data.sensor_height/(2*math.tan(math.radians(68/2)))
    cam.location=(.32/.88,.72/.88,.31/.88);cam.rotation_euler=Vector((0,-1,0)).to_track_quat('-Z','Y').to_euler()
    scene.render.film_transparent=True
    if '--baseline' in sys.argv:
      scene.render.filepath=os.path.join(PREVIEW,name+'-fps-v064.png');bpy.ops.render.render(write_still=True)
    # Independently verified hero framing: broad 3/4 view of the body and support hand.
    # Godot gun yaw +17 degrees, camera-relative combined offset x .4, y -.255, z -.64.
    turn=Matrix.Rotation(math.radians(17),4,'Z')
    for o in bpy.context.scene.objects:
      if o.type=='MESH':o.matrix_world=turn@o.matrix_world
    cam.location=(.4/.88,.64/.88,.255/.88);cam.rotation_euler=Vector((0,-1,0)).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=os.path.join(PREVIEW,name+'-fps-hero.png');bpy.ops.render.render(write_still=True)

if '--render-only' not in sys.argv:
    if '--build-only-arms' in sys.argv:
      clear();make_gloves();export_prop('view_arms_v2')
    elif '--build-only-precision' in sys.argv:
      clear();n=hero_precision();export_prop('emitter_'+n+'_v2')
    else:
      clear();make_gloves();export_prop('view_arms_v2')
      for maker in [hero_carbine,hero_close,hero_precision,hero_support]:
        clear();n=maker();export_prop('emitter_'+n+'_v2')
if '--no-render' not in sys.argv:
    selected=[p for p in ['carbine','close','precision','support'] if '--only-'+p in sys.argv] or ['carbine','close','precision','support']
    for n in selected:render_prop('emitter_'+n+'_v2')
