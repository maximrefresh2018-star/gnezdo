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
var player: CharacterBody3D
var camera: Camera3D
var gun: Node3D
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
	self_test = "--self-test" in OS.get_cmdline_user_args()
	create_world()
	player = make_actor(0, true, SPOTS_A[1])
	make_actor(0, false, SPOTS_A[0])
	make_actor(0, false, SPOTS_A[2])
	for p in SPOTS_B:
		make_actor(1, false, p)
	make_hud()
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
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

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
	for i in range(9):
		box(n,Vector3(-width/2+0.25+i*(width-0.5)/8,0,depth/2+0.025),Vector3(0.085,2.42,0.08),color.darkened(0.28))
	for side in [-1,1]:
		box(n,Vector3(0,1.31,side*(depth/2+0.04)),Vector3(width+0.06,0.13,0.13),color.darkened(0.32))
		box(n,Vector3(0,-1.30,side*(depth/2+0.04)),Vector3(width+0.06,0.13,0.13),color.darkened(0.32))
	make_sign(n,Vector3(0,0.45,depth/2+0.085),"HARBOR • 07",PALE,46)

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
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#84c6e2")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#cee4ee")
	e.ambient_light_energy = 0.65
	world.environment = e
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53,-32,0)
	sun.light_energy = 1.1
	sun.light_color = Color("#fff1d2")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)
	solid(Vector3(0,-0.24,0),Vector3(36,0.48,34),Color("#858d8b"))
	for x in range(-16,17,4):
		box(self,Vector3(x,0.007,0),Vector3(0.035,0.018,33),Color("#687575"))
	for z in range(-16,17,4):
		box(self,Vector3(0,0.009,z),Vector3(35,0.018,0.035),Color("#687575"))
	for x in [-18.0,18.0]:
		solid(Vector3(x,1.75,0),Vector3(0.5,3.5,34),Color("#72838a"))
	for z in [-17.0,17.0]:
		solid(Vector3(0,1.75,z),Vector3(36,3.5,0.5),Color("#70858a"))
	# Docks with an unobstructed central avenue plus three flanking lanes.
	container(Vector3(-8,1.35,0),Color("#d58756"),6.2,3.0)
	container(Vector3(8,1.35,0),Color("#2a8496"),6.2,3.0)
	container(Vector3(-9,1.35,8),Color("#dbbd75"),4.4,2.5)
	container(Vector3(9,1.35,-8),Color("#bd7758"),4.4,2.5)
	for p in [Vector3(-3.9,0.65,2.5),Vector3(3.9,0.65,-2.5),Vector3(-13,0.65,-5),Vector3(13,0.65,5)]:
		var n := solid(p,Vector3(1.65,1.3,1.65),Color("#ae966f"))
		for k in [-0.67,0.67]:
			box(n,Vector3(k,0,0.84),Vector3(0.14,1.3,0.075),Color("#6b5b43"))
			box(n,Vector3(0,k*0.8,0.84),Vector3(1.65,0.12,0.075),Color("#6b5b43"))
	building(-21,-7,Color("#d9ac73"))
	building(21,8,Color("#719c9c"))
	building(-21,7,Color("#ae7162"))
	building(21,-7,Color("#e2cab0"))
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
	# Hand-built original mesh parts with human proportions; prototype art, not final character sculpt.
	var model := Node3D.new()
	model.name = "Fighter"
	a.add_child(model)
	var team_color := BLUE if team == 0 else ORANGE
	var clothes := Color("#344b51")
	var skin := Color("#b88767")
	var armor := Color("#536469")
	ball(model,Vector3(0,1.23,0),Vector3(0.62,0.60,0.32),clothes)
	ball(model,Vector3(0,0.92,0),Vector3(0.48,0.32,0.30),clothes)
	var v := box(model,Vector3(0,1.27,-0.13),Vector3(0.43,0.38,0.16),armor)
	for x in [-0.14,0.14]:
		box(model,Vector3(x,1.13,-0.225),Vector3(0.12,0.18,0.07),NAVY)
	ball(model,Vector3(0,1.63,0),Vector3(0.28,0.37,0.30),skin)
	ball(model,Vector3(0,1.76,0.045),Vector3(0.32,0.22,0.33),team_color)
	box(model,Vector3(0,1.67,-0.132),Vector3(0.24,0.085,0.065),NAVY)
	for side in [-1.0,1.0]:
		ball(model,Vector3(side*0.32,1.39,0),Vector3(0.24,0.23,0.25),team_color)
		ball(model,Vector3(side*0.35,1.23,-0.035),Vector3(0.15,0.35,0.16),clothes)
		ball(model,Vector3(side*0.28,1.09,-0.22),Vector3(0.15,0.17,0.34),clothes)
		ball(model,Vector3(side*0.19,1.10,-0.36),Vector3(0.14,0.13,0.17),NAVY)
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0 else "LegR"
		model.add_child(leg)
		leg.position = Vector3(side*0.135,0.88,0)
		ball(leg,Vector3(0,-0.20,0),Vector3(0.22,0.45,0.23),clothes)
		ball(leg,Vector3(0,-0.54,0),Vector3(0.18,0.39,0.20),NAVY)
		box(leg,Vector3(0,-0.76,-0.07),Vector3(0.23,0.19,0.34),NAVY)
	box(model,Vector3(0,1.12,-0.43),Vector3(0.21,0.22,0.52),METAL)
	box(model,Vector3(0,1.16,-0.69),Vector3(0.13,0.13,0.2),team_color)
	var tag := Label3D.new()
	tag.text = "◆"
	tag.modulate = team_color
	tag.pixel_size = 0.005
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.05
	a.add_child(tag)

func make_weapon() -> void:
	gun = Node3D.new()
	camera.add_child(gun)
	gun.position = Vector3(0.34,-0.33,-0.62)
	box(gun,Vector3(0,0,-0.13),Vector3(0.22,0.25,0.62),NAVY)
	box(gun,Vector3(0,0.02,-0.17),Vector3(0.24,0.16,0.43),Color("#d1a153"))
	box(gun,Vector3(0,0.03,-0.50),Vector3(0.135,0.13,0.23),METAL)
	box(gun,Vector3(0,0.13,-0.14),Vector3(0.10,0.1,0.18),NAVY)
	box(gun,Vector3(0,-0.14,-0.1),Vector3(0.12,0.21,0.17),NAVY)
	ball(gun,Vector3(0.11,-0.15,0.12),Vector3(0.24,0.18,0.38),Color("#55717b"))
	ball(gun,Vector3(-0.15,-0.13,-0.24),Vector3(0.23,0.16,0.31),Color("#55717b"))
	flash = ball(gun,Vector3(0,0.03,-0.67),Vector3(0.36,0.27,0.42),Color("#fff0ad"))
	var fm := flash.material_override as StandardMaterial3D
	fm.emission_enabled = true
	fm.emission = Color("#ffe4a0")
	flash.visible = false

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
	var l := a.get_node("Fighter/LegL") as Node3D
	var r := a.get_node("Fighter/LegR") as Node3D
	var stride := sin(Time.get_ticks_msec()*0.009)*0.34 if Vector2(a.velocity.x,a.velocity.z).length()>0.2 else 0.0
	l.rotation.x = stride
	r.rotation.x = -stride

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
	gun.position.z = lerpf(gun.position.z,-0.55 if fire_flash>0 else -0.62,delta*20)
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
