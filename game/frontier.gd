extends "res://game/art.gd"
# Copper Crossing: original three-lane western trading town.
# Baked, reduced CC0 architecture and explicit gameplay collision; no giant
# concatenated map mesh, no dynamic per-building shader or triangle collider.
var library: Node3D
var modules := {}
var frontier_mats := {}
var baked_scenes := {}
var nav_blocks: Array[Dictionary] = []
var navigation_nodes: Array[Vector3] = []
var navigation_edges: Array[Vector2i] = []
var cover_candidates: Array[Vector3] = []
var contact_shadow_points: Array[Dictionary] = []
var fallback_sun_shadow: MeshInstance3D
const WOOD := Color("#bca080")
const DARK_WOOD := Color("#8f725b")
const TRIM := Color("#d0b38b")
const TEAL := Color("#7d9d97")
const PLASTER := Color("#d1b795")
const METAL := Color("#3d4242")
const CREAM := Color("#e4c9a1")
const MAP_X := 26.0
const MAP_Z := 32.0
const NAV_MARGIN := 0.53

func prepare() -> void:
	library = (load("res://assets/frontier_kit.glb") as PackedScene).instantiate()
	for n in library.find_children("*","Node3D",true,false):
		var id := str(n.name).substr(5,3) if str(n.name).begins_with("PART_") else ""
		if id.is_valid_int() and not modules.has(id):
			modules[id]=n
	print("FRONTIER_KIT_PARTS ", modules.size())

func paint(n:MeshInstance3D, key:String, tint:Color=Color.WHITE, repeat:=1.0, _bump:=0.0) -> void:
	# UV-native shared materials. No triplanar or broad dynamic normal variants.
	var id:=key + str(tint) + str(repeat)
	if not frontier_mats.has(id):
		var m:=StandardMaterial3D.new()
		m.albedo_color=tint
		m.albedo_texture=load("res://assets/frontier_"+key+".jpg")
		m.roughness=.92
		m.metallic_specular=.18
		m.uv1_scale=Vector3(repeat,repeat,1)
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		frontier_mats[id]=m
	n.material_override=frontier_mats[id]

func timber(parent:Node3D,p:Vector3,s:Vector3,tint:Color=WOOD,rotation:Vector3=Vector3.ZERO,kind:="wood",repeat:=1.0) -> MeshInstance3D:
	var n:MeshInstance3D=arena.box(parent,p,s,tint,rotation)
	paint(n,kind,tint,repeat)
	return n

func collision(p:Vector3,s:Vector3,rotation:Vector3=Vector3.ZERO,graph_block:=true) -> StaticBody3D:
	var n:=StaticBody3D.new()
	arena.add_child(n)
	n.position=p
	n.rotation_degrees=rotation
	n.collision_layer=1
	n.collision_mask=0
	var c:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=s
	c.shape=shape
	n.add_child(c)
	if graph_block and p.y+s.y*.5>.19 and p.y-s.y*.5<1.78:
		nav_blocks.append({"center":p,"size":s,"yaw":rotation.y})
	return n

func wall(p:Vector3,s:Vector3,tint:Color=WOOD,rotation:Vector3=Vector3.ZERO,kind:="wood",repeat:=1.0) -> StaticBody3D:
	var n:=collision(p,s,rotation)
	timber(n,Vector3.ZERO,s,tint,Vector3.ZERO,kind,repeat)
	return n

func piece(id:String,pos:Vector3,angle:=0.0,sz:=Vector3.ONE,open_door:=false) -> Node3D:
	if not modules.has(id):
		push_error("Missing kit part "+id)
		return Node3D.new()
	var n:Node3D=modules[id].duplicate(0)
	arena.add_child(n)
	n.position=pos
	n.rotation_degrees=Vector3(0,angle,0)
	n.scale=sz
	for o in n.find_children("*","Node3D",true,false):
		if open_door and ("batwing" in str(o.name).to_lower() or "door-" in str(o.name).to_lower()):
			o.visible=false
	for o in n.find_children("*","MeshInstance3D",true,false):
		var mi:=o as MeshInstance3D
		for surf in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(surf)
			if mat is StandardMaterial3D:
				var k:="kit_%s"%mat.get_instance_id()
				if not frontier_mats.has(k):
					var own:=mat.duplicate() as StandardMaterial3D
					own.roughness=.92
					own.metallic_specular=.20
					own.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					frontier_mats[k]=own
				mi.set_surface_override_material(surf,frontier_mats[k])
	return n

func label(p:Vector3,angle:float,t:String,c:Color,px:=70) -> void:
	var n:=Node3D.new()
	arena.add_child(n)
	n.position=p
	n.rotation_degrees.y=angle
	arena.make_sign(n,Vector3.ZERO,t,c,px)

func shadow_at(p:Vector3,w:float,d:float,a:=0.0) -> void:
	contact_shadow_points.append({"p":p,"w":w,"d":d,"a":a})

func use_baked(id:String,p:Vector3,angle:float,scale_:float) -> Node3D:
	if not baked_scenes.has(id):
		baked_scenes[id]=load("res://assets/frontier_"+id+"_baked.glb")
	var root:Node3D=(baked_scenes[id] as PackedScene).instantiate()
	arena.add_child(root)
	root.position=p
	root.rotation_degrees.y=angle
	root.scale=Vector3.ONE*scale_
	var rendered:=root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D: rendered.append(root)
	for child in rendered:
		var mi:=child as MeshInstance3D
		# Independent frustum culling. Each architecture asset has one baked
		# material with precomputed occlusion and UVs, no runtime triplanar.
		mi.set_meta("frontier_independent",true)
		if id=="rock":
			mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat:
				mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				mat.roughness=.93
				mat.metallic_specular=.12
			if id=="rock": mat.albedo_color=Color("#b09a80")
			if id=="wagon": mat.albedo_color=Color("#c1ab90")
	return root

func building(id:String,p:Vector3,angle:float,scale_:float,title:String,show_sign:=true,with_collision:=true) -> void:
	use_baked(id,p,angle,scale_)
	var width:=10.0 if id!="hotel" else 12.0
	var basis:=Basis(Vector3.UP,deg_to_rad(angle))
	if with_collision:
		# In local coordinates facade near +2.65; solid rear shell extends
		# to -5.0. Porch is free floor and pillars use narrow collisions.
		collision(p+basis*Vector3(0,3.8*scale_,-1.13*scale_),Vector3((width-.25)*scale_,7.6*scale_,7.5*scale_),Vector3(0,angle,0))
		for q in [-.42,.42]:
			collision(p+basis*Vector3(width*q*scale_,1.4*scale_,4.12*scale_),Vector3(.34*scale_,2.8*scale_,.34*scale_),Vector3(0,angle,0))
	# Keep porch/architecture in shadow without high sample SSAO.
	shadow_at(p+basis*Vector3(0,.026,2.1*scale_),width*scale_+1.6,8.0*scale_,angle)
	if id=="saloon":
		saloon_details(p,angle,scale_)
		return
	if show_sign:
		var y:=7.0 if id=="saloon" else (7.4 if id=="hotel" else 5.15)
		var center:=p+basis*Vector3(0,y*scale_,2.83*scale_)
		var sign:=Node3D.new()
		arena.add_child(sign)
		sign.position=center
		sign.rotation_degrees.y=angle
		timber(sign,Vector3.ZERO,Vector3(5.2*scale_,.72*scale_,.16),TRIM,Vector3.ZERO,"dark")
		timber(sign,Vector3(0,.38*scale_,.08),Vector3(5.38*scale_,.10,.18),CREAM)
		timber(sign,Vector3(0,-.38*scale_,.08),Vector3(5.38*scale_,.10,.18),CREAM)
		arena.make_sign(sign,Vector3(0,0,.105),title,CREAM,78)
		for k in [-2.4,2.4]:
			lantern(p+basis*Vector3(float(k)*scale_,2.75*scale_,2.96*scale_),angle)

func saloon_details(p:Vector3,angle:float,scale_:float) -> void:
	# Hand-authored hero frontage: painted sign, cloth swags, window warmth,
	# and weathered wooden framing. These are cosmetic, not route blockers.
	var root:=Node3D.new()
	arena.add_child(root)
	root.position=p
	root.rotation_degrees.y=angle
	root.scale=Vector3.ONE*scale_
	var sign_mesh:=QuadMesh.new()
	sign_mesh.size=Vector2(7.0,1.58)
	var sign:MeshInstance3D=arena.mesh(root,sign_mesh,Vector3(0,7.08,2.93),CREAM)
	var sign_mat:=StandardMaterial3D.new()
	sign_mat.albedo_texture=load("res://assets/hero_saloon_sign.jpg")
	sign_mat.roughness=.91
	sign_mat.metallic_specular=.18
	sign.material_override=sign_mat
	timber(root,Vector3(0,7.95,2.97),Vector3(7.12,.13,.16),WOOD)
	timber(root,Vector3(0,6.21,2.97),Vector3(7.12,.13,.16),WOOD)
	for x in [-3.45,3.45]:
		timber(root,Vector3(x,7.08,2.98),Vector3(.13,1.72,.15),TRIM)
	# Four warm, inset upper window panes with mullions. A muted emissive
	# contribution reads as lamplight without expensive realtime light volumes.
	if not frontier_mats.has("hero_glass"):
		var glow:=StandardMaterial3D.new()
		glow.albedo_color=Color("#74472b")
		glow.emission_enabled=true
		glow.emission=Color("#df963f")
		glow.emission_energy_multiplier=.24
		glow.roughness=.95
		frontier_mats["hero_glass"]=glow
	for x in [-3.45,-1.15,1.15,3.45]:
		var pane:MeshInstance3D=arena.box(root,Vector3(x,4.69,2.79),Vector3(.61,.96,.035),Color("#c28b48"))
		pane.material_override=frontier_mats["hero_glass"]
		timber(root,Vector3(x,4.69,2.82),Vector3(.055,.98,.05),DARK_WOOD)
		timber(root,Vector3(x,4.69,2.82),Vector3(.63,.055,.05),DARK_WOOD)
	# Layered cloth swags on the balcony railing, joined into a single mesh.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for center in [-2.7,0.0,2.7]:
		for step in range(12):
			var t0:=float(step)/12.0
			var t1:=float(step+1)/12.0
			var x0:float=center-1.14+t0*2.28
			var x1:float=center-1.14+t1*2.28
			var y0:=3.64-.42*sin(PI*t0)
			var y1:=3.64-.42*sin(PI*t1)
			var z0:=4.24+.07*sin(PI*t0)
			var z1:=4.24+.07*sin(PI*t1)
			for band in range(3):
				var top:=float(band)*.13
				var bottom:=top+.13
				var color:=Color("#c76839") if band!=1 else Color("#e8bf82")
				for v in [Vector3(x0,y0-top,z0),Vector3(x0,y0-bottom,z0),Vector3(x1,y1-top,z1),Vector3(x1,y1-top,z1),Vector3(x0,y0-bottom,z0),Vector3(x1,y1-bottom,z1)]:
					st.set_color(color)
					st.add_vertex(v)
	st.generate_normals()
	var cloth:=MeshInstance3D.new()
	cloth.mesh=st.commit()
	if not frontier_mats.has("hero_cloth"):
		var cm:=StandardMaterial3D.new()
		cm.vertex_color_use_as_albedo=true
		cm.cull_mode=BaseMaterial3D.CULL_DISABLED
		cm.roughness=.95
		frontier_mats["hero_cloth"]=cm
	cloth.material_override=frontier_mats["hero_cloth"]
	root.add_child(cloth)
	for x in [-3.75,-1.3,1.3,3.75]:
		lantern(p+Basis(Vector3.UP,deg_to_rad(angle))*Vector3(x*scale_,2.73*scale_,4.28*scale_),angle)
	# Doorway side placards, wall boards and two wooden planter boxes.
	for x in [-3.1,3.1]:
		timber(root,Vector3(x,3.95,4.12),Vector3(1.0,.28,.40),DARK_WOOD)
		for leaf in range(6):
			var lx:float=x-.4+float(leaf)*.16
			arena.ball(root,Vector3(lx,4.17,4.12),Vector3(.21,.32,.26),Color("#567b42"))
			if leaf%2==0:
				arena.ball(root,Vector3(lx+.04,4.31,4.18),Vector3(.14,.14,.15),Color("#dca046"))

func cover_anchor(p:Vector3,s:Vector3) -> void:
	for off in [Vector3(0,0,s.z*.5+.92),Vector3(0,0,-s.z*.5-.92),Vector3(s.x*.5+.92,0,0),Vector3(-s.x*.5-.92,0,0)]:
		cover_candidates.append(Vector3(p.x,.12,p.z)+off)

func cargo_crate(p:Vector3,s:Vector3,angle:=0.0,as_cover:=true) -> void:
	var root:=Node3D.new()
	arena.add_child(root)
	root.position=p
	root.rotation_degrees.y=angle
	timber(root,Vector3(0,s.y*.5,0),s,DARK_WOOD,Vector3.ZERO,"wood")
	# Visible inset plank panels, corner laths, bracing and metal straps.
	for side in [-1,1]:
		var z:float=float(side)*(s.z*.5+.026)
		timber(root,Vector3(0,.11*s.y,z),Vector3(s.x+.06,.13,.06),TRIM)
		timber(root,Vector3(0,.89*s.y,z),Vector3(s.x+.06,.13,.06),TRIM)
		for edge in [-.45,.45]:
			timber(root,Vector3(edge*s.x,s.y*.5,z),Vector3(.11,s.y+.04,.07),WOOD)
		timber(root,Vector3(0,s.y*.5,z+side*.045),Vector3(.10,sqrt(s.x*s.x+s.y*s.y)*.86,.075),TRIM,Vector3(0,0,42*side))
		var x:float=float(side)*(s.x*.5+.025)
		for h in [.11,.89]:
			timber(root,Vector3(x,h*s.y,0),Vector3(.07,.13,s.z+.06),TRIM)
		timber(root,Vector3(x,s.y*.5,0),Vector3(.065,.10,s.z+.06),DARK_WOOD)
	for a in [-.39,.39]:
		timber(root,Vector3(a*s.x,s.y+.035,0),Vector3(.11,.07,s.z+.04),WOOD)
	if as_cover:
		collision(p+Vector3.UP*s.y*.5,s,Vector3(0,angle,0))
		cover_anchor(p,s)
	shadow_at(p,s.x+1.0,s.z+1.0,angle)

func cover_barrel(p:Vector3,scale_:=1.0,blocks:=true) -> void:
	var m:=CylinderMesh.new()
	m.top_radius=.35*scale_
	m.bottom_radius=.35*scale_
	m.height=.95*scale_
	m.radial_segments=14
	var mi:MeshInstance3D=arena.mesh(arena,m,p+Vector3.UP*.475*scale_,WOOD)
	paint(mi,"wood",WOOD)
	for h in [.16,.77]:
		var t:=CylinderMesh.new()
		t.top_radius=.365*scale_
		t.bottom_radius=.365*scale_
		t.height=.09*scale_
		t.radial_segments=14
		arena.mesh(arena,t,p+Vector3.UP*h*scale_,METAL)
	if blocks:
		var s:=Vector3(.76,.95,.76)*scale_
		collision(p+Vector3.UP*s.y*.5,s)
		cover_anchor(p,s)
	shadow_at(p,1.35*scale_,1.35*scale_)

func wagon_cover(p:Vector3,angle:float) -> void:
	use_baked("wagon",p,angle,1.0)
	var s:=Vector3(2.1,2.0,3.8)
	collision(p+Vector3.UP*1.0,s,Vector3(0,angle,0))
	cover_anchor(p,s)
	shadow_at(p,4.0,5.8,angle)

func fence_run(p:Vector3,length:float,angle:float) -> void:
	var n:=Node3D.new()
	arena.add_child(n)
	n.position=p
	n.rotation_degrees.y=angle
	for y in [.31,.96,1.44]:
		timber(n,Vector3(0,y,0),Vector3(length,.10,.10),WOOD)
	for i in range(int(length/1.35)+1):
		var x:float=-length*.5+float(i)*length/float(maxi(1,int(length/1.35)))
		timber(n,Vector3(x,.78,0),Vector3(.13,1.58,.15),TRIM)

func lantern(p:Vector3,angle:=0.0) -> void:
	var root:=Node3D.new()
	arena.add_child(root)
	root.position=p
	root.rotation_degrees.y=angle
	arena.box(root,Vector3(0,0,0),Vector3(.20,.04,.18),METAL)
	arena.box(root,Vector3(0,-.27,0),Vector3(.20,.045,.18),METAL)
	var body:MeshInstance3D=arena.box(root,Vector3(0,-.13,0),Vector3(.15,.22,.14),Color("#f3ca78"))
	if not frontier_mats.has("lantern"):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("#efb862")
		mat.emission_enabled=true
		mat.emission=Color("#ffb75a")
		mat.emission_energy_multiplier=.85
		frontier_mats["lantern"]=mat
	body.material_override=frontier_mats["lantern"]
	for x in [-.08,.08]:
		for z in [-.076,.076]:
			arena.box(root,Vector3(x,-.13,z),Vector3(.024,.27,.024),METAL)

func tavern() -> void:
	# The older test ray enters at x=-7.85,z=-1.60. Two unobstructed doors
	# front AND back provide an actual traversable west↔center route.
	var x0:float=-7.85
	var x1:float=-13.85
	var zhalf:float=3.65
	# Segments around 1.36 m openings centred on ±1.6.
	for x in [x0,x1]:
		for row in [[-2.95,1.4],[0.0,1.56],[2.95,1.4]]:
			wall(Vector3(x,1.35,float(row[0])),Vector3(.30,2.7,float(row[1])),TEAL,Vector3.ZERO,"blue")
		wall(Vector3(x,4.12,0),Vector3(.32,2.82,7.3),TEAL,Vector3.ZERO,"blue")
		for z in [-1.6,1.6]:
			for q in [-.80,.80]:
				timber(arena,Vector3(x+signf(x-x1)*.07,1.37,z+q),Vector3(.40,2.75,.12),TRIM)
			timber(arena,Vector3(x,2.77,z),Vector3(.42,.18,1.70),TRIM)
			lantern(Vector3(x+(.31 if x==x0 else -.31),2.72,z+.85),90)
	for z in [-zhalf,zhalf]:
		wall(Vector3((x0+x1)*.5,2.75,z),Vector3(6.0,5.5,.28),PLASTER,Vector3.ZERO,"wall")
		for x in [x1+.25,x1+2.0,x0-.25]:
			timber(arena,Vector3(x,2.75,z+signf(z)*.19),Vector3(.18,5.5,.17),DARK_WOOD)
		for y in [.25,2.9,5.3]:
			timber(arena,Vector3((x0+x1)*.5,y,z+signf(z)*.19),Vector3(6.1,.16,.17),TRIM)
	# Roof, ceiling beams and actual second-floor balcony.
	timber(arena,Vector3((x0+x1)*.5,5.56,0),Vector3(6.4,.28,7.7),TRIM,Vector3.ZERO,"dark")
	for z in [-2.9,-1.4,0.0,1.4,2.9]:
		timber(arena,Vector3((x0+x1)*.5,5.35,z),Vector3(6.2,.23,.20),WOOD)
	timber(arena,Vector3((x0+x1)*.5,0.02,0),Vector3(5.95,.04,7.2),TRIM)
	# High veranda on the east exterior (not obstructing ground doors).
	wall(Vector3(x0+1.10,2.94,0),Vector3(2.12,.18,7.3),TRIM)
	for z in [-3.45,-1.8,0.0,1.8,3.45]:
		wall(Vector3(x0+2.02,1.44,z),Vector3(.16,2.9,.16),WOOD)
		timber(arena,Vector3(x0+2.03,3.42,z),Vector3(.11,.88,.12),TRIM)
	timber(arena,Vector3(x0+2.03,3.87,0),Vector3(.14,.14,7.35),TRIM)
	collision(Vector3(x0+2.03,3.46,0),Vector3(.14,.82,7.35))
	timber(arena,Vector3(x0+1.0,5.53,0),Vector3(2.35,.20,7.5),TRIM,Vector3.ZERO,"dark")
	# Balcony stairs along north wall, reachable from upstairs.
	var stair_x:float=-12.42
	var run:=3.6
	var rise:=2.94
	collision(Vector3(stair_x,rise*.5,1.65),Vector3(1.40,.15,sqrt(run*run+rise*rise)),Vector3(-rad_to_deg(atan2(rise,run)),0,0))
	for i in range(13):
		var k:=float(i)/12.0
		timber(arena,Vector3(stair_x,rise*k-.05,-.15+run*k),Vector3(1.47,.14,.32),WOOD)
	wall(Vector3(-10.52,2.94,2.93),Vector3(5.0,.18,1.25),TRIM)
	# Narrow shelf and bar tucked into neutral/positive z, leaves negative-z door corridor clear.
	var bar:=Vector3(-10.5,0,2.55)
	cargo_crate(bar,Vector3(2.1,1.15,.66),0,true)
	cover_barrel(Vector3(-8.9,0,2.85),.8)
	lantern(Vector3(-10.1,2.68,2.75))
	shadow_at(Vector3(-10.8,0,0),8,9)
	label(Vector3(x0+.20,4.72,0),90,"COPPER LANTERN",CREAM,90)

func flags_at(z:float,width:float) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors:Array[Color]=[Color("#ab543c"),Color("#425e7a"),Color("#bb9e68"),Color("#a46a45")]
	for i in range(12):
		var ax:float=-width*.5+float(i)*width/12.0
		var bx:float=ax+width/12.0
		var ay:float=5.1-.70*(1.0-pow(ax/(width*.5),2))
		var by:float=5.1-.70*(1.0-pow(bx/(width*.5),2))
		var a:=Vector3(ax+.08,ay,z)
		var b:=Vector3(bx-.07,by,z)
		var c:Vector3=(a+b)*.5-Vector3(0,.55,.045*sin(i))
		var mid:Vector3=(a+b)*.5+Vector3(0,0,.075)
		var col:Color=colors[i%4]
		for v in [a,mid,c,mid,b,c]:
			st.set_color(col)
			st.add_vertex(v)
	st.generate_normals()
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	if not frontier_mats.has("flags"):
		var m:=StandardMaterial3D.new()
		m.vertex_color_use_as_albedo=true
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.roughness=1
		frontier_mats["flags"]=m
	mi.material_override=frontier_mats["flags"]
	arena.add_child(mi)

func add_contact_shadows() -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for data in contact_shadow_points:
		var p:Vector3=data.p
		p.y=.025
		var w:float=data.w*.5
		var d:float=data.d*.5
		var basis:=Basis(Vector3.UP,deg_to_rad(float(data.a)))
		var corners:=[p+basis*Vector3(-w,0,-d),p+basis*Vector3(w,0,-d),p+basis*Vector3(w,0,d),p+basis*Vector3(-w,0,d)]
		var uvs:=[Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
		for i in [0,2,1,0,3,2]:
			st.set_uv(uvs[i])
			st.add_vertex(corners[i])
	st.generate_normals()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=load("res://assets/frontier_contact.png")
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	mi.material_override=mat
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("frontier_independent",true)
	arena.add_child(mi)

func horizon_frontage() -> void:
	# The outer collision limit is unchanged. The visible backdrop is a row of
	# original frontier buildings and rail fencing instead of a solid brown wall.
	var horizon:=PlaneMesh.new()
	horizon.size=Vector2(144,144)
	var floor_mesh:=MeshInstance3D.new()
	floor_mesh.mesh=horizon
	floor_mesh.position.y=-.035
	var hm:=StandardMaterial3D.new()
	hm.albedo_texture=load("res://assets/frontier_sand.jpg")
	hm.uv1_scale=Vector3(45,45,1)
	hm.roughness=1
	floor_mesh.material_override=hm
	floor_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mesh.set_meta("frontier_independent",true)
	arena.add_child(floor_mesh)
	for side in [-1,1]:
		var z:=float(side)*36.0
		var angle:=0.0 if side==-1 else 180.0
		for i in range(6):
			var x:float=-22.0+float(i)*8.8
			var kind: String = "store" if i%2==0 else "hotel"
			var row:=use_baked(kind,Vector3(x,0,z+float(i%2)*float(side)),angle,.64 if i%2==0 else .60)
			for child in row.find_children("*","MeshInstance3D",true,false):
				var m:=child as MeshInstance3D
				m.lod_bias=.05
				m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fence_run(Vector3(0,0,float(side)*31.8),52.0,0.0)

func bake_fallback_sun_shadow() -> void:
	# Project a few solid static colliders onto the ground for the low graphics
	# tier. This single batch replaces realtime shadows only under heavy load.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in nav_blocks:
		var p:Vector3=b.center
		var size_:Vector3=b.size
		if size_.x*size_.z<.7 or size_.x>45.0 or size_.z>48.0 or p.y>5.0: continue
		var top:float=minf(p.y+size_.y*.5,9.0)
		var rot:=Basis(Vector3.UP,deg_to_rad(float(b.yaw)))
		var points:=PackedVector2Array()
		for x in [-1.0,1.0]:
			for z in [-1.0,1.0]:
				var c:Vector3=p+rot*Vector3(x*size_.x*.5,0,z*size_.z*.5)
				var planar:=Vector2(c.x,c.z)
				points.append(planar)
				points.append(planar+Vector2(-.76,.58)*top)
		var hull:=Geometry2D.convex_hull(points)
		if hull.size()<4: continue
		for i in range(1,hull.size()-2):
			for point in [hull[0],hull[i],hull[i+1]]:
				st.set_color(Color(.09,.055,.04,.22))
				st.add_vertex(Vector3(point.x,.034,point.y))
	var mesh:=st.commit()
	if mesh==null: return
	fallback_sun_shadow=MeshInstance3D.new()
	fallback_sun_shadow.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	fallback_sun_shadow.material_override=mat
	fallback_sun_shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fallback_sun_shadow.set_meta("frontier_independent",true)
	arena.add_child(fallback_sun_shadow)
	fallback_sun_shadow.hide()

func set_fallback_shadows(enabled:bool) -> void:
	if is_instance_valid(fallback_sun_shadow): fallback_sun_shadow.visible=enabled

func setup_world() -> void:
	prepare()
	# Size: 52 by 64 metres with three independent branches and lateral
	# pedestrian cut-throughs; league positions lie well inside the floor.
	collision(Vector3(0,-.25,0),Vector3(54,.5,66),Vector3.ZERO,false)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(54,66)
	var ground:=MeshInstance3D.new()
	ground.mesh=plane
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=load("res://assets/frontier_ground_baked.jpg")
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness=.96
	mat.metallic_specular=.0
	ground.material_override=mat
	ground.set_meta("frontier_independent",true)
	arena.add_child(ground)
	var road_mesh:=PlaneMesh.new()
	road_mesh.size=Vector2(8.9,62.0)
	var road:=MeshInstance3D.new()
	road.mesh=road_mesh
	road.position.y=.008
	road.set_meta("frontier_independent",true)
	var road_mat:=StandardMaterial3D.new()
	road_mat.albedo_texture=load("res://assets/plaza_bricks.jpg")
	road_mat.albedo_color=Color("#d6b7a4")
	road_mat.uv1_scale=Vector3(4.4,31.0,1.0)
	road_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	road_mat.roughness=.92
	road_mat.metallic_specular=.12
	road_mat.normal_enabled=true
	road_mat.normal_texture=load("res://assets/plaza_bricks_n.jpg")
	road_mat.normal_scale=.53
	road.material_override=road_mat
	arena.add_child(road)
	# Shared middle square opens into flanks. Four asymmetric block corners.
	building("saloon",Vector3(10.8,0,-4.8),-58,.92,"COPPER SALOON")
	building("store",Vector3(-10.1,0,-12.2),90,.72,"TRADING CO.")
	building("hotel",Vector3(-10.1,0,12.3),90,.67,"RED ROCK HOTEL")
	building("store",Vector3(10.1,0,12.3),-90,.72,"GENERAL GOODS")
	tavern()
	# East flank central workshop sits outside the lateral crossing at z≈0.
	building("store",Vector3(11.9,0,-15.3),-90,.65,"WORKSHOP")
	# Outer frontage; façades feel like a town, rather than a small flat square.
	for side in [-1,1]:
		var angle:float=-side*90.0
		building("hotel",Vector3(side*25.4,0,-18.0),angle,.69,"SILVER HOUSE" if side==1 else "WESTERN INN",true,true)
		building("store",Vector3(side*25.5,0,-4.5),angle,.70,"",false,true)
		building("hotel",Vector3(side*25.3,0,9.3),angle,.62,"",false,true)
		building("store",Vector3(side*25.5,0,22.0),angle,.66,"",false,true)
	# Lane separation comes from low cover and real structures, not funnel walls.
	for side in [-1,1]:
		for z in [-13.7,13.7]:
			cargo_crate(Vector3(side*3.65,0,z),Vector3(2.1,1.32,1.25),0)
		for z in [-6.4,6.4]:
			cargo_crate(Vector3(side*5.45,0,z),Vector3(1.62,1.46,1.24),16*side)
		for z in [-16.3,16.3]:
			cargo_crate(Vector3(side*15.65,0,z),Vector3(1.4,1.18,1.7),0)
		for z in [-9.7,9.7]:
			cover_barrel(Vector3(side*19.7,0,z),1.1)
		for z in [-2.8,2.8]:
			cargo_crate(Vector3(side*19.3,0,z),Vector3(1.1,1.25,1.40),0)
		for z in [-22.0,22.0]:
			cover_barrel(Vector3(side*7.0,0,z),1.05)
	wagon_cover(Vector3(-5.4,0,1.3),12)
	wagon_cover(Vector3(5.2,0,3.8),-12)
	# Original site details: crates, bales, warm storefront lamps, banners,
	# street props and staggered walkways. Spawn corridors remain clear.
	for p in [Vector3(-5.0,0,4.1),Vector3(5.1,0,-4.4),Vector3(-7.3,0,-5.7),Vector3(7.5,0,5.5)]:
		cover_barrel(p,.88)
	for p in [Vector3(-6.3,0,-17.8),Vector3(6.3,0,17.8),Vector3(-20.0,0,20),Vector3(20,0,-20)]:
		cargo_crate(p,Vector3(1.15,.90,1.0),12)
	for k in [-7.4,7.4]:
		flags_at(k,13)
	# Rail-lined shadowed sidewalk edges and actual physical outer bounds.
	for x in [-26,26]:
		wall(Vector3(x,1.8,0),Vector3(.35,3.6,64),DARK_WOOD)
	for z in [-32,32]:
		collision(Vector3(0,1.65,z),Vector3(52,3.3,.35))
	horizon_frontage()
	# Large ochre geology and water architecture on the horizon are culled
	# separately. They sit beyond play bounds, no costly physics meshes.
	use_baked("rock",Vector3(-33,0,-58),24,2.7)
	use_baked("rock",Vector3(34,0,-65),-17,3.2)
	use_baked("rock",Vector3(-42,0,48),-40,3.2)
	use_baked("rock",Vector3(43,0,53),22,3.0)
	piece("058",Vector3(-24,0,-29),0,Vector3.ONE*1.7)
	piece("059",Vector3(23,0,-30),180,Vector3.ONE*1.7)
	piece("056",Vector3(31,0,20),90)
	add_contact_shadows()
	bake_fallback_sun_shadow()
	build_navigation()
	library.free()
	print("FRONTIER_WORLD_READY nodes=",navigation_nodes.size()," edges=",navigation_edges.size()," cover=",cover_anchors().size())

func _segment_blocked(a:Vector3,b:Vector3) -> bool:
	# Conservative horizontal swept capsule check against gameplay box
	# colliders. Inflated local rectangles implement clearance, not just rays.
	for info in nav_blocks:
		var p:Vector3=info.center
		var s:Vector3=info.size
		var rot:=Basis(Vector3.UP,deg_to_rad(-float(info.yaw)))
		var aa:Vector3=rot*(a-p)
		var bb:Vector3=rot*(b-p)
		var delta:Vector3=bb-aa
		var mn:=0.0
		var mx:=1.0
		var valid:=true
		for axis in [0,2]:
			var h:float=s[axis]*.5+NAV_MARGIN
			if absf(delta[axis])<.00001:
				if absf(aa[axis])>h:
					valid=false
					break
			else:
				var t1:float=(-h-aa[axis])/delta[axis]
				var t2:float=(h-aa[axis])/delta[axis]
				mn=maxf(mn,minf(t1,t2))
				mx=minf(mx,maxf(t1,t2))
				if mn>mx:
					valid=false
					break
		if valid and mn<=mx:
			return true
	return false

func build_navigation() -> void:
	# Dense waypoints across the actual clear floor; no hand-authored edge
	# across scenery. The flanks and two tavern doors are both represented.
	var xs:Array[float]=[-18.0,-15.0,-12.0,-9.0,-6.0,-3.0,0.0,3.0,6.0,9.0,12.0,15.0,18.0]
	var zs:Array[float]=[-26.0,-22.0,-19.0,-16.0,-13.0,-10.0,-7.0,-4.0,-1.6,0.0,1.6,4.0,7.0,10.0,13.0,16.0,19.0,22.0,26.0]
	for x in xs:
		for z in zs:
			var p:=Vector3(x,.12,z)
			if not _segment_blocked(p,p):
				navigation_nodes.append(p)
	# Add actual spawn approaches and doorway centres.
	for z in [-26.0,-24.0,-20.0,-18.0,18.0,20.0,24.0,26.0]:
		for x in [-4.0,-1.35,1.35,4.0]:
			var p:=Vector3(x,.12,z)
			if not _segment_blocked(p,p):
				navigation_nodes.append(p)
	for x in [-14.45,-13.25,-8.60,-7.15]:
		for z in [-1.6,1.6]:
			var p:=Vector3(x,.12,z)
			if not _segment_blocked(p,p):
				navigation_nodes.append(p)
	for i in range(navigation_nodes.size()):
		for j in range(i+1,navigation_nodes.size()):
			var a:Vector3=navigation_nodes[i]
			var b:Vector3=navigation_nodes[j]
			var d:float=a.distance_to(b)
			if d<.10 or d>4.65:
				continue
			if not _segment_blocked(a,b):
				navigation_edges.append(Vector2i(i,j))

func route_nodes() -> Array[Vector3]:
	return navigation_nodes

func route_edges() -> Array[Vector2i]:
	return navigation_edges

func cover_anchors() -> Array[Vector3]:
	var result:Array[Vector3]=[]
	for p in cover_candidates:
		if not _segment_blocked(p,p):
			result.append(p)
	return result

func batch_static_geometry() -> void:
	# Geometry from modular props is combined by shared material *and*
	# spatial sector; avoid destroying frustum culling across the 64m map.
	var groups:Dictionary={}
	var materials:Dictionary={}
	var count:=0
	var tris:int=0
	for child in arena.find_children("*","MeshInstance3D",true,false):
		var n:=child as MeshInstance3D
		if n.mesh==null or not n.is_visible_in_tree() or n.has_meta("frontier_independent"):
			continue
		var sector:=Vector2i(floori(n.global_position.x/12.0),floori(n.global_position.z/12.0))
		for surf in range(n.mesh.get_surface_count()):
			var mat:Material=n.material_override if n.material_override else n.get_active_material(surf)
			if mat==null:mat=arena.material(Color.WHITE)
			var key:=str(mat.get_instance_id())+str(sector)
			if not groups.has(key):
				var t:=SurfaceTool.new()
				t.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key]=t
				materials[key]=mat
			var tool:SurfaceTool=groups[key]
			tool.append_from(n.mesh,surf,n.global_transform)
		n.hide()
		n.queue_free()
		count+=1
	for key in groups:
		var tool:SurfaceTool=groups[key]
		var n:=MeshInstance3D.new()
		n.mesh=tool.commit()
		n.material_override=materials[key]
		arena.add_child(n)
		for i in range(n.mesh.get_surface_count()):
			tris+=n.mesh.surface_get_array_index_len(i)/3 if n.mesh.surface_get_array_index_len(i)>0 else n.mesh.surface_get_array_len(i)/3
	print("ARENA_ART_BATCH ",count," -> ",groups.size()," spatial surfaces, ",tris," triangles")
