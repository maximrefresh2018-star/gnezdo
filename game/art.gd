extends RefCounted
# Visual-only decoration for the original Harbor Shift environment.
# All walkable and collision geometry remains in arena.gd.
var arena: Node3D
var mats := {}
const STONE := Color("#b9aa90")
const DARK := Color("#414e50")
const GLASS := Color("#315462")
const OLIVE := Color("#657448")
const GOLD := Color("#c2a277")
func _init(a: Node3D) -> void:
	arena = a
func textured(n: MeshInstance3D, tex_name: String, tint: Color, repetition := 0.6) -> void:
	var key := "%s%s%.2f" % [tex_name,str(tint),repetition]
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		var t: Texture2D = load("res://assets/"+tex_name+".jpg")
		m.albedo_texture = t
		m.roughness = 0.92
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE*repetition
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mats[key] = m
	n.material_override = mats[key]
func mesh_on(body: Node3D) -> MeshInstance3D:
	for child in body.get_children():
		if child is MeshInstance3D:
			return child
	return null
func b(parent: Node3D,p: Vector3,size: Vector3,c: Color,rot := Vector3.ZERO) -> MeshInstance3D:
	return arena.box(parent,p,size,c,rot)
func textured_box(parent: Node3D,p: Vector3,size: Vector3,tex_name: String,c: Color,rep := 0.6,rot := Vector3.ZERO) -> MeshInstance3D:
	var m := b(parent,p,size,c,rot)
	textured(m,tex_name,c,rep)
	return m
func stone_wall(body: Node3D,size: Vector3) -> void:
	textured(mesh_on(body),"plaster",Color("#b9ad96"),0.6)
	var n := body
	if size.x>size.z:
		b(n,Vector3(0,size.y/2+.065,0),Vector3(size.x+.12,.15,size.z+.15),STONE)
		for p in range(-16,17,4):
			b(n,Vector3(p,0,0),Vector3(.34,size.y+.13,size.z+.19),STONE)
	else:
		b(n,Vector3(0,size.y/2+.065,0),Vector3(size.x+.15,.15,size.z+.12),STONE)
		for p in range(-14,15,4):
			b(n,Vector3(0,0,p),Vector3(size.x+.19,size.y+.13,.34),STONE)
func arch(parent: Node3D, center: Vector3, width: float, height: float, depth: float, c: Color) -> void:
	var r := width/2
	var base_y := center.y+height-r
	for s in [-1,1]:
		b(parent,center+Vector3(s*(r+.09),(height-r)/2,0),Vector3(.185,height-r,depth),c)
	for j in range(9):
		var angle := PI*float(j)/8
		var p := Vector3(center.x+cos(angle)*(r+.04),base_y+sin(angle)*(r+.04),center.z)
		b(parent,p,Vector3(.22,.22,depth),c,Vector3(0,0,rad_to_deg(angle-PI/2)))
func window(parent: Node3D,p: Vector3,w: float,h: float,shutter: Color,shade := true) -> void:
	b(parent,p,Vector3(w+.20,h+.20,.12),STONE)
	b(parent,p+Vector3(0,0,.08),Vector3(w,h,.09),DARK)
	b(parent,p+Vector3(0,0,.135),Vector3(w-.14,h-.13,.055),GLASS)
	b(parent,p+Vector3(0,0,.17),Vector3(.04,h-.10,.03),Color("#ddd4ba"))
	b(parent,p+Vector3(0,.14,.17),Vector3(w-.09,.04,.03),Color("#ddd4ba"))
	b(parent,p+Vector3(0,-h/2-.07,.15),Vector3(w+.32,.105,.32),STONE)
	if shade:
		for s in [-1,1]:
			b(parent,p+Vector3(s*(w/2+.16),0,.12),Vector3(.29,h,.095),shutter)
			for j in range(5):
				b(parent,p+Vector3(s*(w/2+.16),-h/2+.13+j*(h-.25)/4,.18),Vector3(.26,.035,.035),shutter.darkened(.24))
func facade(pos: Vector3,w: float,h: float,depth: float,angle: float,c: Color,shutter: Color,shop := false) -> void:
	var n := Node3D.new()
	arena.add_child(n)
	n.position=pos
	n.rotation_degrees.y=angle
	textured_box(n,Vector3(0,h/2,-depth/2),Vector3(w,h,depth),"plaster",c,0.65)
	textured_box(n,Vector3(0,.38,.015),Vector3(w,.76,.10),"plaster",c.darkened(.20),.65)
	for y in [2.4,4.7,h-.10]:
		if y<h+.10:
			b(n,Vector3(0,y,.10),Vector3(w+.13,.14,.25),STONE)
			b(n,Vector3(0,y-.12,.06),Vector3(w+.05,.06,.18),STONE.darkened(.15))
	for s in [-1,1]:
		for j in range(int(h/.32)):
			b(n,Vector3(s*(w/2-.12),.20+j*.32,.10),Vector3(.28 if j%2==0 else .19,.26,.13),STONE)
	for j in range(3):
		var x := (-1+j)*w*.30
		for fl in range(1,int(h/2.3)):
			window(n,Vector3(x,1.15+fl*2.35,.055),.74,1.18,shutter)
		if j!=1:
			window(n,Vector3(x,1.25,.06),.83,1.35,shutter,false)
	if shop:
		textured_box(n,Vector3(0,1.03,.03),Vector3(1.40,2.0,.13),"wood",Color("#aa9880"),.8)
		arch(n,Vector3(0,.05,.15),1.42,2.15,.22,STONE)
		var awning_y := 2.43
		for j in range(7):
			b(n,Vector3(-1.35+j*.45,awning_y,.53),Vector3(.45,.095,1.18),Color("#b85d45") if j%2==0 else Color("#ead5b1"),Vector3(-13,0,0))
		b(n,Vector3(0,awning_y-.15,1.07),Vector3(3.2,.19,.075),Color("#ac543d"))
		b(n,Vector3(0,2.87,.13),Vector3(2.4,.33,.13),DARK)
		arena.make_sign(n,Vector3(0,2.87,.215),"PORTO VECCHIO",Color("#f1e4c8"),30)
	else:
		textured_box(n,Vector3(0,1.02,.04),Vector3(1.20,1.92,.1),"wood",Color("#947853"),.8)
		arch(n,Vector3(0,.07,.14),1.25,2.15,.16,STONE)
		b(n,Vector3(0,1.0,.15),Vector3(.045,1.68,.04),DARK)
		b(n,Vector3(.22,1.0,.18),Vector3(.10,.055,.05),GOLD)
	# ridge roofs; tile detail is texture, not hundreds of polygons
	for s in [-1,1]:
		var dz: float = -depth/2 + s*depth/4
		textured_box(n,Vector3(0,h+.25,dz),Vector3(w+.56,.15,depth/2+.30),"roof",Color.WHITE,.65,Vector3(s*19,0,0))
	b(n,Vector3(0,h+.65,-depth/2),Vector3(w+.45,.15,.25),Color("#98533b"))
	for j in range(2):
		var tx: float = (-1+j*2)*w*.22
		b(n,Vector3(tx,h+.60,-depth*.64),Vector3(.42,.93,.42),c.darkened(.20))
		b(n,Vector3(tx,h+1.08,-depth*.64),Vector3(.53,.13,.53),STONE)
func barrel(parent: Node3D,p: Vector3,col: Color) -> void:
	var c := CylinderMesh.new()
	c.top_radius=.31;c.bottom_radius=.31;c.height=.78;c.radial_segments=18
	var n: MeshInstance3D=arena.mesh(parent,c,p,col)
	n.material_override.roughness=.65
	for y in [-.29,.29]:
		var ring := CylinderMesh.new()
		ring.top_radius=.33;ring.bottom_radius=.33;ring.height=.065;ring.radial_segments=18
		arena.mesh(parent,ring,p+Vector3(0,y,0),DARK)
	var cap := CylinderMesh.new();cap.top_radius=.29;cap.bottom_radius=.29;cap.height=.035;cap.radial_segments=18
	arena.mesh(parent,cap,p+Vector3(0,.4,0),col.lightened(.23))
func planter(parent: Node3D,p: Vector3) -> void:
	b(parent,p+Vector3(0,.22,0),Vector3(1.35,.44,.73),Color("#b68a65"))
	b(parent,p+Vector3(0,.45,0),Vector3(1.43,.12,.79),STONE)
	for x in [-.43,0,.43]:
		arena.ball(parent,p+Vector3(x,.69,0),Vector3(.59,.62,.48),OLIVE.lightened(abs(x)*.25))
	arena.ball(parent,p+Vector3(0,.82,.04),Vector3(.70,.58,.54),Color("#778e48"))
func lamp(parent: Node3D,p: Vector3) -> void:
	b(parent,p+Vector3(0,.13,0),Vector3(.35,.25,.35),STONE)
	b(parent,p+Vector3(0,1.70,0),Vector3(.10,3.10,.10),DARK)
	b(parent,p+Vector3(0,3.28,0),Vector3(.42,.11,.21),DARK)
	b(parent,p+Vector3(0,3.18,0),Vector3(.34,.18,.18),Color("#f0dbab"))
	b(parent,p+Vector3(0,3.36,0),Vector3(.49,.09,.26),DARK)
func crate(body: Node3D,sz: Vector3) -> void:
	textured(mesh_on(body),"wood",Color("#bbac93"),1.0)
	for s in [-1,1]:
		for x in [-1,1]:
			b(body,Vector3(x*(sz.x/2-.11),0,s*(sz.z/2+.025)),Vector3(.14,sz.y,.09),DARK)
		for h in [-1,1]:
			b(body,Vector3(0,h*(sz.y/2-.07),s*(sz.z/2+.026)),Vector3(sz.x,.12,.09),DARK)
		b(body,Vector3(0,0,s*(sz.z/2+.046)),Vector3(sz.x*.95,.105,.07),DARK,Vector3(0,0,s*35))
	b(body,Vector3(0,sz.y/2+.026,0),Vector3(sz.x+.04,.07,sz.z+.04),STONE.darkened(.20))
func cypress(parent: Node3D,p: Vector3,height: float) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius=.09;trunk.bottom_radius=.14;trunk.height=height*.55;trunk.radial_segments=9
	arena.mesh(parent,trunk,p+Vector3(0,height*.27,0),Color("#715844"))
	# Layer varied foliage clusters for a natural silhouette without many polygons.
	for i in range(7):
		var k: float = float(i)/6.0
		var radius: float = lerpf(1.25,.25,k)
		var offset := Vector3(sin(i*2.7)*.15,height*(.46+k*.48),cos(i*2.6)*.13)
		arena.ball(parent,p+offset,Vector3(radius,height*.38,radius*.90),Color("#566f3a").lightened(.05*(i%3)))
func finish_world() -> void:
	# Two opposing streets behind solid boundary; facades face player camera across the courtyard.
	facade(Vector3(-12,0,-18.0),7.8,7.0,4.7,0,Color("#d6aa83"),Color("#3a6e5c"),true)
	facade(Vector3(-4.2,0,-18.05),7.7,5.6,5.0,0,Color("#c79d73"),Color("#4f6966"))
	facade(Vector3(4.0,0,-18.1),8.5,8.0,5.5,0,Color("#c88e7e"),Color("#4d7277"),true)
	facade(Vector3(12.5,0,-18.0),7.9,6.6,4.8,0,Color("#b8c5b7"),Color("#577f6f"))
	for i in range(3):
		facade(Vector3(-18.4,0,-11.8+i*11.7),10.6,6.5+(i%2)*1.5,4.7,90,Color("#dfc095").darkened(i*.05),Color("#637b69"),i==1)
		facade(Vector3(18.4,0,-11.8+i*11.7),10.6,6.3+((i+1)%2)*1.5,4.7,-90,Color("#a8b8b1").darkened(i*.03),Color("#5d6460"),i==1)
	facade(Vector3(-8.5,0,18.3),12.5,6.6,4.5,180,Color("#c8ab8b"),Color("#65735e"))
	facade(Vector3(8.5,0,18.3),12.5,8.0,4.5,180,Color("#c08c74"),Color("#53736b"))
	for p in [Vector3(-15,0,-15.9),Vector3(-11,0,-16.0),Vector3(14,0,-16.0),Vector3(16,0,10.5),Vector3(-16,0,2.7)]:
		cypress(arena,p,4.2 if p.x>0 else 5.0)
	# Stone portal and banners on north wall, decorative and out of traffic.
	var n := Node3D.new(); arena.add_child(n); n.position=Vector3(0,0,-16.70)
	b(n,Vector3(0,1.21,.06),Vector3(3.8,2.42,.12),Color("#57656a"))
	arch(n,Vector3(0,.06,.18),3.7,3.15,.3,STONE)
	for x in [-4.3,4.3]:
		b(n,Vector3(x,2.1,.12),Vector3(1.00,2.15,.08),Color("#1a5969"))
		b(n,Vector3(x,2.88,.18),Vector3(1.09,.075,.09),GOLD)
		arena.make_sign(n,Vector3(x,2.45,.19),"07",Color("#ead4a6"),50)
	for p in [Vector3(-16.5,0,-6),Vector3(16.5,0,6),Vector3(-16.5,0,11),Vector3(16.5,0,-11)]:
		planter(arena,p)
	for p in [Vector3(-16,0,-14),Vector3(16,0,-14),Vector3(-16,0,14),Vector3(16,0,14)]:
		lamp(arena,p)
	for p in [Vector3(-11.8,.4,-1.7),Vector3(11.8,.4,1.7),Vector3(-10.8,.4,-1.7),Vector3(10.8,.4,1.7)]:
		barrel(arena,p,Color("#72888a"))

func batch_static_geometry() -> void:
	# The mobile renderer doesn't need a draw call for each shutter, stone or roof tile.
	# Combine static art by material in world space; physics nodes and labels remain separate.
	var groups: Dictionary = {}
	var materials: Dictionary = {}
	var count := 0
	for child in arena.find_children("*","MeshInstance3D",true,false):
		var n := child as MeshInstance3D
		if n.mesh == null or n.material_override == null:
			continue
		var key := n.material_override.get_instance_id()
		if not groups.has(key):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = tool
			materials[key] = n.material_override
		var tool: SurfaceTool = groups[key]
		tool.append_from(n.mesh,0,n.global_transform)
		n.queue_free()
		count += 1
	for key in groups:
		var tool: SurfaceTool = groups[key]
		var merged := MeshInstance3D.new()
		merged.mesh = tool.commit()
		merged.material_override = materials[key]
		arena.add_child(merged)
	print("ARENA_ART_BATCH ",count," -> ",groups.size()," surfaces")
