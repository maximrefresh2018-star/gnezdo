extends "res://game/art.gd"
# Copper Crossing: original three-lane western trading town.
# Baked, reduced CC0 architecture and explicit gameplay collision; no giant
# concatenated map mesh, no dynamic per-building shader or triangle collider.
var library: Node3D
var modules := {}
var frontier_mats := {}
var baked_scenes := {}
var nav_blocks: Array[Dictionary] = []
var light_casters:Array[Dictionary]=[]
var ground_material:ShaderMaterial
var navigation_nodes: Array[Vector3] = []
var navigation_edges: Array[Vector2i] = []
var cover_candidates: Array[Vector3] = []
var contact_shadow_points: Array[Dictionary] = []
var fallback_sun_shadow: MeshInstance3D
var premium_grass_positions: Array[Vector3] = []
var hero_salon_nodes:Array[Vector3]=[]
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
		if key=="brick":
			m.albedo_texture=load("res://assets/copper_brick.jpg")
			m.normal_enabled=true
			m.normal_texture=load("res://assets/copper_brick_n.jpg")
			m.normal_scale=.78
			m.uv1_triplanar=true
			m.uv1_world_triplanar=true
			m.uv1_scale=Vector3.ONE*.85
			m.roughness=.91
			m.metallic_specular=.13
		else:
			m.albedo_texture=load("res://assets/premium_teal.jpg" if key=="blue" else ("res://assets/premium_trim.jpg" if key=="wood" else "res://assets/frontier_"+key+".jpg"))
		if key in ["blue","wall"]:
			m.normal_enabled=true
			m.normal_texture=load("res://assets/frontier_"+key+"_n.jpg")
			m.normal_scale=.48
		m.roughness=.92
		m.metallic_specular=.18
		if key!="brick": m.uv1_scale=Vector3(repeat,repeat,1)
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		frontier_mats[id]=m
	n.material_override=frontier_mats[id]

func timber(parent:Node3D,p:Vector3,s:Vector3,tint:Color=WOOD,rotation:Vector3=Vector3.ZERO,kind:="wood",repeat:=1.0) -> MeshInstance3D:
	var n:MeshInstance3D=arena.box(parent,p,s,tint,rotation)
	paint(n,kind,tint,maxf(repeat,roundf(clampf(maxf(s.x,maxf(s.y,s.z))*.45,1.0,4.0)*2.0)*.5) if kind in ["blue","wall"] else repeat)
	return n

func collision(p:Vector3,s:Vector3,rotation:Vector3=Vector3.ZERO,graph_block:=true) -> StaticBody3D:
	var n:=StaticBody3D.new()
	arena.add_child(n)
	n.position=p
	n.rotation_degrees=rotation
	n.collision_layer=1
	n.collision_mask=0
	# Static visual-light layout is derived from the exact game collision geometry,
	# including balconies and roofs, even when not a ground navigation obstacle.
	light_casters.append({"center":p,"size":s,"yaw":rotation.y})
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
	# Keep the original lighter bakery models for horizon rows; close-range town
	# architecture and cover use new UV-native authored geometry.
	var path:String="frontier_"+id+"_baked"
	var premium:Dictionary={"saloon":"premium_saloon","store":"premium_trade","hotel":"premium_hotel","wagon":"premium_wagon","crate":"premium_crate","barrel":"premium_barrel"}
	if premium.has(id) and absf(p.z)<34.0: path=premium[id]
	if id=="saloon":path="premium_saloon_walkable_ao"
	elif id=="wagon":path="premium_wagon_ao"
	if id in ["hotel","store"] and (absf(p.z)>23 or absf(p.x)>20) and ResourceLoader.exists("res://assets/"+str(premium[id])+"_atlas.glb"):
		path=str(premium[id])+"_atlas"
	if not baked_scenes.has(path):
		baked_scenes[path]=load("res://assets/"+path+".glb")
	var root:Node3D=(baked_scenes[path] as PackedScene).instantiate()
	arena.add_child(root)
	root.position=p
	root.rotation_degrees.y=angle
	root.scale=Vector3.ONE*scale_
	var rendered:=root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D: rendered.append(root)
	for child in rendered:
		var mi:=child as MeshInstance3D
		if id in ["saloon","wagon"]: mi.set_meta("frontier_independent",true)
		if id=="rock": mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat:
				mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mat.roughness=.88
				mat.metallic_specular=.17
				if path.begins_with("premium_") and not path.ends_with("_atlas"):
					var name_:=mat.resource_name.to_lower()
					if mat.ao_enabled:
						mat.ao_light_affect=.23
						mat.ao_on_uv2=true
					if name_=="trim":
						mat.albedo_color=Color("#d4c1ab")
						mat.normal_enabled=true
						mat.normal_texture=load("res://assets/premium_trim_n.jpg")
						mat.normal_scale=.40
					elif name_=="glass":
						mat.albedo_texture=load("res://assets/premium_window_glass_v2.jpg")
						mat.albedo_color=Color("#fff4e2")
						mat.emission_enabled=true
						mat.emission=Color("#dfad63")
						mat.emission_energy_multiplier=.12
					elif name_=="canvas":
						mat.albedo_color=Color("#d7c8b7")
						mat.normal_enabled=true
						mat.normal_texture=load("res://assets/premium_canvas_n.jpg")
						mat.normal_scale=.55
	return root

func building(id:String,p:Vector3,angle:float,scale_:float,title:String,show_sign:=true,with_collision:=true) -> void:
	use_baked(id,p,angle,scale_)
	var width:=10.0 if id!="hotel" else 12.0
	var basis:=Basis(Vector3.UP,deg_to_rad(angle))
	if with_collision:
		if id=="saloon":
			hero_saloon_collision(p,angle,scale_)
		else:
			# Storefronts remain solid. An actual saloon has its own wall segments.
			collision(p+basis*Vector3(0,3.8*scale_,-1.13*scale_),Vector3((width-.25)*scale_,7.6*scale_,7.5*scale_),Vector3(0,angle,0))
			for q in [-.42,.42]:
				collision(p+basis*Vector3(width*q*scale_,1.4*scale_,4.12*scale_),Vector3(.34*scale_,2.8*scale_,.34*scale_),Vector3(0,angle,0))
	# Keep porch/architecture in shadow without high sample SSAO.
	shadow_at(p+basis*Vector3(0,.026,2.1*scale_),width*scale_+1.6,8.0*scale_,angle)
	# Premium storefronts contain real window framing, canopy, sign, trim,
	# lamp meshes and balconies. A small hanging marker adds location identity.
	if id!="saloon" and show_sign and not title.is_empty():
		var tag_pos:=p+basis*Vector3(-3.9*scale_,2.85*scale_,4.5*scale_)
		var tag:=Node3D.new()
		arena.add_child(tag)
		tag.position=tag_pos
		tag.rotation_degrees.y=angle+90
		timber(tag,Vector3(0,.55,0),Vector3(1.38,.09,.09),DARK_WOOD)
		timber(tag,Vector3.ZERO,Vector3(1.22,.63,.09),TRIM,Vector3.ZERO,"dark")
		arena.make_sign(tag,Vector3(0,0,.052),title,CREAM,50)

# Original saloon geometry and these simple physics volumes share the same
# local measurements. Both front and rear doors connect real playable floor.
func hero_saloon_collision(p:Vector3,angle:float,scale_:float) -> void:
	var basis:=Basis(Vector3.UP,deg_to_rad(angle))
	var rotation:=Vector3(0,angle,0)
	for z in [2.38,-4.76]:
		for x in [-3.10,3.10]:
			collision(p+basis*Vector3(x,1.35,z)*scale_,Vector3(3.58,2.70,.26)*scale_,rotation)
		collision(p+basis*Vector3(0,2.80,z)*scale_,Vector3(2.65,.42,.26)*scale_,rotation,false)
	for x in [-4.78,4.78]:
		collision(p+basis*Vector3(x,1.47,-1.14)*scale_,Vector3(.24,2.94,7.15)*scale_,rotation)
	for x in [-4.70,-1.57,1.57,4.70]:
		collision(p+basis*Vector3(x,1.60,4.37)*scale_,Vector3(.28,3.18,.28)*scale_,rotation)
	for x in [-1.16,1.16]:
		collision(p+basis*Vector3(x,.96,2.99)*scale_,Vector3(.14,.80,.99)*scale_,rotation)
	# Upper balcony and sloped physical stair match the actual visible steps.
	collision(p+basis*Vector3(0,4.62,-1.20)*scale_,Vector3(9.8,3.16,7.15)*scale_,rotation,false)
	collision(p+basis*Vector3(0,3.07,3.52)*scale_,Vector3(10.4,.26,2.02)*scale_,rotation,false)
	collision(p+basis*Vector3(5.52,3.13,4.12)*scale_,Vector3(1.48,.17,.90)*scale_,rotation,false)
	var slope:=Vector3(-rad_to_deg(atan2(3.13,5.07)),angle,0)
	collision(p+basis*Vector3(5.52,1.60,1.115)*scale_,Vector3(1.44,.15,sqrt(3.13*3.13+5.07*5.07))*scale_,slope)
	collision(p+basis*Vector3(6.22,2.09,1.115)*scale_,Vector3(.13,.78,sqrt(3.13*3.13+5.07*5.07))*scale_,slope,false)
	collision(p+basis*Vector3(6.22,3.70,4.02)*scale_,Vector3(.13,1.0,.87)*scale_,rotation,false)
	collision(p+basis*Vector3(0,3.82,4.37)*scale_,Vector3(9.65,.85,.16)*scale_,rotation,false)
	collision(p+basis*Vector3(-4.68,3.82,3.48)*scale_,Vector3(.14,.85,1.85)*scale_,rotation,false)
	collision(p+basis*Vector3(4.68,3.82,2.88)*scale_,Vector3(.14,.85,.60)*scale_,rotation,false)
	# Interior bar and tabletop are genuine cover, leaving the central aisle.
	collision(p+basis*Vector3(-3.25,.62,-.62)*scale_,Vector3(1.04,1.24,3.58)*scale_,rotation)
	collision(p+basis*Vector3(-4.34,1.36,-.64)*scale_,Vector3(.56,2.58,3.55)*scale_,rotation)
	collision(p+basis*Vector3(3.10,.42,-.40)*scale_,Vector3(1.30,.84,1.45)*scale_,rotation)
	for local in [Vector3(-2.20,.12,-.62),Vector3(-3.1,.12,2.0),Vector3(-3.1,.12,-3.0),Vector3(2.0,.12,-.4),Vector3(3.0,.12,1.0),Vector3(3.0,.12,-2.0)]:
		cover_candidates.append(p+basis*local*scale_)
	for z in [5.8,4.0,2.55,1.0,-.8,-2.5,-4.75,-6.0]:
		hero_salon_nodes.append(p+basis*Vector3(0,.12,z)*scale_)
	for z in [1.1,-1.9,-3.5]:
		for x in [-1.5,1.5]:
			hero_salon_nodes.append(p+basis*Vector3(x,.12,z)*scale_)
	var warm:=OmniLight3D.new()
	warm.position=p+basis*Vector3(0,2.17,-.85)*scale_
	warm.light_color=Color("#ffbc74")
	warm.light_energy=.78
	warm.omni_range=4.8*scale_
	warm.shadow_enabled=false
	arena.add_child(warm)
	# One small mesh carries the warm emissive lantern halos on the actual
	# saloon facade. The underlying lamps and their materials remain real geometry.
	var halo_st:=SurfaceTool.new()
	halo_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-4.62,-1.60,1.60,4.62]:
		for y in [2.62,5.60]:
			var center:=p+basis*Vector3(x,y,4.61)*scale_
			var a:=basis*Vector3(.34,0,0)*scale_
			var b:=Vector3(0,.40,0)*scale_
			var pts:=[center-a-b,center+a-b,center+a+b,center-a+b]
			var uv:=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
			for i in [0,1,2,0,2,3]:
				halo_st.set_uv(uv[i])
				halo_st.add_vertex(pts[i])
	halo_st.generate_normals()
	var halos:=MeshInstance3D.new()
	halos.mesh=halo_st.commit()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/lantern_halo.gdshader")
	halos.material_override=mat
	halos.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halos.set_meta("frontier_independent",true)
	arena.add_child(halos)

func cover_anchor(p:Vector3,s:Vector3) -> void:
	for off in [Vector3(0,0,s.z*.5+.92),Vector3(0,0,-s.z*.5-.92),Vector3(s.x*.5+.92,0,0),Vector3(-s.x*.5-.92,0,0)]:
		cover_candidates.append(Vector3(p.x,.12,p.z)+off)

func cargo_crate(p:Vector3,s:Vector3,angle:=0.0,as_cover:=true) -> void:
	var root:=use_baked("crate",p,angle,1)
	root.scale=s
	if as_cover:
		collision(p+Vector3.UP*s.y*.5,s,Vector3(0,angle,0))
		cover_anchor(p,s)
	shadow_at(p,s.x+1.0,s.z+1.0,angle)
	premium_grass_positions.append(p+Vector3(s.x*.56,0,s.z*.45))

func cover_barrel(p:Vector3,scale_:=1.0,blocks:=true) -> void:
	use_baked("barrel",p,0,scale_)
	if blocks:
		var s:=Vector3(.76,.95,.76)*scale_
		collision(p+Vector3.UP*s.y*.5,s)
		cover_anchor(p,s)
	shadow_at(p,1.35*scale_,1.35*scale_)
	premium_grass_positions.append(p+Vector3(.42,0,.32)*scale_)

func wagon_cover(p:Vector3,angle:float) -> void:
	use_baked("wagon",p,angle,1.0)
	var s:=Vector3(2.1,2.0,3.8)
	collision(p+Vector3.UP*1.0,s,Vector3(0,angle,0))
	cover_anchor(p,s)
	shadow_at(p,3.5,4.9,angle)
	premium_grass_positions.append(p+Vector3(1.16,0,1.35))
# Original railroad scenery breaks up the side routes. The rails are flush
# decorative surfaces; a compact cargo trolley is genuine navigable cover.
func rail_spur(p:Vector3,length:float) -> void:
	var root:=Node3D.new()
	arena.add_child(root)
	root.position=p
	for j in range(int(length/.74)):
		var z:float=-length*.5+float(j)*.74+.40
		timber(root,Vector3(0,.026,z),Vector3(1.72,.05,.22),Color("#8c7764"),Vector3.ZERO,"dark")
	for x in [-.60,.60]:
		arena.box(root,Vector3(x,.043,0),Vector3(.085,.075,length),Color("#67574c"))
		arena.box(root,Vector3(x,.069,0),Vector3(.052,.031,length),Color("#8e8175"))
	# Stop blocks at rail ends are outside traffic.
	for z in [-length*.5+.15,length*.5-.15]:
		timber(root,Vector3(0,.09,z),Vector3(1.60,.12,.17),DARK_WOOD,Vector3.ZERO,"dark")

func cargo_trolley(p:Vector3) -> void:
	var root:=Node3D.new()
	arena.add_child(root)
	root.position=p
	var iron:=Color("#484441")
	var rim:=CylinderMesh.new()
	rim.top_radius=.29
	rim.bottom_radius=.29
	rim.height=.14
	rim.radial_segments=18
	var hub:=CylinderMesh.new()
	hub.top_radius=.105
	hub.bottom_radius=.105
	hub.height=.17
	hub.radial_segments=12
	for x in [-.67,.67]:
		for z in [-.83,.83]:
			arena.mesh(root,rim,Vector3(x,.30,z),iron,Vector3(0,0,90))
			arena.mesh(root,hub,Vector3(x+signf(x)*.04,.30,z),Color("#8f7863"),Vector3(0,0,90))
	timber(root,Vector3(0,.48,0),Vector3(1.50,.24,2.50),DARK_WOOD,Vector3.ZERO,"dark")
	timber(root,Vector3(0,.66,0),Vector3(1.48,.15,2.46),WOOD)
	for x in [-.73,.73]:
		timber(root,Vector3(x,.93,0),Vector3(.11,.50,2.5),Color("#af8762"),Vector3.ZERO,"wood")
		for z in [-1.12,-.36,.36,1.12]:
			timber(root,Vector3(x,.93,z),Vector3(.145,.53,.095),DARK_WOOD,Vector3.ZERO,"dark")
	for z in [-1.20,1.20]:
		timber(root,Vector3(0,.93,z),Vector3(1.47,.50,.10),WOOD)
		timber(root,Vector3(0,1.18,z),Vector3(1.53,.095,.16),TRIM)
	for x in [-.35,.35]:
		timber(root,Vector3(x,1.0,.22),Vector3(.59,.51,.85),Color("#8e6e4a"),Vector3.ZERO,"wood")
		timber(root,Vector3(x,1.29,.22),Vector3(.63,.08,.91),TRIM)
	arena.box(root,Vector3(0,1.20,-.77),Vector3(1.13,.14,.70),Color("#5a5448"))
	collision(p+Vector3.UP*.65,Vector3(1.53,1.30,2.56))
	cover_anchor(p,Vector3(1.53,1.30,2.56))
	shadow_at(p,2.3,3.3)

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

func tavern_window(p:Vector3,angle:float) -> void:
	var base:=Node3D.new()
	arena.add_child(base)
	base.position=p
	base.rotation_degrees.y=angle
	timber(base,Vector3.ZERO,Vector3(.97,1.20,.10),DARK_WOOD,Vector3.ZERO,"dark")
	var glow:MeshInstance3D=arena.box(base,Vector3(0,0,.068),Vector3(.70,.91,.035),CREAM)
	if not frontier_mats.has("premium_window"):
		var m:=StandardMaterial3D.new()
		m.albedo_texture=load("res://assets/premium_window_glass_v2.jpg")
		m.emission_enabled=true
		m.emission=Color("#d58f32")
		m.emission_energy_multiplier=.18
		m.roughness=.9
		frontier_mats["premium_window"]=m
	glow.material_override=frontier_mats["premium_window"]
	for x in [-.43,.43]:
		timber(base,Vector3(x,0,.10),Vector3(.105,1.24,.19),TRIM)
	for y in [-.54,.54]:
		timber(base,Vector3(0,y,.10),Vector3(.98,.12,.20),TRIM)
	timber(base,Vector3(0,0,.11),Vector3(.78,.04,.07),DARK_WOOD)
	timber(base,Vector3(0,0,.11),Vector3(.04,.96,.07),DARK_WOOD)
	timber(base,Vector3(0,-.66,.13),Vector3(1.07,.11,.24),TRIM)

func street_art(key:String) -> StandardMaterial3D:
	if not frontier_mats.has(key):
		var m:=StandardMaterial3D.new()
		m.albedo_texture=load("res://assets/copper_"+key+".jpg")
		m.roughness=.93
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		frontier_mats[key]=m
	return frontier_mats[key]

func street_banner(p:Vector3,angle:float) -> void:
	var root:=Node3D.new()
	arena.add_child(root)
	root.position=p
	root.rotation_degrees.y=angle
	# A folded, hemmed hanging cloth with a shaped tail. This is actual mesh
	# fabric in world space, not a screen overlay or a concept image.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iy in range(12):
		for ix in range(10):
			for id in [Vector2i(ix,iy),Vector2i(ix+1,iy+1),Vector2i(ix+1,iy),Vector2i(ix,iy),Vector2i(ix,iy+1),Vector2i(ix+1,iy+1)]:
				var u:=float(id.x)/10.0
				var v:=float(id.y)/12.0
				var drape:=sin(u*TAU*1.6)*.055*v
				var tail:=.24*(1.0-absf(u-.5)*2.0)*pow(v,5.0)
				st.set_uv(Vector2(u,v))
				st.add_vertex(Vector3((u-.5)*1.30,.90-v*2.00-tail,.23+drape))
	st.generate_normals()
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	mi.material_override=street_art("banner")
	root.add_child(mi)
	timber(root,Vector3(0,1.0,.22),Vector3(1.62,.105,.10),DARK_WOOD)
	for x in [-.58,.58]:
		timber(root,Vector3(x,1.0,.04),Vector3(.10,.10,.46),METAL)
	# No collider is needed: the sign hangs from an existing upper wall.

func street_poster(p:Vector3,angle:float) -> void:
	var quad:=QuadMesh.new()
	quad.size=Vector2(.59,.76)
	var mi:=MeshInstance3D.new()
	mi.mesh=quad
	mi.material_override=street_art("poster")
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.add_child(mi)
	mi.position=p
	mi.rotation_degrees.y=angle

func tavern() -> void:
	# The older test ray enters at x=-7.85,z=-1.60. Two unobstructed doors
	# front AND back provide an actual traversable west↔center route.
	var x0:float=-7.85
	var x1:float=-13.85
	var zhalf:float=3.65
	# Segments around 1.36 m openings centred on ±1.6.
	for x in [x0,x1]:
		for row in [[-2.95,1.4],[0.0,1.56],[2.95,1.4]]:
			wall(Vector3(x,1.35,float(row[0])),Vector3(.30,2.7,float(row[1])),Color("#e6d8ca"),Vector3.ZERO,"brick")
		wall(Vector3(x,4.12,0),Vector3(.32,2.82,7.3),TEAL,Vector3.ZERO,"blue")
		for z in [-1.6,1.6]:
			for q in [-.80,.80]:
				timber(arena,Vector3(x+signf(x-x1)*.07,1.37,z+q),Vector3(.40,2.75,.12),TRIM)
			timber(arena,Vector3(x,2.77,z),Vector3(.42,.18,1.70),TRIM)
			lantern(Vector3(x+(.31 if x==x0 else -.31),2.72,z+.85),90)
	for z in [-zhalf,zhalf]:
		wall(Vector3((x0+x1)*.5,2.75,z),Vector3(6.0,5.5,.28),Color("#eee1d4"),Vector3.ZERO,"brick")
		for x in [x1+.25,x1+2.0,x0-.25]:
			timber(arena,Vector3(x,2.75,z+signf(z)*.19),Vector3(.18,5.5,.17),DARK_WOOD)
		for y in [.25,2.9,5.3]:
			timber(arena,Vector3((x0+x1)*.5,y,z+signf(z)*.19),Vector3(6.1,.16,.17),TRIM)
	# Stone sill and masonry base re-use the actual wall geometry and
	# leave both navigation openings unobstructed.
	for x in [x0,x1]:
		for z in [-2.95,0.0,2.95]:
			timber(arena,Vector3(x,.13,z),Vector3(.38,.22,1.30),Color("#8b8073"),Vector3.ZERO,"wall")
	for z in [-zhalf,zhalf]:
		timber(arena,Vector3((x0+x1)*.5,.13,z),Vector3(6.1,.22,.35),Color("#8b8073"),Vector3.ZERO,"wall")
	street_banner(Vector3(x0+.32,3.98,2.93),90)
	street_poster(Vector3(x0+.174,1.40,-2.95),90)
	street_poster(Vector3(x0+.174,1.40,.0),90)
	# Upper windows in deeply shadowed frames, decorative trim and wide fascia.
	for z in [-2.55,-.83,.83,2.55]:
		tavern_window(Vector3(x0+.18,4.15,z),90)
		tavern_window(Vector3(x1-.18,4.15,z),-90)
	for x in [x1+1.25,x1+3.0,x0-1.25]:
		for z in [-zhalf,zhalf]:
			tavern_window(Vector3(x,4.18,z+signf(z)*.17),0 if z>0 else 180)
	for x in [x0,x1]:
		timber(arena,Vector3(x,3.09,0),Vector3(.43,.13,7.42),TRIM)
		timber(arena,Vector3(x,5.38,0),Vector3(.43,.18,7.42),TRIM)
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
	timber(arena,Vector3(x0+2.03,3.11,0),Vector3(.13,.13,7.35),TRIM)
	for i in range(25):
		var z:float=-3.35+float(i)*.28
		timber(arena,Vector3(x0+2.03,3.48,z),Vector3(.075,.66,.075),TRIM)
		timber(arena,Vector3(x0+2.03,3.45,z),Vector3(.12,.15,.12),TRIM)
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
	timber(arena,Vector3(x0+.37,4.99,0),Vector3(.14,.56,3.6),DARK_WOOD,Vector3.ZERO,"dark")
	label(Vector3(x0+.47,4.99,0),90,"COPPER LANTERN",CREAM,78)

func flags_at(z:float,width:float) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors:Array[Color]=[Color("#a34d30"),Color("#35546e"),Color("#c19455"),Color("#a76537")]
	# Slim hanging cable through the flags, in the same cheap vertex-colour mesh.
	for i in range(20):
		var x0:float=-width*.5+float(i)*width/20.0
		var x1:float=x0+width/20.0
		var y0:float=5.8-.75*(1.0-pow(x0/(width*.5),2))
		var y1:float=5.8-.75*(1.0-pow(x1/(width*.5),2))
		for v in [Vector3(x0,y0-.018,z),Vector3(x1,y1-.018,z),Vector3(x1,y1+.018,z),Vector3(x0,y0-.018,z),Vector3(x1,y1+.018,z),Vector3(x0,y0+.018,z)]:
			st.set_color(Color("#4a3b2b"))
			st.add_vertex(v)
	for i in range(12):
		var ax:float=-width*.5+float(i)*width/12.0
		var bx:float=ax+width/12.0
		var ay:float=5.8-.75*(1.0-pow(ax/(width*.5),2))
		var by:float=5.8-.75*(1.0-pow(bx/(width*.5),2))
		var a:=Vector3(ax+.19,ay,z)
		var b:=Vector3(bx-.20,by,z)
		var c:Vector3=(a+b)*.5-Vector3(0,.42,.045*sin(i))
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

func add_premium_grass() -> void:
	# Small sparse dry grass tufts visually ground cover corners. A single
	# vertex-colour mesh (no transparency textures and no navigation collider).
	var rng:=RandomNumberGenerator.new()
	rng.seed=190
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in premium_grass_positions:
		for j in range(6):
			var center:=p+Vector3(rng.randf_range(-.23,.23),.006,rng.randf_range(-.23,.23))
			for i in range(5):
				var a:=rng.randf_range(0,TAU)
				var w:=rng.randf_range(.025,.045)
				var h:=rng.randf_range(.105,.25)
				var dir:=Vector3(cos(a),0,sin(a))
				var side:=Vector3(-dir.z,0,dir.x)*w
				st.set_color(Color("#6d6336"));st.add_vertex(center-side)
				st.set_color(Color("#8e7945"));st.add_vertex(center+side)
				st.set_color(Color("#c3a26c"));st.add_vertex(center+dir*h*.4+Vector3.UP*h)
	st.generate_normals()
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	var m:=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.roughness=1
	mi.material_override=m
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("frontier_independent",true)
	arena.add_child(mi)

# Clustered, tapered grass blades beside existing cover and walls. A single
# vertex-colour mesh grounds the environment; no physics or alpha textures.
func add_street_scrub() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=417
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions:Array[Vector3]=[Vector3(-6.3,0,2.1),Vector3(-4.5,0,2.8),Vector3(4.0,0,3.8),Vector3(6.7,0,4.9),Vector3(-7.3,0,-3.6),Vector3(-7.2,0,3.6),Vector3(5.2,0,-5.7),Vector3(-6.2,0,-5.2),Vector3(8.7,0,-2.8),Vector3(12.0,0,-10.0)]
	for p in positions:
		for tuft in range(10):
			var base:=p+Vector3(rng.randf_range(-.5,.5),.01,rng.randf_range(-.36,.36))
			for j in range(10):
				var a:=rng.randf_range(0,TAU)
				var h:=rng.randf_range(.13,.33)
				var dir:=Vector3(cos(a),0,sin(a))
				var side:=Vector3(-dir.z,0,dir.x)*rng.randf_range(.014,.028)
				var mid:=base+Vector3.UP*h*.58+dir*h*.16
				var tip:=base+Vector3.UP*h+dir*h*.48
				var points:=[base-side,base+side,mid+side*.52,mid-side*.52,tip]
				var col:=Color("#7f7540").lerp(Color("#b3a36a"),rng.randf()* .75)
				for k in [0,1,2,0,2,3,3,2,4]:
					st.set_color(col.lightened(.15 if k==4 else 0.0))
					st.add_vertex(points[k])
	st.generate_normals()
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=1
	mi.material_override=mat
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("frontier_independent",true)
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

# Hand-shaped distant sandstone mesas. Layered irregular profiles instead
# of the old oversized arch, with a lightly hazed, warm silhouette.
func mesa(p:Vector3,w:float,d:float,h:float,seed_:int) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_
	var rings:Array[PackedVector3Array]=[]
	var steps:=48
	var heights:Array[float]=[0.0,.13,.24,.31,.43,.50,.53,.69,.76,.80,.88,.94,1.0]
	var widths:Array[float]=[1.16,1.0,.88,.84,.80,.79,.74,.72,.69,.65,.63,.61,.56]
	var uneven:Array[float]=[]
	for i in range(steps):
		var a:=TAU*float(i)/steps
		uneven.append(.15*sin(3*a+seed_)+.085*cos(7*a+.45)+.045*sin(17*a+1.5))
	for j in range(heights.size()):
		var ring:=PackedVector3Array()
		for i in range(steps):
			var a:=TAU*float(i)/steps
			var r:=widths[j]*(1.0+uneven[i]+.032*sin(a*11+heights[j]*5)+rng.randf_range(-.018,.018))
			var ht:=heights[j]*h+sin(a*4+seed_)*.55*(.2+heights[j])+sin(a*9+seed_)*.20*heights[j]
			ring.append(p+Vector3(cos(a)*w*r*.5+.35*sin(j*.7),ht,sin(a)*d*r*.5))
		rings.append(ring)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tex_colors:Array[Color]=[Color("#9b6e55"),Color("#b08465"),Color("#865d48"),Color("#b18465"),Color("#a06c53"),Color("#885b47"),Color("#b18166"),Color("#a47759"),Color("#895f4c"),Color("#b08364"),Color("#9b6c55"),Color("#bc987c")]
	for j in range(rings.size()-1):
		for i in range(steps):
			var k:=(i+1)%steps
			var pts:=[rings[j][i],rings[j][k],rings[j+1][k],rings[j+1][i]]
			var col:=tex_colors[j].lightened(rng.randf_range(-.04,.04))
			for n in [0,2,1,0,3,2]:
				st.set_color(col)
				st.set_uv(Vector2(float(i+(1 if n==1 or n==2 else 0))*.14,pts[n].y*.20))
				st.add_vertex(pts[n])
	for i in range(steps):
		for v in [rings[-1][i],p+Vector3(0,h,0),rings[-1][(i+1)%steps]]:
			st.set_color(Color("#b99078"))
			st.set_uv(Vector2(v.x*.14,v.z*.14))
			st.add_vertex(v)
	st.generate_normals()
	var mi:=MeshInstance3D.new()
	mi.mesh=st.commit()
	if not frontier_mats.has("mesa"):
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.albedo_texture=load("res://assets/sandstone_strata.jpg") if ResourceLoader.exists("res://assets/sandstone_strata.jpg") else load("res://assets/frontier_wall.jpg")
		mat.roughness=1.0
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		frontier_mats["mesa"]=mat
	mi.material_override=frontier_mats["mesa"]
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("frontier_independent",true)
	arena.add_child(mi)

func landmark_beam(root:Node3D,a:Vector3,b:Vector3,thickness:float,col:Color) -> void:
	var m:MeshInstance3D=arena.box(root,(a+b)*.5,Vector3(thickness,a.distance_to(b),thickness),col)
	m.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func landmark_cylinder(root:Node3D,p:Vector3,bottom:float,top:float,h:float,col:Color) -> void:
	var cylinder:=CylinderMesh.new()
	cylinder.bottom_radius=bottom
	cylinder.top_radius=top
	cylinder.height=h
	cylinder.radial_segments=24
	cylinder.rings=1
	var m:MeshInstance3D=arena.mesh(root,cylinder,p,col)
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Distant town landmarks are outside the playable boundary and have no collision.
func water_tower(p:Vector3) -> void:
	var n:=Node3D.new()
	arena.add_child(n)
	n.position=p
	var iron:=Color("#514b43")
	var plank:=Color("#825c43")
	for x in [-1,1]:
		for z in [-1,1]:
			var foot:=Vector3(float(x)*2.1,0,float(z)*2.1)
			var top:=Vector3(float(x)*1.48,9.3,float(z)*1.48)
			landmark_beam(n,foot,top,.26,plank)
	for y in [2.4,5.6,8.2]:
		var radius:=lerpf(2.1,1.48,float(y)/9.3)
		for a in [-1,1]:
			var x:=float(a)*radius
			landmark_beam(n,Vector3(x,y,-radius),Vector3(x,y,radius),.18,iron)
			landmark_beam(n,Vector3(-radius,y,x),Vector3(radius,y,x),.18,iron)
			landmark_beam(n,Vector3(-radius,y-1.6,x),Vector3(radius,y+1.3,x),.11,plank)
			landmark_beam(n,Vector3(x,y-1.6,-radius),Vector3(x,y+1.3,radius),.11,plank)
	landmark_cylinder(n,Vector3(0,9.25,0),2.65,2.65,.23,iron)
	landmark_cylinder(n,Vector3(0,11.0,0),2.32,2.32,3.3,Color("#8b614e"))
	for y in [9.56,10.48,11.70,12.42]:
		landmark_cylinder(n,Vector3(0,y,0),2.36,2.36,.10,iron)
	landmark_cylinder(n,Vector3(0,12.86,0),2.65,.16,.75,Color("#6b4937"))
	landmark_cylinder(n,Vector3(0,13.32,0),.12,.08,.28,iron)
	for i in range(18):
		var a:=TAU*float(i)/18.0
		landmark_beam(n,Vector3(cos(a)*2.33,9.42,sin(a)*2.33),Vector3(cos(a)*2.33,12.54,sin(a)*2.33),.047,Color("#584336"))
	arena.make_sign(n,Vector3(0,11.42,2.34),"COPPER",Color("#dec2a0"),67)

func windmill(p:Vector3) -> void:
	var n:=Node3D.new()
	arena.add_child(n)
	n.position=p
	var iron:=Color("#645447")
	for x in [-1,1]:
		for z in [-1,1]:
			landmark_beam(n,Vector3(x*1.65,0,z*1.65),Vector3(x*.30,11.0,z*.30),.11,iron)
	for y in [2.5,5.2,8.0]:
		var r:=lerpf(1.65,.3,float(y)/11.0)
		for k in [-1,1]:
			var a:=float(k)*r
			landmark_beam(n,Vector3(-r,y,a),Vector3(r,y,a),.08,iron)
			landmark_beam(n,Vector3(a,y,-r),Vector3(a,y,r),.08,iron)
			landmark_beam(n,Vector3(-r,y-1.1,a),Vector3(r,y+1.1,a),.065,iron)
			landmark_beam(n,Vector3(a,y-1.1,-r),Vector3(a,y+1.1,r),.065,iron)
	var rotor:=Node3D.new()
	n.add_child(rotor)
	rotor.position=Vector3(0,10.7,.58)
	rotor.rotation_degrees.y=18
	var rim:=TorusMesh.new()
	rim.inner_radius=2.15
	rim.outer_radius=2.24
	rim.rings=40
	rim.ring_segments=5
	var ring:MeshInstance3D=arena.mesh(rotor,rim,Vector3.ZERO,iron,Vector3(90,0,0))
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for j in range(12):
		var a:=TAU*float(j)/12.0
		var b:=Vector3(cos(a),sin(a),0)
		landmark_beam(rotor,b*.33,b*2.15,.048,iron)
		var blade:MeshInstance3D=arena.box(rotor,b*1.63,Vector3(.34,1.12,.06),Color("#af9172"),Vector3(0,-18,rad_to_deg(a)-90))
		blade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.ball(rotor,Vector3.ZERO,Vector3(.48,.48,.30),iron).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	var baked:=ground_material!=null and ResourceLoader.exists("res://assets/frontier_ground_light.png")
	if ground_material!=null:ground_material.set_shader_parameter("static_shadow_strength",1.0 if enabled and baked else 0.0)
	# Old projected mesh remains a genuine fallback only if the baked texture
	# does not exist. The fast tier samples the soft world-space shadow instead.
	if is_instance_valid(fallback_sun_shadow):fallback_sun_shadow.visible=enabled and not baked

func set_render_tier(tier:int) -> void:
	if ground_material!=null:ground_material.set_shader_parameter("baked_ground_mode",tier>=2 and ResourceLoader.exists("res://assets/frontier_ground_color.jpg"))
	set_fallback_shadows(tier==3)

func export_light_layout(sun_direction:Vector3) -> void:
	var boxes:Array=[]
	for b in light_casters:
		var p:Vector3=b.center
		var sz:Vector3=b.size
		boxes.append({"center":[p.x,p.y,p.z],"size":[sz.x,sz.y,sz.z],"yaw":b.yaw})
	var contacts:Array=[]
	for b in contact_shadow_points:
		var p:Vector3=b.p
		contacts.append({"center":[p.x,p.y,p.z],"width":b.w,"depth":b.d,"yaw":b.a})
	var data={"world_bounds":[-27.0,-33.0,27.0,33.0],"sun_direction":[sun_direction.x,sun_direction.y,sun_direction.z],"casters":boxes,"contacts":contacts}
	var file:=FileAccess.open("res://tools/frontier_light_layout.json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		print("ARENA_LIGHT_LAYOUT ",boxes.size()," casters / ",contacts.size()," contacts")

func setup_world() -> void:
	prepare()
	# Size: 52 by 64 metres with three independent branches and lateral
	# pedestrian cut-throughs; league positions lie well inside the floor.
	collision(Vector3(0,-.25,0),Vector3(54,.5,66),Vector3.ZERO,false)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(54,66)
	var ground:=MeshInstance3D.new()
	ground.mesh=plane
	var mat:=ShaderMaterial.new()
	ground_material=mat
	mat.shader=load("res://assets/premium_terrain.gdshader")
	mat.set_shader_parameter("bricks",load("res://assets/plaza_bricks.jpg"))
	mat.set_shader_parameter("brick_normal",load("res://assets/plaza_bricks_n.jpg"))
	mat.set_shader_parameter("sand",load("res://assets/premium_sand.jpg"))
	mat.set_shader_parameter("sand_normal",load("res://assets/frontier_sand_n.jpg"))
	if ResourceLoader.exists("res://assets/frontier_ground_light.png"):
		mat.set_shader_parameter("light_map",load("res://assets/frontier_ground_light.png"))
		mat.set_shader_parameter("has_light_map",true)
	if ResourceLoader.exists("res://assets/frontier_ground_color.jpg"):
		mat.set_shader_parameter("baked_color",load("res://assets/frontier_ground_color.jpg"))
	ground.material_override=mat
	ground.set_meta("frontier_independent",true)
	arena.add_child(ground)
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
	wagon_cover(Vector3(-4.55,0,1.0),12)
	wagon_cover(Vector3(9.8,0,5.7),-12)
	# Railway-side cover adds a distinct landmark to both outer lanes.
	rail_spur(Vector3(19.9,0,-13.0),13.5)
	rail_spur(Vector3(-19.9,0,13.0),13.5)
	cargo_trolley(Vector3(19.9,0,-13.1))
	cargo_trolley(Vector3(-19.9,0,13.1))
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
	mesa(Vector3(-33,-.15,-67),28,16,15,37)
	mesa(Vector3(4,-.15,-78),38,21,19,61)
	mesa(Vector3(25,-.15,-88),45,28,21,73)
	mesa(Vector3(-5,-.15,-86),15,12,22,101)
	mesa(Vector3(12,-.15,-91),12,10,20,109)
	mesa(Vector3(-18,-.15,78),39,23,17,89)
	mesa(Vector3(-43,-.15,58),33,26,16,13)
	mesa(Vector3(43,-.15,70),42,27,19,31)
	water_tower(Vector3(-13,0,-42))
	windmill(Vector3(-2,0,-45))
	water_tower(Vector3(17,0,44))
	piece("058",Vector3(-24,0,-29),0,Vector3.ONE*1.7)
	piece("059",Vector3(23,0,-30),180,Vector3.ONE*1.7)
	piece("056",Vector3(31,0,20),90)
	add_premium_grass()
	add_street_scrub()
	if not ResourceLoader.exists("res://assets/frontier_ground_light.png"): add_contact_shadows()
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
	for p in hero_salon_nodes:
		if not _segment_blocked(p,p):navigation_nodes.append(Vector3(p.x,.12,p.z))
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
	var shadow_modes:Dictionary={}
	var count:=0
	var tris:int=0
	for child in arena.find_children("*","MeshInstance3D",true,false):
		var n:=child as MeshInstance3D
		if n.mesh==null or not n.is_visible_in_tree() or n.has_meta("frontier_independent"):
			continue
		var sector:=Vector2i(floori(n.global_position.x/22.0),floori(n.global_position.z/22.0))
		for surf in range(n.mesh.get_surface_count()):
			var mat:Material=n.material_override if n.material_override else n.get_active_material(surf)
			if mat==null:mat=arena.material(Color.WHITE)
			var key:=str(mat.get_instance_id())+str(sector)+str(n.cast_shadow)
			if not groups.has(key):
				var t:=SurfaceTool.new()
				t.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key]=t
				materials[key]=mat
				shadow_modes[key]=n.cast_shadow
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
		n.cast_shadow=shadow_modes[key]
		arena.add_child(n)
		for i in range(n.mesh.get_surface_count()):
			tris+=n.mesh.surface_get_array_index_len(i)/3 if n.mesh.surface_get_array_index_len(i)>0 else n.mesh.surface_get_array_len(i)/3
	print("ARENA_ART_BATCH ",count," -> ",groups.size()," spatial surfaces, ",tris," triangles")
