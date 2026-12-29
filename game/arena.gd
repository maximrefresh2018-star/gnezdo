extends Node3D
# Original arcade combat in a fictional simulation arena.
const BLUE := Color("#24bfd7")
const ORANGE := Color("#f78642")
const PALE := Color("#e8f3ee")
const NAVY := Color("#203442")
const METAL := Color("#52636a")
const SPOTS_A := [Vector3(-6,0.12,12), Vector3(0,0.12,13), Vector3(7,0.12,12)]
const SPOTS_B := [Vector3(-7,0.12,-12), Vector3(0,0.12,-13), Vector3(7,0.12,-12)]
const ROUND_TIME := 120.0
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
var nav_points := [Vector3(-12,0,9),Vector3(-12,0,-9),Vector3(12,0,9),Vector3(12,0,-9),Vector3(0,0,7),Vector3(0,0,-7)]

func _ready() -> void:
	rng.seed = 709
	art = preload("res://game/art.gd").new(self)
	self_test = "--self-test" in OS.get_cmdline_user_args()
	create_world()
	art.batch_static_geometry()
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
	var skymat := ProceduralSkyMaterial.new()
	skymat.sky_top_color = Color("#4b8dc2")
	skymat.sky_horizon_color = Color("#c2e0eb")
	skymat.ground_horizon_color = Color("#c2d1d1")
	skymat.ground_bottom_color = Color("#777d74")
	skymat.sun_angle_max = 12.0
	sky.sky_material = skymat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#cee4ee")
	e.ambient_light_energy = 0.42
	world.environment = e
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53,-32,0)
	sun.light_energy = 0.77
	sun.light_color = Color("#fff1d2")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 37.0
	sun.shadow_bias = .18
	sun.shadow_normal_bias = 2.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	var ground := solid(Vector3(0,-0.24,0),Vector3(36,0.48,34),Color("#c1b6a2"))
	art.textured(art.mesh_on(ground),"pavers",Color("#b3aa99"),0.40)
	for x in [-18.0,18.0]:
		var wall := solid(Vector3(x,1.20,0),Vector3(0.5,2.4,34),Color("#b5a990"))
		art.stone_wall(wall,Vector3(.5,2.4,34))
	for z in [-17.0,17.0]:
		var wall := solid(Vector3(0,1.20,z),Vector3(36,2.4,0.5),Color("#b5a990"))
		art.stone_wall(wall,Vector3(36,2.4,.5))
	# Docks with an unobstructed central avenue plus three flanking lanes.
	container(Vector3(-8,1.35,0),Color("#aa7750"),6.2,3.0)
	container(Vector3(8,1.35,0),Color("#427c83"),6.2,3.0)
	container(Vector3(-9,1.35,8),Color("#b59a62"),4.4,2.5)
	container(Vector3(9,1.35,-8),Color("#a36d53"),4.4,2.5)
	for p in [Vector3(-3.9,0.65,2.5),Vector3(3.9,0.65,-2.5),Vector3(-13,0.65,-5),Vector3(13,0.65,5)]:
		var n := solid(p,Vector3(1.65,1.3,1.65),Color("#ae966f"))
		art.crate(n,Vector3(1.65,1.3,1.65))
	art.finish_world()
	for side in [-1,1]:
		var color := BLUE if side > 0 else ORANGE
		box(self,Vector3(0,0.025,side*13),Vector3(12,0.04,3.4),color.darkened(0.48))
		for p in [-14,14]:
			solid(Vector3(p,2.1,side*15),Vector3(0.20,4.2,0.20),NAVY)
			box(self,Vector3(p,4.25,side*15),Vector3(0.85,0.22,0.6),PALE)
	for x in [-2.7,2.7]:
		box(self,Vector3(x,0.025,0),Vector3(0.11,0.03,29),Color("#e2bb62"))

func make_actor(team: int, is_player: bool, pos: Vector3) -> CharacterBody3D:
	var a := CharacterBody3D.new()
	a.collision_layer = 2
	a.collision_mask = 3
	a.floor_snap_length = 0.25
	a.set_meta("team",team)
	a.set_meta("health",100.0)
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
		camera.fov = 77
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
	var team_color := BLUE if team == 0 else ORANGE
	var asset := load("res://assets/operative.glb") as PackedScene
	var figure: Node3D = asset.instantiate()
	model.add_child(figure)
	figure.rotation.y = PI
	figure.scale = Vector3(1.02,1.02,1.02)
	for child in figure.find_children("*","MeshInstance3D",true,false):
		var m := child as MeshInstance3D
		for surf in range(m.mesh.get_surface_count()):
			var mat := m.mesh.surface_get_material(surf)
			if mat and "TEAM_" in mat.resource_name:
				var own := mat.duplicate() as StandardMaterial3D
				own.albedo_color = team_color.darkened(.12)
				m.set_surface_override_material(surf,own)
	var animator := figure.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if animator:
		for anim in animator.get_animation_list():
			animator.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
		animator.play("Ready")
		model.set_meta("animator",animator)
	var emitter := (load("res://assets/pulse_emitter.glb") as PackedScene).instantiate() as Node3D
	model.add_child(emitter)
	emitter.rotation.y = PI
	emitter.position = Vector3(0,1.29,-.30)
	emitter.scale = Vector3(.65,.65,.65)
	var tag := Label3D.new()
	tag.text = "◆"
	tag.modulate = team_color
	tag.pixel_size = 0.004
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.02
	a.add_child(tag)

func make_weapon() -> void:
	gun = Node3D.new()
	camera.add_child(gun)
	gun.position = Vector3(0.35,-0.39,-0.67)
	var emitter := (load("res://assets/pulse_emitter.glb") as PackedScene).instantiate() as Node3D
	gun.add_child(emitter)
	emitter.rotation.y = PI
	emitter.position = Vector3(0,0,-.08)
	emitter.scale = Vector3(.88,.88,.88)
	var arms := (load("res://assets/view_arms.glb") as PackedScene).instantiate() as Node3D
	gun.add_child(arms)
	arms.rotation.y = PI
	arms.position = emitter.position
	arms.scale = emitter.scale
	flash = ball(gun,Vector3(0,0.03,-0.59),Vector3(0.26,0.20,0.30),Color("#fff0ad"))
	flash.material_override = flash.material_override.duplicate()
	var fm := flash.material_override as StandardMaterial3D
	fm.emission_enabled = true
	fm.emission = Color("#ffe4a0")
	flash.visible = false

func make_lobby_display() -> void:
	lobby_figure = Node3D.new()
	camera.add_child(lobby_figure)
	lobby_figure.position = Vector3(1.30,-1.11,-1.83)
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
	var figure: Node3D = (load("res://assets/operative.glb") as PackedScene).instantiate()
	lobby_figure.add_child(figure)
	var animator := figure.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if animator:
		animator.get_animation("Ready").loop_mode = Animation.LOOP_LINEAR
		animator.play("Ready")
	var emitter: Node3D = (load("res://assets/pulse_emitter.glb") as PackedScene).instantiate()
	lobby_figure.add_child(emitter)
	emitter.position = Vector3(0,1.29,.30)
	emitter.scale = Vector3(.65,.65,.65)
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
	a.set_meta("respawn",0.0)
	if a == player:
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
	var health := maxf(0,float(target.get_meta("health"))-amount)
	target.set_meta("health",health)
	if target == player:
		hit_flash = 0.17
	if health <= 0.0:
		score[source_team] += 1
		target.set_meta("respawn",2.5)
		target.collision_layer = 0
		if target != player:
			target.visible = false
		if score[source_team] >= SCORE_LIMIT:
			finish_round()

func finish_round() -> void:
	active = false
	finished = true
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

func reload_weapon() -> void:
	if reload_left <= 0.0 and ammo < 20:
		reload_left = 1.05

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
	fire_left = 0.18
	fire_flash = 0.065
	if enemy:
		damage(target,25.0,0)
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
	if not seen or d.length()>7.0:
		var preferred := direction
		var obstacle := ray_hit(from,from+preferred*2.0,a)
		if not obstacle.is_empty() and obstacle.get("collider") is StaticBody3D:
			var left := direction.rotated(Vector3.UP,PI/2)
			var right := -left
			preferred = left if ray_hit(from,from+left*3.0,a).is_empty() else right
		a.velocity.x = preferred.x*2.6
		a.velocity.z = preferred.z*2.6
	else:
		a.velocity.x = 0.0
		a.velocity.z = 0.0
	a.velocity.y = maxf(a.velocity.y-9.8*delta,-12.0)
	a.move_and_slide()
	var delay := float(a.get_meta("delay"))-delta
	if seen and d.length()<18.0 and delay<=0.0:
		damage(enemy,11.0,int(a.get_meta("team")))
		delay = rng.randf_range(0.65,1.25)
	a.set_meta("delay",delay)
	var model := a.get_node("Fighter") as Node3D
	var animator := model.get_meta("animator",null) as AnimationPlayer
	if animator:
		var desired := "Stride" if Vector2(a.velocity.x,a.velocity.z).length()>.2 else "Ready"
		if animator.current_animation != desired:
			animator.play(desired,.13)

func _physics_process(delta: float) -> void:
	if not active:
		return
	remaining -= delta
	if remaining <= 0:
		remaining = 0
		finish_round()
		return
	hit_flash = maxf(0, hit_flash-delta)
	fire_flash = maxf(0, fire_flash-delta)
	fire_left = maxf(0, fire_left-delta)
	flash.visible = fire_flash>0
	gun.position.z = lerpf(gun.position.z,-0.60 if fire_flash>0 else -0.67,delta*20)
	if reload_left > 0:
		reload_left -= delta
		gun.rotation.z = sin(clampf(reload_left,0,1)*PI)*0.48
		if reload_left <= 0:
			ammo = 20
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
			a.velocity.x = move.x*5.0
			a.velocity.z = move.z*5.0
			a.velocity.y = maxf(a.velocity.y-9.8*delta,-12.0)
			a.move_and_slide()
			if trigger or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or auto_fire:
				shoot(trigger or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		else:
			bot_tick(a,delta)

func aim_motion(motion: Vector2) -> void:
	yaw -= motion.x*0.0030
	pitch = clampf(pitch-motion.y*0.0030,-1.32,1.32)
	player.rotation.y = yaw
	camera.rotation.x = pitch

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER and not active:
			begin_round()
		if event.keycode == KEY_R:
			reload_weapon()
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
			if p.y<s.y*0.5 and p.x>s.x-180:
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
	var rig := actors[1].get_node("Fighter") as Node3D
	var rig_anim := rig.get_meta("animator",null) as AnimationPlayer
	ok = check(rig_anim != null and rig_anim.has_animation("Ready") and rig_anim.has_animation("Stride"),"rigged character and two animation clips") and ok
	ok = check(camera.current and player.is_on_floor(),"player camera and ground collision") and ok
	ok = check(ammo==20 and remaining>0,"round initializes") and ok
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
	remaining=0.01
	for i in range(3):
		await get_tree().physics_frame
	ok = check(finished and not active,"timer ends match") and ok
	print("ARENA_SIM_TEST "+("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
