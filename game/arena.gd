extends Node3D
# Original arcade combat in a fictional simulation arena.
const BLUE := Color("#24bfd7")
const ORANGE := Color("#f78642")
const PALE := Color("#e8f3ee")
const NAVY := Color("#203442")
const METAL := Color("#52636a")
const SPOTS_A := [Vector3(-2.25,0.12,4.7), Vector3(0,0.12,7.2), Vector3(2.25,0.12,4.7)]
const SPOTS_B := [Vector3(-3.2,0.12,-5.6), Vector3(0,0.12,-5.4), Vector3(3.2,0.12,-5.6)]
const ROUND_TIME := 300.0
const HILL_LIMIT := 150
const HILL_RADIUS := 3.5
const HILL_POS := Vector3.ZERO
const MAX_ARMOR := 50.0
const SCORE_LIMIT := 15
var actors: Array = []
var art: RefCounted
var material_cache := {}
var player: CharacterBody3D
var camera: Camera3D
var gun: Node3D
var lobby_figure: Node3D
var hud: Control
var flash: MeshInstance3D
var score := [0,0]
var remaining := ROUND_TIME
var active := false
var finished := false
var yaw := 0.0
var pitch := 0.0
var ammo := 20
var reload_left := 0.0
var fire_left := 0.0
var hit_flash := 0.0
var fire_flash := 0.0
var move_id := -1
var look_id := -1
var move_origin := Vector2.ZERO
var move_now := Vector2.ZERO
var trigger := false
var fire_id := -1
var auto_fire := true
var rng := RandomNumberGenerator.new()
var self_test := false
var objective_mode := true
var capture_owner := -1
var capture_progress := 0.0
var capture_contested := false
var capture_tick := 0.0
var capture_ring: MeshInstance3D
var capture_sign: Label3D
var capture_mat: StandardMaterial3D
var aim_down := false
var medkits := 3
var med_time := 0.0
var med_cooldown := 0.0
var hit_number := 0
var hit_number_time := 0.0
var feed := ""
var feed_time := 0.0
var weapon_slot := 0
var reserve := 100
var ammo_slots := [20, 6]
var reserve_slots := [100, 30]
var weapon_model: Node3D
var secondary_model: Node3D

var nav_points := [Vector3(-12,0,9),Vector3(-12,0,-9),Vector3(12,0,9),Vector3(12,0,-9),Vector3(0,0,7),Vector3(0,0,-7)]

func _ready() -> void:
	rng.seed = 709
	art = preload("res://game/frontier.gd").new(self)
	self_test = "--self-test" in OS.get_cmdline_user_args()
	create_world()
	art.batch_static_geometry()
	make_objective()
	player = make_actor(0, true, SPOTS_A[1])
	make_actor(0, false, SPOTS_A[0])
	make_actor(0, false, SPOTS_A[2])
	for p in SPOTS_B:
		make_actor(1, false, p)
	make_hud()
	make_lobby_display()
	print("ARENA_SCENE_READY actors=",actors.size())
	if DisplayServer.get_name() != "headless":
		call_deferred("report_lobby_rendered")
	if self_test:
		objective_mode = false
		auto_fire = false
		begin_round()
		call_deferred("run_self_test")
	elif "--sim-test" in OS.get_cmdline_user_args():
		self_test = true
		auto_fire = false
		begin_round()
		call_deferred("run_sim_test")

func report_lobby_rendered() -> void:
	for i in range(3):
		await RenderingServer.frame_post_draw
	print("ARENA_LOBBY_RENDERED")

func material(color: Color, rough := 0.85) -> StandardMaterial3D:
	var key := str(color)+str(rough)
	if not material_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		material_cache[key] = m
	return material_cache[key]

func mesh(parent: Node3D, model: Mesh, pos: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = model
	n.material_override = material(color)
	parent.add_child(n)
	n.position = pos
	n.rotation_degrees = rot
	return n

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh(parent,m,pos,color,rot)

func ball(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 12
	m.rings = 6
	var n := mesh(parent,m,pos,color)
	n.scale = size
	return n

func solid(pos: Vector3,size: Vector3,color: Color) -> StaticBody3D:
	var n := StaticBody3D.new()
	add_child(n)
	n.position = pos
	n.collision_layer = 1
	n.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	n.add_child(c)
	box(n,Vector3.ZERO,size,color)
	return n

func make_sign(parent: Node3D,pos: Vector3,title: String,color: Color,scale_px := 58) -> void:
	var l := Label3D.new()
	l.text = title
	l.font_size = scale_px
	l.modulate = color
	l.outline_size = 3
	l.pixel_size = 0.004
	l.no_depth_test = false
	parent.add_child(l)
	l.position = pos

func container(pos: Vector3, color: Color, width := 5.2, depth := 2.4) -> void:
	var n := solid(pos,Vector3(width,2.7,depth),color)
	art.textured(art.mesh_on(n),"plaster",color.darkened(.05),.75)
	for side in [-1,1]:
		for i in range(13):
			var x := -width/2+0.20+i*(width-0.4)/12
			box(n,Vector3(x,0,side*(depth/2+.033)),Vector3(.10,2.40,.11),color.darkened(.29))
			box(n,Vector3(x+.06,0,side*(depth/2+.018)),Vector3(.022,2.40,.045),color.lightened(.14))
		for y in [-1.29,1.29]:
			box(n,Vector3(0,y,side*(depth/2+0.055)),Vector3(width+.08,.14,.17),color.darkened(.36))
			box(n,Vector3(0,y+.045,side*(depth/2+.15)),Vector3(width+.08,.033,.025),color.lightened(.15))
		for x in [-width/2+.05,width/2-.05]:
			box(n,Vector3(x,0,side*(depth/2+.06)),Vector3(.18,2.67,.17),color.darkened(.38))
	for side in [-1,1]:
		box(n,Vector3(side*(width/2+.035),0,0),Vector3(.08,2.42,depth-.20),color.darkened(.18))
		for z in [-depth*.27,0.0,depth*.27]:
			box(n,Vector3(side*(width/2+.089),0,z),Vector3(.12,2.24,.09),METAL)
			for y in [-.94,.97]:
				box(n,Vector3(side*(width/2+.12),y,z),Vector3(.15,.16,.13),NAVY)
		for y in [-.2,.1]:
			box(n,Vector3(side*(width/2+.12),y,depth*.18),Vector3(.16,.06,.36),METAL)
	var sign := Label3D.new()
	sign.text = "PORTO 07"
	sign.modulate = Color("#eadfc9")
	sign.pixel_size = .006
	sign.font_size = 34
	n.add_child(sign)
	sign.position = Vector3(0,.63,depth/2+.10)

func building(x: float,z: float,color: Color) -> void:
	var n := solid(Vector3(x,3.8,z),Vector3(6,7.6,9),color)
	box(n,Vector3(0,4.0,0),Vector3(6.6,0.38,9.45),NAVY)
	box(n,Vector3(0,1.7,-4.55),Vector3(6.1,0.19,0.3),PALE.darkened(0.15))
	for i in range(3):
		for h in range(2):
			var p := Vector3(-1.9+i*1.9,-0.25+h*2.35,4.53)
			box(n,p,Vector3(0.98,1.46,0.14),NAVY)
			box(n,p+Vector3(0,0,0.09),Vector3(0.77,1.21,0.08),Color("#8ac3ce"))
			box(n,p+Vector3(0,0,0.15),Vector3(0.065,1.21,0.08),PALE)
			box(n,p+Vector3(0,-0.72,0.21),Vector3(1.13,0.10,0.40),PALE)

func create_world() -> void:
	var world := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var skymat := ShaderMaterial.new()
	skymat.shader=load("res://assets/frontier_sky.gdshader")
	sky.sky_material = skymat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#d3d9d6")
	e.ambient_light_energy = 0.66
	e.fog_enabled = true
	e.fog_density = 0.0025
	e.fog_light_color = Color("#d6c6b5")
	e.fog_sky_affect = 0.0
	world.environment = e
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43,-40,0)
	sun.light_energy = .83
	sun.light_color = Color("#fff1d2")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 36.0
	sun.shadow_bias = .17
	sun.shadow_normal_bias = 1.45
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits=true
	sun.shadow_blur=1.6
	add_child(sun)
	art.setup_world()

func make_objective() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = HILL_RADIUS-.035
	torus.outer_radius = HILL_RADIUS+.035
	torus.rings = 64
	torus.ring_segments = 8
	capture_ring = mesh(self,torus,HILL_POS+Vector3.UP*.045,PALE)
	capture_mat = StandardMaterial3D.new()
	capture_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	capture_mat.albedo_color = PALE
	capture_ring.material_override = capture_mat
	capture_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	capture_sign = Label3D.new()
	capture_sign.text = "A"
	capture_sign.font_size = 62
	capture_sign.outline_size = 10
	capture_sign.pixel_size = .006
	capture_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	capture_sign.no_depth_test = true
	add_child(capture_sign)
	capture_sign.position = HILL_POS+Vector3.UP*2.35
	capture_ring.hide()
	capture_sign.hide()

func capture_color() -> Color:
	if capture_contested: return Color("#f5cf77")
	if capture_owner == 0: return BLUE
	if capture_owner == 1: return ORANGE
	if absf(capture_progress) > .02:
		return PALE.lerp(BLUE if capture_progress>0 else ORANGE,absf(capture_progress))
	return PALE

func update_objective(delta: float) -> void:
	var count := [0,0]
	var owner_before := capture_owner
	for a in actors:
		var offset: Vector3 = a.position-HILL_POS
		if alive(a) and absf(offset.y)<1.5 and Vector2(offset.x,offset.z).length()<=HILL_RADIUS:
			count[int(a.get_meta("team"))] += 1
	capture_contested = count[0]>0 and count[1]>0
	if not capture_contested and count[0]+count[1]>0:
		var side := 0 if count[0]>0 else 1
		var goal := 1.0 if side==0 else -1.0
		capture_progress = move_toward(capture_progress,goal,delta*.48)
		if (capture_owner==0 and capture_progress<=0) or (capture_owner==1 and capture_progress>=0):
			capture_owner=-1
			capture_tick=0
		if is_equal_approx(capture_progress,goal) and capture_owner!=side:
			capture_owner=side
			score[side]+=5
			print("ARENA_CAPTURED team=",side)
			capture_tick=0
			feed = "ТОЧКА ЗАХВАЧЕНА" if side==0 else "ТОЧКА ПОТЕРЯНА"
			feed_time=2.2
	if capture_owner>=0 and capture_owner==owner_before and not capture_contested and count[1-capture_owner]==0:
		capture_tick+=delta
		if capture_tick>=1.0:
			capture_tick-=1.0
			score[capture_owner]+=1
	capture_mat.albedo_color=capture_color()
	capture_sign.modulate=capture_color()
	if max(score[0],score[1])>=HILL_LIMIT:
		finish_round()

func make_actor(team: int, is_player: bool, pos: Vector3) -> CharacterBody3D:
	var a := CharacterBody3D.new()
	a.collision_layer = 2
	a.collision_mask = 3
	a.floor_snap_length = 0.25
	a.set_meta("team",team)
	a.set_meta("health",100.0)
	a.set_meta("armor",MAX_ARMOR)
	a.set_meta("lane",actors.size()%3-1)
	a.set_meta("home",pos)
	a.set_meta("delay",rng.randf_range(0.4,1.2))
	a.set_meta("respawn",0.0)
	a.set_meta("player",is_player)
	add_child(a)
	a.position = pos
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.78
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position.y = 0.89
	a.add_child(c)
	actors.append(a)
	if is_player:
		camera = Camera3D.new()
		camera.position.y = 1.6
		camera.fov = 68
		camera.near = 0.05
		a.add_child(camera)
		camera.current = true
		make_weapon()
	else:
		make_fighter(a, team)
	return a

func make_fighter(a: CharacterBody3D, team: int) -> void:
	var model := Node3D.new()
	model.name = "Fighter"
	a.add_child(model)
	var team_color := Color("#4b8dd5") if team == 0 else Color("#dc543d")
	var variant:int=actors.size()%2
	var asset:=load("res://assets/ranger_f.glb" if variant==0 else "res://assets/ranger_m.glb") as PackedScene
	var figure:Node3D=asset.instantiate()
	model.add_child(figure)
	figure.rotation.y=PI
	figure.scale=Vector3.ONE*(1.055 if variant==0 else 1.0)
	var outline:=ShaderMaterial.new()
	outline.shader=preload("res://assets/team_outline.gdshader")
	outline.set_shader_parameter("team_tint", team_color)
	for child in figure.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		for surf in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(surf)
			if mat is StandardMaterial3D:
				var own:=mat.duplicate() as StandardMaterial3D
				own.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				own.albedo_texture=load("res://assets/ranger_"+("f" if variant==0 else "m")+"_"+("a" if team==0 else "b")+".jpg")
				own.next_pass=outline
				mi.set_surface_override_material(surf,own)
	var animator := figure.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if animator:
		for anim in animator.get_animation_list():
			animator.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
		animator.play("Ready")
		model.set_meta("animator",animator)
	var emitter := (load("res://assets/pulse_emitter.glb") as PackedScene).instantiate() as Node3D
	model.add_child(emitter)
	emitter.rotation.y = PI
	emitter.position = Vector3(.11,1.24,-.36)
	emitter.scale = Vector3(.70,.70,.70)
	var tag := Label3D.new()
	tag.name="TeamTag"
	a.set_meta("callsign",["ТЕРРА","ВЕКТОР","БЛИК","РАДА","КОБАЛЬТ","ПУЛЬС"][actors.size()-1])
	tag.text = "▼"
	tag.font_size=24
	tag.outline_size=5
	tag.modulate = team_color
	tag.pixel_size = 0.0032
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.03
	a.add_child(tag)

func make_weapon() -> void:
	gun = Node3D.new()
	camera.add_child(gun)
	gun.position = Vector3(0.42,-0.34,-0.56)
	var emitter := (load("res://assets/pulse_emitter.glb") as PackedScene).instantiate() as Node3D
	gun.add_child(emitter)
	weapon_model = emitter
	emitter.rotation.y = PI
	emitter.position = Vector3(0,0,-.08)
	emitter.scale = Vector3(.88,.88,.88)
	secondary_model=emitter.duplicate() as Node3D
	gun.add_child(secondary_model)
	secondary_model.scale=Vector3(1.09,.92,.72)
	for part in secondary_model.find_children("*","MeshInstance3D",true,false):
		var mi:=part as MeshInstance3D
		for surface in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(surface)
			if mat is StandardMaterial3D:
				var own:=mat.duplicate() as StandardMaterial3D
				if "Amber" in mat.resource_name: own.albedo_color=Color("#bb7645")
				elif "indicator" in mat.resource_name: own.albedo_color=Color("#53d7ed")
				mi.set_surface_override_material(surface,own)
	secondary_model.hide()
	var arms := (load("res://assets/view_arms.glb") as PackedScene).instantiate() as Node3D
	gun.add_child(arms)
	arms.rotation.y = PI
	arms.position = emitter.position
	arms.scale = emitter.scale
	flash = ball(gun,Vector3(0,0.03,-0.59),Vector3(0.12,0.10,0.16),Color("#ffe49d"))
	flash.material_override = flash.material_override.duplicate()
	var fm := flash.material_override as StandardMaterial3D
	fm.emission_enabled = true
	fm.emission = Color("#ffe4a0")
	flash.visible = false

func make_lobby_display() -> void:
	# The showcase uses the actual saloon interior, then begin_round restores the spawn.
	player.position=Vector3(-1.5,0.12,6.8)
	player.rotation.y=0.0
	lobby_figure = Node3D.new()
	camera.add_child(lobby_figure)
	lobby_figure.position = Vector3(1.08,-1.33,-2.16)
	lobby_figure.rotation.y = -0.15
	var base := CylinderMesh.new()
	base.top_radius = .44
	base.bottom_radius = .53
	base.height = .46
	base.radial_segments = 24
	mesh(lobby_figure,base,Vector3(0,-.235,0),Color("#354d53"))
	var trim := CylinderMesh.new()
	trim.top_radius = .46
	trim.bottom_radius = .46
	trim.height = .05
	trim.radial_segments = 24
	mesh(lobby_figure,trim,Vector3(0,-.045,0),Color("#76a1a5"))
	var figure: Node3D = (load("res://assets/ranger_m.glb") as PackedScene).instantiate()
	lobby_figure.add_child(figure)
	var animator := figure.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if animator:
		animator.get_animation("Ready").loop_mode = Animation.LOOP_LINEAR
		animator.play("Ready")
	var emitter: Node3D = (load("res://assets/pulse_emitter.glb") as PackedScene).instantiate()
	lobby_figure.add_child(emitter)
	emitter.position = Vector3(0,1.29,.30)
	emitter.scale = Vector3(.65,.65,.65)
	var fill:=OmniLight3D.new()
	lobby_figure.add_child(fill)
	fill.position=Vector3(-1.0,1.75,1.48)
	fill.light_color=Color("#ffdfbb")
	fill.light_energy=1.5
	fill.omni_range=3.0
	gun.hide()

func make_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_script(load("res://game/hud.gd"))
	hud.set("arena",self)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE

func begin_round() -> void:
	score = [0,0]
	remaining = ROUND_TIME
	capture_owner=-1
	capture_progress=0
	capture_contested=false
	capture_tick=0
	capture_ring.visible=objective_mode
	capture_sign.visible=objective_mode
	feed_time=0
	medkits=3
	med_time=0
	med_cooldown=0
	active = true
	finished = false
	lobby_figure.hide()
	gun.show()
	print("ARENA_MATCH_STARTED")
	yaw = 0.0
	pitch = 0.0
	for a in actors:
		reset_actor(a)
	if not OS.has_feature("mobile") and not self_test:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func reset_actor(a: CharacterBody3D) -> void:
	a.position = a.get_meta("home")
	a.velocity = Vector3.ZERO
	a.visible = true
	a.collision_layer = 2
	a.set_meta("health",100.0)
	a.set_meta("armor",MAX_ARMOR if objective_mode else 0.0)
	a.set_meta("respawn",0.0)
	if a == player:
		weapon_slot=0
		ammo_slots=[20,6]
		reserve_slots=[100,30]
		reserve=100
		aim_down=false
		weapon_model.show()
		secondary_model.hide()
		ammo = 20
		reload_left = 0.0
		fire_left = 0.0
		camera.rotation.x = 0.0
		a.rotation.y = 0.0
		yaw = 0.0
		pitch = 0.0

func alive(a: CharacterBody3D) -> bool:
	return float(a.get_meta("health")) > 0.0

func damage(target: CharacterBody3D, amount: float, source_team: int) -> void:
	if not active or not alive(target) or int(target.get_meta("team")) == source_team:
		return
	var armor := float(target.get_meta("armor",0.0))
	var absorbed := minf(armor,amount)
	target.set_meta("armor",armor-absorbed)
	var health := maxf(0,float(target.get_meta("health"))-(amount-absorbed))
	target.set_meta("health",health)
	if target == player:
		hit_flash = 0.17
	if health <= 0.0:
		score[source_team] += 3 if objective_mode else 1
		feed = "СИНИЕ +3" if source_team==0 else "ОРАНЖЕВЫЕ +3"
		feed_time=1.6
		target.set_meta("respawn",2.5)
		if target==player: med_time=0
		target.collision_layer = 0
		if target != player:
			target.visible = false
		if score[source_team] >= (HILL_LIMIT if objective_mode else SCORE_LIMIT):
			finish_round()

func finish_round() -> void:
	active = false
	finished = true
	capture_ring.hide()
	capture_sign.hide()
	lobby_figure.show()
	gun.hide()
	move_id = -1
	look_id = -1
	trigger = false
	fire_id = -1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func ray_hit(from: Vector3, to: Vector3, source: CharacterBody3D) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from,to,3,[source.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func magazine_size() -> int:
	return 20 if weapon_slot==0 else 6

func switch_weapon() -> void:
	if not active or not alive(player): return
	ammo_slots[weapon_slot]=ammo
	reserve_slots[weapon_slot]=reserve
	weapon_slot=1-weapon_slot
	print("ARENA_WEAPON_SLOT ",weapon_slot)
	ammo=ammo_slots[weapon_slot]
	reserve=reserve_slots[weapon_slot]
	reload_left=0
	gun.rotation.z=0
	aim_down=false
	fire_left=.24
	weapon_model.visible=weapon_slot==0
	secondary_model.visible=weapon_slot==1
	if ammo==0: reload_weapon()

func use_medkit() -> void:
	if active and alive(player) and medkits>0 and med_cooldown<=0 and float(player.get_meta("health"))<100:
		medkits-=1
		med_time=2.0
		med_cooldown=5.0

func reload_weapon() -> void:
	if reload_left <= 0.0 and ammo < magazine_size() and reserve>0:
		reload_left = 1.05 if weapon_slot==0 else 1.4

func shoot(force := false) -> bool:
	if not active or not alive(player) or fire_left > 0.0 or reload_left > 0.0:
		return false
	var from := camera.global_position
	var hit := ray_hit(from,from-camera.global_basis.z*45,player)
	var target = hit.get("collider",null)
	var enemy: bool = target is CharacterBody3D and target in actors and int(target.get_meta("team")) != 0
	if not force and not enemy:
		return false
	if ammo == 0:
		reload_weapon()
		return false
	ammo -= 1
	fire_left = 0.18 if weapon_slot==0 else .7
	fire_flash = 0.065
	if enemy:
		var amount := 25.0 if weapon_slot==0 else 45.0
		hit_number=int(amount)
		hit_number_time=.48
		damage(target,amount,0)
	if ammo == 0:
		reload_weapon()
	return true

func nearest_enemy(a: CharacterBody3D) -> CharacterBody3D:
	var best: CharacterBody3D = null
	var distance := INF
	for other in actors:
		if alive(other) and other.get_meta("team") != a.get_meta("team"):
			var d: float = a.position.distance_squared_to(other.position)
			if d < distance:
				distance = d
				best = other
	return best

func bot_tick(a: CharacterBody3D,delta: float) -> void:
	var enemy := nearest_enemy(a)
	if enemy == null:
		return
	var d := enemy.position-a.position
	d.y = 0
	if d.length() < 0.02:
		return
	var direction := d.normalized()
	a.rotation.y = lerp_angle(a.rotation.y,atan2(-direction.x,-direction.z),delta*9)
	var from := a.global_position+Vector3.UP*1.22
	var to := enemy.global_position+Vector3.UP*1.2
	var hit := ray_hit(from,to,a)
	var seen: bool = hit.get("collider") == enemy
	var hill_offset: Vector3 = HILL_POS-a.position
	hill_offset.y=0
	var going_to_hill: bool = objective_mode and hill_offset.length()>HILL_RADIUS-0.8
	if going_to_hill or not seen or d.length()>7.0:
		var preferred := direction
		if going_to_hill:
			var lane: float = float(a.get_meta("lane"))
			var waypoint := HILL_POS+Vector3(lane*1.35,0,0)
			preferred=(waypoint-a.position).slide(Vector3.UP).normalized()
		var walk_from := a.global_position+Vector3.UP*.48
		var obstacle := ray_hit(walk_from,walk_from+preferred*1.7,a)
		if not obstacle.is_empty() and obstacle.get("collider") is StaticBody3D:
			var left := preferred.rotated(Vector3.UP,PI/2)
			var right := -left
			preferred = left if ray_hit(walk_from,walk_from+left*2.0,a).is_empty() else right
		a.velocity.x = preferred.x*2.6
		a.velocity.z = preferred.z*2.6
	else:
		var strafe: Vector3 = direction.rotated(Vector3.UP,PI/2)*cos(remaining*1.1+float(a.get_meta("lane"))*2.0)*1.25
		a.velocity.x = strafe.x
		a.velocity.z = strafe.z
	a.velocity.y = maxf(a.velocity.y-9.8*delta,-12.0)
	a.move_and_slide()
	var delay := float(a.get_meta("delay"))-delta
	if seen and d.length()<18.0 and delay<=0.0:
		damage(enemy,11.0,int(a.get_meta("team")))
		delay = rng.randf_range(0.65,1.25)
	a.set_meta("delay",delay)
	var tag := a.get_node("TeamTag") as Label3D
	tag.text = "%s\n▼" % a.get_meta("callsign")
	if int(a.get_meta("health"))<100: tag.text = "%s  %d\n▼" % [a.get_meta("callsign"),int(a.get_meta("health"))]
	var model := a.get_node("Fighter") as Node3D
	var animator := model.get_meta("animator",null) as AnimationPlayer
	if animator:
		var desired := "Stride" if Vector2(a.velocity.x,a.velocity.z).length()>.2 else "Ready"
		if animator.current_animation != desired:
			animator.play(desired,.13)

func _physics_process(delta: float) -> void:
	if not active:
		return
	hit_number_time=maxf(0,hit_number_time-delta)
	feed_time=maxf(0,feed_time-delta)
	med_cooldown=maxf(0,med_cooldown-delta)
	if med_time>0 and alive(player):
		med_time=maxf(0,med_time-delta)
		player.set_meta("health",minf(100,float(player.get_meta("health"))+25*delta))
	camera.fov=lerpf(camera.fov,50.0 if aim_down else 68.0,minf(delta*12,1))
	gun.position.x=lerpf(gun.position.x,.02 if aim_down else .41,minf(delta*12,1))
	remaining -= delta
	if remaining <= 0:
		remaining = 0
		finish_round()
		return
	hit_flash = maxf(0, hit_flash-delta)
	fire_flash = maxf(0, fire_flash-delta)
	fire_left = maxf(0, fire_left-delta)
	flash.visible = fire_flash>0
	gun.position.z = lerpf(gun.position.z,-0.50 if fire_flash>0 else -0.56,delta*20)
	var speed:float=Vector2(player.velocity.x,player.velocity.z).length()
	var bob:float=sin(remaining*14.0)*.016*minf(speed/5.0,1.0)
	gun.position.y=lerpf(gun.position.y,(-.31 if aim_down else -.34)+bob,delta*12)
	if reload_left > 0:
		reload_left -= delta
		gun.rotation.z = sin(clampf(reload_left,0,1)*PI)*0.48
		if reload_left <= 0:
			var added := mini(magazine_size()-ammo,reserve)
			ammo += added
			reserve -= added
			gun.rotation.z = 0
	for a in actors:
		if not alive(a):
			var t := float(a.get_meta("respawn"))-delta
			a.set_meta("respawn",t)
			if t <= 0:
				reset_actor(a)
			continue
		if a == player:
			var input := Vector2.ZERO
			if move_id>=0:
				input = (move_now-move_origin).limit_length(64.0)/64.0
			else:
				input = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).limit_length()
			var move: Vector3 = a.basis*Vector3(input.x,0,input.y)
			a.velocity.x = move.x*(3.25 if aim_down else 5.0)
			a.velocity.z = move.z*(3.25 if aim_down else 5.0)
			a.velocity.y = maxf(a.velocity.y-9.8*delta,-12.0)
			a.move_and_slide()
			if trigger or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or auto_fire:
				shoot(trigger or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		else:
			bot_tick(a,delta)
	if active and objective_mode:
		update_objective(delta)

func aim_motion(motion: Vector2) -> void:
	var sensitivity := .0018 if aim_down else .003
	yaw -= motion.x*sensitivity
	pitch = clampf(pitch-motion.y*sensitivity,-1.32,1.32)
	player.rotation.y = yaw
	camera.rotation.x = pitch

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER and not active:
			begin_round()
		if event.keycode == KEY_R:
			reload_weapon()
		if event.keycode == KEY_Q: switch_weapon()
		if event.keycode == KEY_E: use_medkit()
		if event.keycode == KEY_F: aim_down=not aim_down
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseMotion and active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		aim_motion(event.relative)
	if event is InputEventMouseButton and event.pressed and not active:
		begin_round()
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		var s := get_viewport().get_visible_rect().size
		if event.pressed:
			if not active:
				begin_round()
				return
			if p.distance_to(Vector2(s.x-100,s.y-100))<60:
				trigger = true
				fire_id = event.index
				return
			if p.distance_to(Vector2(s.x-230,s.y-85))<48:
				reload_weapon()
				return
			if p.distance_to(Vector2(s.x-100,s.y-260))<48:
				aim_down=not aim_down
				print("ARENA_AIM_CHANGED ",aim_down)
				return
			if p.distance_to(Vector2(s.x-230,s.y-245))<45:
				switch_weapon()
				return
			if p.distance_to(Vector2(s.x-100,150))<46:
				use_medkit()
				return
			if p.y<80 and p.x>s.x-180:
				auto_fire = not auto_fire
				return
			if p.x<s.x*0.42 and move_id < 0:
				move_id = event.index
				move_origin = p
				move_now = p
			elif look_id<0:
				look_id = event.index
		else:
			if event.index==move_id:
				move_id = -1
			elif event.index==look_id:
				look_id = -1
			elif event.index == fire_id:
				trigger = false
				fire_id = -1
	if event is InputEventScreenDrag:
		if event.index == move_id:
			move_now = event.position
		elif event.index == look_id:
			aim_motion(event.relative)

func check(ok: bool, title: String) -> bool:
	print(("PASS " if ok else "FAIL ")+title)
	return ok

func run_self_test() -> void:
	for i in range(20):
		await get_tree().physics_frame
	set_physics_process(false)
	var ok := true
	ok = check(actors.size()==6,"six actors and team composition") and ok
	ok = check(art.modules.size()>=30,"frontier kit and walkable layout imported") and ok
	var rig := actors[1].get_node("Fighter") as Node3D
	var rig_anim := rig.get_meta("animator",null) as AnimationPlayer
	ok = check(rig_anim != null and rig_anim.has_animation("Ready") and rig_anim.has_animation("Stride"),"rigged character and two animation clips") and ok
	ok = check(camera.current and player.is_on_floor(),"player camera and ground collision") and ok
	ok = check(ammo==20 and remaining>0,"round initializes") and ok
	var open_door:Dictionary=ray_hit(Vector3(-7.1,1.5,-1.6),Vector3(-8.95,1.5,-1.6),player)
	var closed_wall:Dictionary=ray_hit(Vector3(-7.65,1.5,-.05),Vector3(-8.1,1.5,-.05),player)
	ok = check(open_door.is_empty() and not closed_wall.is_empty(),"saloon doorway and solid storefront collision") and ok
	var enemy: CharacterBody3D = actors[3]
	enemy.position = player.position+Vector3(0,0,-5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok = check(shoot(true) and ammo==19,"shoot consumes ammo through actual raycast") and ok
	ok = check(float(enemy.get_meta("health"))==75.0,"raycast damages enemy") and ok
	damage(enemy,75,0)
	ok = check(score[0]==1 and not alive(enemy),"elimination and score") and ok
	reset_actor(enemy)
	ok = check(alive(enemy) and enemy.collision_layer==2,"respawn restores health and collision") and ok
	reload_weapon()
	ok = check(reload_left>0,"reload starts") and ok
	score[0]=14
	damage(enemy,100,0)
	ok = check(finished and not active,"round completes at score limit") and ok
	begin_round()
	ok = check(active and score==[0,0],"restart resets state") and ok
	objective_mode=true
	begin_round()
	for actor in actors:
		actor.position=actor.get_meta("home")
	player.position=Vector3(0,.12,0)
	update_objective(2.2)
	ok = check(capture_owner==0 and score[0]==5,"control point captures for blue team") and ok
	update_objective(1.1)
	ok = check(score[0]==6,"holding point awards score over time") and ok
	enemy.position=Vector3(1,.12,0)
	update_objective(2.2)
	ok = check(capture_contested and capture_owner==0 and score[0]==6,"contested point pauses scoring") and ok
	player.position=SPOTS_A[1]
	update_objective(2.2)
	ok = check(capture_owner==-1,"enemy neutralizes held point") and ok
	update_objective(2.2)
	ok = check(capture_owner==1,"enemy takes control") and ok
	reset_actor(player)
	damage(player,25,1)
	ok = check(float(player.get_meta("armor"))==25 and float(player.get_meta("health"))==100,"armor absorbs damage") and ok
	damage(player,50,1)
	use_medkit()
	ok = check(medkits==2 and med_time>0 and float(player.get_meta("health"))==75,"medkit consumes charge and starts healing") and ok
	switch_weapon()
	ok = check(weapon_slot==1 and ammo==6 and magazine_size()==6,"secondary weapon has separate ammo") and ok
	switch_weapon()
	ok = check(weapon_slot==0 and ammo==20,"switch restores primary ammo") and ok
	print("ARENA_SELF_TEST "+("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func run_sim_test() -> void:
	for i in range(25):
		await get_tree().physics_frame
	var initial := player.position
	var bot_initial: Vector3 = actors[3].position
	var tap := InputEventScreenTouch.new()
	tap.index = 3
	tap.position = Vector2(135,500)
	tap.pressed = true
	_input(tap)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = Vector2(135,437)
	drag.relative = Vector2(0,-63)
	_input(drag)
	for i in range(60):
		await get_tree().physics_frame
	tap.pressed = false
	_input(tap)
	var ok := check(player.position.distance_to(initial)>2.0,"touch joystick moves player")
	ok = check(move_id == -1,"touch release stops movement") and ok
	ok = check((actors[3] as CharacterBody3D).position.distance_to(bot_initial)>0.2,"bot AI moves") and ok
	var look := InputEventScreenTouch.new()
	look.index = 8
	look.position = Vector2(810,370)
	look.pressed = true
	_input(look)
	var pan := InputEventScreenDrag.new()
	pan.index = 8
	pan.position = Vector2(910,350)
	pan.relative = Vector2(100,-20)
	_input(pan)
	ok = check(absf(yaw)>0.1 and absf(pitch)>0.02,"touch camera control") and ok
	look.pressed = false
	_input(look)
	ammo = 10
	reload_weapon()
	for i in range(85):
		await get_tree().physics_frame
	ok = check(ammo==20 and reload_left<=0.0,"reload completes in real physics loop") and ok
	var approach := false
	for i in range(600):
		await get_tree().physics_frame
		for a in actors:
			if a!=player and alive(a) and Vector2(a.position.x,a.position.z).length()<=HILL_RADIUS:
				approach=true
	ok = check(approach,"bots reach contested capture zone in live physics simulation") and ok
	remaining=0.01
	for i in range(3):
		await get_tree().physics_frame
	ok = check(finished and not active,"timer ends match") and ok
	print("ARENA_SIM_TEST "+("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
