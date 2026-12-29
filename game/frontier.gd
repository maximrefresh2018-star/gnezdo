extends "res://game/art.gd"
# Original, walkable frontier trading post. Public-domain kit components are reassembled
# into our own arena and mixed with custom collisions, stairs, interiors and materials.
var library: Node3D
var modules := {}
var frontier_mats := {}
var plaza_mats := {}
const TIMBER := Color("#73503b")
const TRIM := Color("#9a6946")
const GREEN := Color("#7d9d86")
const CREAM := Color("#e0cba0")
const IRON := Color("#4c4a43")
const RED := Color("#af5848")
const SKYBLUE := Color("#81a6b0")

func prepare() -> void:
	library = (load("res://assets/frontier_kit.glb") as PackedScene).instantiate()
	for n in library.find_children("*","Node3D",true,false):
		var id := str(n.name).substr(5,3) if str(n.name).begins_with("PART_") else ""
		if id.is_valid_int() and not modules.has(id):
			modules[id]=n
	print("FRONTIER_KIT_PARTS ", modules.size())

func paint(n: MeshInstance3D, key: String, tint := Color.WHITE, rep := .5, bump := .35) -> void:
	var id := key+str(tint)+str(rep)+str(bump)
	if not frontier_mats.has(id):
		var m:=StandardMaterial3D.new()
		m.albedo_color=tint
		m.albedo_texture=load("res://assets/frontier_"+key+".jpg")
		m.normal_enabled=true
		m.normal_texture=load("res://assets/frontier_"+key+"_n.jpg")
		m.normal_scale=bump
		m.uv1_triplanar=true
		m.uv1_world_triplanar=true
		m.uv1_scale=Vector3.ONE*rep
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness=.86
		frontier_mats[id]=m
	n.material_override=frontier_mats[id]

func timber(parent: Node3D,p:Vector3,s:Vector3,tint:=TIMBER,rotation:=Vector3.ZERO,kind:="wood",rep:=.65) -> MeshInstance3D:
	var n:MeshInstance3D=arena.box(parent,p,s,tint,rotation)
	paint(n,kind,tint,rep)
	return n

func collision(p:Vector3,s:Vector3,rotation:=Vector3.ZERO) -> StaticBody3D:
	var n:=StaticBody3D.new()
	arena.add_child(n)
	n.position=p;n.rotation_degrees=rotation;n.collision_layer=1;n.collision_mask=0
	var c:=CollisionShape3D.new()
	var shape:=BoxShape3D.new();shape.size=s
	c.shape=shape;n.add_child(c)
	return n

func wall(p:Vector3,s:Vector3,tint:=TIMBER,rotation:=Vector3.ZERO,kind:="wood",rep:=.65) -> StaticBody3D:
	var n:=collision(p,s,rotation)
	timber(n,Vector3.ZERO,s,tint,Vector3.ZERO,kind,rep)
	return n

func piece(id:String,pos:Vector3,angle:=0.0,sz:=Vector3.ONE,open_door:=false) -> Node3D:
	if not modules.has(id):
		push_error("Missing kit part "+id)
		return Node3D.new()
	var n:Node3D=modules[id].duplicate(0)
	arena.add_child(n); n.position=pos; n.rotation_degrees=Vector3(0,angle,0); n.scale=sz
	for o in n.find_children("*","Node3D",true,false):
		if open_door and ("batwing" in str(o.name).to_lower() or "door-" in str(o.name).to_lower()):
			o.visible=false
	for o in n.find_children("*","MeshInstance3D",true,false):
		var mesh_o:=o as MeshInstance3D
		# Add uniform roughness and subtle warm grading, preserve original material textures.
		for surf in range(mesh_o.mesh.get_surface_count()):
			var mat:=mesh_o.mesh.surface_get_material(surf)
			if mat is StandardMaterial3D:
				var k:="kit_%s"%mat.get_instance_id()
				if not frontier_mats.has(k):
					var own:=mat.duplicate() as StandardMaterial3D
					own.roughness=.87
					own.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					frontier_mats[k]=own
				mesh_o.set_surface_override_material(surf,frontier_mats[k])
	return n

func label(p:Vector3,angle:float,t:String,c:Color,px:=70) -> void:
	var n:=Node3D.new();arena.add_child(n);n.position=p;n.rotation_degrees.y=angle
	arena.make_sign(n,Vector3.ZERO,t,c,px)

func across(side:int,z:float,id:String,tint:Color,shop:String,open:=false) -> void:
	var shift:float=1.65 if open else 0.0
	var x:float=side*(6.2+shift)
	var angle:float=-side*90.0
	piece(id,Vector3(x,0,z),angle,Vector3(1,1.08,1),open)
	# Geometry behind the facade is real, rather than a painted backdrop.
	var long:float=1.6
	if open:
		for off in [-1.12,1.12]:
			collision(Vector3(x,1.45,z+off),Vector3(.34,2.9,.94))
		collision(Vector3(x,4.2,z),Vector3(.34,3.0,3.2))
	else:
		collision(Vector3(x,2.75,z),Vector3(.30,5.5,3.2))
	piece("008",Vector3(side*(4.25+shift),-.28,z),angle)
	var covered:bool=absf(z)<4.0 or (side==-1 and z>4.0) or (side==1 and z < -4.0)
	if covered:
		piece("017" if open else "014",Vector3(side*(4.25+shift),3.25,z),angle)
	# Deep colored boards, turned posts, brackets and fascia.
	if covered:
		timber(arena,Vector3(side*(3.85+shift),3.4,z),Vector3(.18,.22,3.28),TIMBER)
	for offset in ([-1.48,1.48] if covered else []):
		var post:=Vector3(side*(3.9+shift),1.64,z+float(offset))
		wall(post,Vector3(.19,3.28,.19),TIMBER)
		timber(arena,post+Vector3(0,1.24,side*.23),Vector3(.14,.66,.16),TIMBER,Vector3(0,0,side*40))
		timber(arena,post+Vector3(0,-1.34,0),Vector3(.34,.34,.34),TRIM)
	# Real depth, contrasting painted panels, a custom original sign.
	timber(arena,Vector3(x-side*.15,3.58,z),Vector3(.16,.66,2.85),tint,Vector3.ZERO,"wood")
	label(Vector3(x-side*.27,3.58,z),angle,shop,CREAM,64)
	timber(arena,Vector3(side*(9.7+shift),5.55,z),Vector3(7,.22,3.22),TIMBER,Vector3(0,0,side*12),"dark")
	if not open:
		timber(arena,Vector3(side*9.65,2.65,z),Vector3(6.7,5.3,3.16),Color.WHITE if tint.b>tint.r else tint,Vector3.ZERO,"blue" if tint.b>tint.r else "wood")

func light(p:Vector3,energy:float=1.0,range_m:float=5.0) -> void:
	var l:=OmniLight3D.new()
	l.position=p;l.light_color=Color("#ffb760");l.light_energy=energy;l.omni_range=range_m
	l.shadow_enabled=false
	arena.add_child(l)

func interior(side:int) -> void:
	var first:int=arena.get_child_count()
	# Two bays, two entrances, a real room with high ceiling and mezzanine.
	var x:float=side*10.0
	wall(Vector3(side*13.8,2.8,0),Vector3(.32,5.6,6.45),GREEN,Vector3.ZERO,"wall",.5)
	for z in [-3.35,3.35]:
		wall(Vector3(x,2.8,z),Vector3(7.5,5.6,.24),GREEN,Vector3.ZERO,"wall",.55)
		for y in [.18,1.1,3.1,5.3]:
			timber(arena,Vector3(x,y,z-signf(z)*.15),Vector3(7.5,.17,.12),TIMBER)
	for i in range(7):
		var z:float=-3.0+i
		timber(arena,Vector3(x,5.48,z),Vector3(7.6,.30,.23),TIMBER)
	timber(arena,Vector3(x,5.66,0),Vector3(7.6,.14,6.65),CREAM,Vector3.ZERO,"wall",.45)
	timber(arena,Vector3(x,.015,0),Vector3(7.6,.04,6.65),Color("#c79764"),Vector3.ZERO,"wood",.48)
	# Mezzanine along rear and sides, usable by the stair ramp.
	wall(Vector3(side*12.3,2.78,0),Vector3(3.0,.22,6.4),TRIM)
	wall(Vector3(side*9.02,2.78,-2.20),Vector3(3.8,.22,2.40),TRIM)
	for z in [-2.9,-2.2,-1.4,-.6,.2,1.0,1.8,2.6]:
		timber(arena,Vector3(side*10.83,3.35,z),Vector3(.11,.93,.12),TIMBER)
	timber(arena,Vector3(side*10.83,3.8,0),Vector3(.17,.18,6.05),TIMBER)
	collision(Vector3(side*10.83,3.35,0),Vector3(.15,.95,6.1))
	# Walkable sloped collision underneath genuinely visible wooden stair treads.
	var run:float=3.8
	var rise:float=2.89
	var center:=Vector3(side*8.15,rise*.5,1.0)
	collision(center,Vector3(1.45,.16,sqrt(run*run+rise*rise)),Vector3(rad_to_deg(atan2(rise,run)),0,0))
	for i in range(14):
		var k:float=float(i)/13.0
		timber(arena,Vector3(side*8.15,rise*k-.06,2.9-run*k),Vector3(1.55,.14,run/14+.10),TRIM)
	timber(arena,Vector3(side*8.15,2.78,-1.23),Vector3(1.5,.14,.66),TRIM)
	# Furniture from the CC0 kit, with collision for large objects.
	piece("028",Vector3(side*12.4,0,1.3),-side*90)
	collision(Vector3(side*12.4,.60,1.3),Vector3(.9,1.2,2.1))
	piece("029",Vector3(side*13.35,0,1.3),-side*90)
	piece("031",Vector3(side*11.9,0,-2.5),0)
	piece("032",Vector3(side*9.55,0,.2),0)
	collision(Vector3(side*9.55,.52,.2),Vector3(1.0,1.04,1.0))
	piece("033",Vector3(side*9.55,0,.95),180)
	piece("033",Vector3(side*9.2,0,-.8),0)
	piece("030",Vector3(side*9.5,0,-2.8),180)
	# Brass chandelier, warm emissive globes, practical light and timber beams.
	var chandelier:=Vector3(x,4.30,0)
	var ring:=TorusMesh.new();ring.inner_radius=.52;ring.outer_radius=.63;ring.rings=24;ring.ring_segments=12
	arena.mesh(arena,ring,chandelier,TIMBER,Vector3(90,0,0))
	timber(arena,chandelier+Vector3(0,.62,0),Vector3(.09,1.25,.09),TIMBER)
	for i in range(6):
		var a:float=i*TAU/6
		var p:=chandelier+Vector3(cos(a)*.59,-.20,sin(a)*.59)
		var glob:MeshInstance3D=arena.ball(arena,p,Vector3(.19,.32,.19),Color("#ffcc76"))
		var m:=glob.material_override.duplicate() as StandardMaterial3D
		m.emission_enabled=true;m.emission=Color("#ffaa44");m.emission_energy_multiplier=1.0
		glob.material_override=m
	light(chandelier+Vector3(0,-.2,0),1.55,7)
	light(Vector3(side*11.8,2.2,2.8),1.05,5.5)
	for i in range(first,arena.get_child_count()):
		var child:Node3D=arena.get_child(i) as Node3D
		if child:child.position.x+=side*1.65
	for z in [-3.35,3.35]:
		wall(Vector3(side*7.0,2.7,z),Vector3(1.70,5.4,.25),Color("#8b9b9f"),Vector3.ZERO,"blue",.5)

func flags() -> void:
	var colors:=[Color("#b84736"),Color("#486c8c"),Color("#d6bd89"),Color("#cb8254")]
	for z in [-10.0,-1.0,8.0]:
		var pts:=PackedVector3Array()
		for i in range(15):
			var x:float=-5.25+float(i)*.75
			var y:float=4.8-.65*(1-pow(x/5.25,2))
			pts.append(Vector3(x,y,z))
		for i in range(pts.size()-1):
			var a:Vector3=pts[i];var b:Vector3=pts[i+1];var v:Vector3=b-a
			var line:=CylinderMesh.new();line.top_radius=.014;line.bottom_radius=.014;line.height=v.length();line.radial_segments=5
			var l:MeshInstance3D=arena.mesh(arena,line,(a+b)*.5,IRON)
			l.quaternion=Quaternion(Vector3.UP,v.normalized())
			var t:=SurfaceTool.new();t.begin(Mesh.PRIMITIVE_TRIANGLES)
			t.add_vertex(a+Vector3(.07,-.04,0));t.add_vertex(b-Vector3(.08,.04,0));t.add_vertex((a+b)*.5-Vector3(0,.52,0))
			t.generate_normals()
			var n:=MeshInstance3D.new();n.mesh=t.commit()
			n.material_override=arena.material(colors[(i+int(z+14))%4]).duplicate()
			n.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
			arena.add_child(n)

func wagon(p:Vector3,angle:float) -> void:
	var n:=Node3D.new();arena.add_child(n);n.position=p;n.rotation_degrees.y=angle
	timber(n,Vector3(0,.82,0),Vector3(1.48,.20,2.4),Color("#946147"))
	for s in [-1,1]:
		timber(n,Vector3(s*.64,1.07,0),Vector3(.12,.54,2.43),Color("#8f4a36"))
		for z in [-.94,.94]:
			var wheel:=piece("053",p+Basis(Vector3.UP,deg_to_rad(angle))*Vector3(s*.83,.0,z),angle+90,Vector3(.74,.74,.74))
			wheel.position.y=p.y
	for z in [-1.17,1.17]:
		timber(n,Vector3(0,1.06,z),Vector3(1.38,.55,.13),Color("#9a5945"))
	for z in [-.94,0.0,.94]:
		for i in range(12):
			var a:float=PI*float(i)/11.0
			var c:=Vector3(cos(a)*.74,1.32+sin(a)*.88,z)
			timber(n,c,Vector3(.13,.13,.11),TRIM)
	# Curved cloth canopy with warm aged cream panels.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(12):
		var a:float=PI*float(i)/12.0;var b:float=PI*float(i+1)/12.0
		var v1:=Vector3(cos(a)*.76,1.34+sin(a)*.89,-1.16)
		var v2:=Vector3(cos(b)*.76,1.34+sin(b)*.89,-1.16)
		var v3:=Vector3(v2.x,v2.y,1.16);var v4:=Vector3(v1.x,v1.y,1.16)
		for v in [v1,v2,v3,v1,v3,v4]:st.add_vertex(v)
	st.generate_normals()
	var canvas:=MeshInstance3D.new();canvas.mesh=st.commit();n.add_child(canvas)
	paint(canvas,"wall",Color("#cfbf9e"),.43,.17)
	canvas.material_override=canvas.material_override.duplicate()
	canvas.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
	collision(p+Vector3(0,1.1,0),Vector3(1.7,2.2,2.5),Vector3(0,angle,0))

# Higher fidelity CC0 assets; individual collision shells are deliberately authored
# for a walkable central plaza with side passages rather than a symmetric corridor.
func plaza_asset(id: String,pos: Vector3,angle: float,scale_: float) -> Node3D:
	var scene := load("res://assets/"+id+".glb") as PackedScene
	var root := scene.instantiate() as Node3D
	arena.add_child(root)
	root.position=pos
	root.rotation_degrees.y=angle
	root.scale=Vector3.ONE*scale_
	for child in root.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		if mi.mesh!=null and id!="covered-wagon" and id!="desert-rock-arch":
			var body:=StaticBody3D.new()
			arena.add_child(body)
			body.collision_layer=1
			body.collision_mask=0
			body.global_transform=mi.global_transform
			var shape:=CollisionShape3D.new()
			shape.shape=mi.mesh.create_trimesh_shape()
			body.add_child(shape)
		for i in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat:
				var key:=str(mat.get_instance_id())
				if plaza_mats.has(key):
					mi.set_surface_override_material(i,plaza_mats[key])
					continue
				var own:=mat.duplicate() as StandardMaterial3D
				own.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				var name_:String=mat.resource_name.to_lower()
				# Grounded western art direction: replace the source kit's pastel
				# palette with aged timber and weathered paints.
				if "facade_boards" in name_:
					# UV-native, single shared texture shader rather than triplanar
					# with separate normal/roughness variants (slow on mobile).
					var tex_name: String = "aged_teal" if id=="saloon" else ("aged_blue" if id=="western-hotel" else "aged_wood")
					own.albedo_texture=load("res://assets/"+tex_name+".jpg")
					own.albedo_color=Color.WHITE
					own.uv1_triplanar=false
					own.normal_enabled=false
				elif "trim" in name_ or "reveal" in name_:
					own.albedo_color=Color("#927657")
					own.uv1_triplanar=false
				elif "side_boards" in name_:
					own.albedo_color=Color("#b49b80")
				elif "glass" in name_:
					own.albedo_color=Color("#705d49")
					own.roughness=.38
				elif "body_pbr" in name_:
					own.albedo_color=Color("#beb09b")
				else:
					own.albedo_color=own.albedo_color*Color("#c8b7a3")
				own.roughness=maxf(.6,own.roughness)
				plaza_mats[key]=own
				mi.set_surface_override_material(i,own)
	return root

func ground_plane(p:Vector3,w:float,d:float,asset:String,repeat:Vector2,tint:Color) -> void:
	var plane:=PlaneMesh.new()
	plane.size=Vector2(w,d)
	var n:MeshInstance3D=arena.mesh(arena,plane,p,tint)
	var m:=StandardMaterial3D.new()
	m.albedo_color=tint
	m.albedo_texture=load("res://assets/"+asset+".jpg")
	m.normal_enabled=true
	m.normal_texture=load("res://assets/"+asset+"_n.jpg")
	m.normal_scale=.75
	m.roughness=.91
	m.uv1_scale=Vector3(repeat.x,repeat.y,1)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	n.material_override=m

func building_shell(pos:Vector3,angle:float,scale_:float,w:float,d:float,front_clear:float=1.5) -> void:
	var transform:=Basis(Vector3.UP,deg_to_rad(angle))
	var body_pos:=pos+transform*Vector3(0,3.8*scale_,-front_clear*scale_)
	collision(body_pos,Vector3(w*scale_,7.6*scale_,(d-front_clear*2)*scale_),Vector3(0,angle,0))

func setup_world() -> void:
	prepare()
	# Road: separate true UV-mapped paved patches, worn sandstone and masonry.
	collision(Vector3(0,-.25,0),Vector3(44,.5,39))
	ground_plane(Vector3(0,0,0),44,39,"frontier_sand",Vector2(12,11),Color("#edd5b3"))
	ground_plane(Vector3(0,.012,5.0),11.4,17.0,"plaza_bricks",Vector2(5.7,8.5),Color("#d4b8aa"))
	ground_plane(Vector3(-5.4,.013,-.6),4.4,10.5,"plaza_bricks",Vector2(2.2,5.3),Color("#cba58c"))
	ground_plane(Vector3(6.6,.013,-4.0),5.0,12.0,"plaza_bricks",Vector2(2.5,6),Color("#cba58c"))
	ground_plane(Vector3(0,.012,-11),13,6,"plaza_bricks",Vector2(6.5,3),Color("#cba58c"))
	# Focal saloon, comparable to the concept composition. North face of square.
	plaza_asset("saloon",Vector3(4.2,0,-12.5),0,.92)
	# Original brand sign and practical glow give the saloon a warm focal point.
	timber(arena,Vector3(4.2,6.98,-7.72),Vector3(4.65,.85,.18),Color("#6c4734"),Vector3.ZERO,"dark")
	timber(arena,Vector3(4.2,7.43,-7.62),Vector3(4.8,.12,.19),Color("#b59469"),Vector3.ZERO,"wood")
	timber(arena,Vector3(4.2,6.54,-7.62),Vector3(4.8,.12,.19),Color("#b59469"),Vector3.ZERO,"wood")
	label(Vector3(4.2,6.94,-7.60),0,"COPPER SALOON",Color("#f5d69c"),114)
	# Warm visible lanterns and a roofed stair with actual ramp collision.
	for px in [1.0,7.4]:
		var shade:MeshInstance3D=arena.ball(arena,Vector3(px,2.65,-7.45),Vector3(.20,.32,.20),Color("#ffbc60"))
		var glowmat:StandardMaterial3D=shade.material_override.duplicate()
		glowmat.emission_enabled=true
		glowmat.emission=Color("#ffaa44")
		glowmat.emission_energy_multiplier=1.6
		shade.material_override=glowmat
		light(Vector3(px,2.6,-7.3),1.1,4.0)
	var stairs_x:=9.75
	var run:=4.3
	var rise:=3.05
	# Stairs rise from plaza to adjacent balcony, with handrails and physical ramp.
	collision(Vector3(stairs_x,rise*.5,-4.3),Vector3(1.38,.16,sqrt(run*run+rise*rise)),Vector3(rad_to_deg(atan2(rise,run)),0,0))
	for i in range(15):
		var k:=float(i)/14.0
		var z:= -2.15-run*k
		timber(arena,Vector3(stairs_x,rise*k-.045,z),Vector3(1.46,.12,.34),Color("#aa8158"))
		if i%4==0:
			for side in [-.73,.73]:
				timber(arena,Vector3(stairs_x+side,rise*k+.42,z),Vector3(.105,.85,.10),Color("#ad8057"))
	for side in [-.73,.73]:
		timber(arena,Vector3(stairs_x+side,rise*.5+.80,-4.3),Vector3(.14,.14,sqrt(run*run+rise*rise)),Color("#c59764"),Vector3(rad_to_deg(atan2(rise,run)),0,0))
	wall(Vector3(stairs_x,3.0,-6.8),Vector3(1.55,.14,1.10),Color("#a77d54"))

	# Asymmetric street frontage, diverse architectural silhouettes.
	plaza_asset("western-hotel",Vector3(15.1,0,-4),-90,.84)
	plaza_asset("general-store",Vector3(-13.1,0,7.8),90,.84)
	plaza_asset("general-store",Vector3(13.0,0,8.5),-90,.83)
	plaza_asset("western-hotel",Vector3(-13.6,0,-8.4),90,.76)
	# Accessible side tavern with two entrances and genuine mezzanine stairs.
	across(-1,-1.6,"000",Color("#587d88"),"COPPER LANTERN",true)
	across(-1,1.6,"000",Color("#587d88"),"COPPER LANTERN",true)
	interior(-1)
	# A solid covered wagon and nearby freight offset the center, leaving both routes open.
	plaza_asset("covered-wagon",Vector3(-4.4,0,.2),18,.88)
	# Freight and a barrel stack add the intended foreground silhouette.
	piece("047",Vector3(-4.7,0,3.8),18)
	collision(Vector3(-4.7,.65,3.8),Vector3(1.35,1.30,1.2))
	piece("048",Vector3(-5.4,.36,3.4),15)
	piece("048",Vector3(-4.1,.36,5.1),0)
	collision(Vector3(-4.1,.45,5.1),Vector3(.75,.9,.75))
	collision(Vector3(-4.4,1.3,.2),Vector3(1.75,2.6,3.4),Vector3(0,18,0))
	for data in [[Vector3(-4.2,0,-1.9),"060",15],[Vector3(-5.8,0,4.0),"047",60],[Vector3(5.9,0,5.2),"043",90],[Vector3(3.2,0,-4.8),"048",0],[Vector3(-2.2,0,-7.2),"050",20]]:
		piece(data[1],data[0],float(data[2]))
		collision(data[0]+Vector3.UP*.48,Vector3(1.25,1.0,1.15))
	for x in [-20.0,20.0]:
		wall(Vector3(x,2.0,0),Vector3(.4,4,36),Color("#97856c"))
	for z in [-18.2,18.2]:
		wall(Vector3(0,1.55,z),Vector3(40,3.1,.4),Color("#b09e83"))
	# Foreground market stalls and skyline beyond playable boundary.
	piece("058",Vector3(-10,0,-21.5),0,Vector3(1.6,1.6,1.6))
	piece("059",Vector3(10,0,-21.5),180,Vector3(1.6,1.6,1.6))
	piece("056",Vector3(16,0,-22.0),0)
	# Small dry grass clusters join rough paving to props without affecting traversal.
	var grass_mat:=StandardMaterial3D.new()
	grass_mat.albedo_color=Color("#b2a05f")
	grass_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	grass_mat.roughness=1.0
	var tufts:=SurfaceTool.new()
	tufts.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cluster in [Vector3(-4.5,0,2.8),Vector3(4.2,0,2.0),Vector3(-6.3,0,4.8),Vector3(6.7,0,-5),Vector3(-5.3,0,-6),Vector3(5.8,0,5.5)]:
		for k in range(15):
			var angle:=float(k)*2.399
			var p:Vector3=cluster+Vector3(cos(angle)*.18,.025,sin(angle)*.18)
			var side:=Vector3(cos(angle)*.025,0,sin(angle)*.025)
			tufts.add_vertex(p-side);tufts.add_vertex(p+side);tufts.add_vertex(p+Vector3(cos(angle)*.13,.14+float(k%4)*.06,sin(angle)*.13))
	tufts.generate_normals()
	var grass:=MeshInstance3D.new()
	grass.mesh=tufts.commit()
	grass.material_override=grass_mat
	arena.add_child(grass)
	flags()
	plaza_asset("desert-rock-arch",Vector3(-10,0,-33),-12,3.0)
	plaza_asset("desert-rock-arch",Vector3(25,0,-41),40,2.7)
	for i in range(10):
		var k:=float(i)
		var n:MeshInstance3D=arena.ball(arena,Vector3(-34+k*8,1.0,-37),Vector3(16,8+sin(k*3)*4,9),Color("#bc8976"))
		n.rotation.y=k
	library.free()
	print("FRONTIER_WORLD_READY")

func batch_static_geometry() -> void:
	# Preserve material assignment of imported submeshes in one batched surface per material.
	var groups:Dictionary={}
	var materials:Dictionary={}
	var count:=0
	for child in arena.find_children("*","MeshInstance3D",true,false):
		var n:=child as MeshInstance3D
		if n.mesh==null or not n.is_visible_in_tree():
			continue
		for surf in range(n.mesh.get_surface_count()):
			var mat:Material=n.material_override if n.material_override else n.get_active_material(surf)
			if mat==null:mat=arena.material(Color.WHITE)
			var key:int=mat.get_instance_id()
			if not groups.has(key):
				var t:=SurfaceTool.new();t.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key]=t;materials[key]=mat
			var tool:SurfaceTool=groups[key]
			tool.append_from(n.mesh,surf,n.global_transform)
		n.hide();n.queue_free();count+=1
	for key in groups:
		var tool:SurfaceTool=groups[key]
		var n:=MeshInstance3D.new();n.mesh=tool.commit();n.material_override=materials[key]
		arena.add_child(n)
	print("ARENA_ART_BATCH ",count," -> ",groups.size()," surfaces")
