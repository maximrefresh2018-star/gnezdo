extends Node3D
# Original arcade combat in a fictional simulation arena.
const BLUE := Color("#24bfd7")
const ORANGE := Color("#f78642")
const PALE := Color("#e8f3ee")
const NAVY := Color("#203442")
const METAL := Color("#52636a")
const SPOTS_A := [Vector3(-4,0.12,18), Vector3(-1.35,0.12,20), Vector3(1.35,0.12,20), Vector3(4,0.12,18)]
const SPOTS_B := [Vector3(-4,0.12,-18), Vector3(-1.35,0.12,-20), Vector3(1.35,0.12,-20), Vector3(4,0.12,-18)]
const MAGAZINES := [27,6,5,40]
const RESERVES := [95,30,20,120]
const CADENCE := [.18,.7,1.05,.11]
const RELOADS := [1.1,1.4,1.5,1.8]
const DAMAGE := [25.0,45.0,65.0,15.0]
const WEAPON_NAMES := ["КАРАБИН","ШТУРМ","ТОЧНОСТЬ","ПОДДЕРЖКА"]
const WEAPON_ASSETS := ["emitter_carbine_v3_ao","emitter_close_v2_ao","emitter_precision_v2_ao","emitter_support_v2_ao"]
const ROUND_TIME := 300.0
const HILL_LIMIT := 150
const HILL_RADIUS := 3.5
const HILL_POS := Vector3.ZERO
const MAX_ARMOR := 50.0
const SCORE_LIMIT := 35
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
var ammo := 27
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
var capture_glow_mat: ShaderMaterial
var aim_down := false
var medkits := 3
var med_time := 0.0
var med_cooldown := 0.0
var hit_number := 0
var hit_number_time := 0.0
var feed := ""
var feed_time := 0.0
var weapon_slot := 0
var reserve := 95
var ammo_slots := MAGAZINES.duplicate()
var reserve_slots := RESERVES.duplicate()
var weapon_model: Node3D
var secondary_model: Node3D

var weapons: Array[Node3D] = []
var navigation := AStar3D.new()
var covers: Array[Vector3] = []
var sprinting := false
var movement_phase := 0.0
var weapon_change := 0.0
var fps := -1.0
var profile_start_usec := 0
var profile_frames := 0
var shadow_tier := 0
var sun_light: DirectionalLight3D
var very_low_fps_time := 0.0
var perf_elapsed := 0.0
var low_fps_time := 0.0
var high_fps_time := 0.0
var render_scale := 1.0
var benchmark_active := false
var benchmark_started_usec := 0
var benchmark_last_usec := 0
var benchmark_seconds := 0.0
var benchmark_route_index := 0
var benchmark_frames: Array[float] = []
var benchmark_result := ""
var benchmark_previous_auto := true
const BENCHMARK_ROUTE := [Vector3(0,.12,10),Vector3(0,.12,3),Vector3(-2,.12,0),Vector3(2,.12,-2),Vector3(0,.12,-7),Vector3(0,.12,5)]
var menu_page := "main"
var paused := false
var selected_weapon := 0
var selected_mode := 0
var selected_operative := 0
var lobby_rig:Node3D
var player_arms:Node3D
var selected_skin := [0,0,0,0]
var sensitivity_multiplier := 1.0
var graphics_mode := 0
var show_fps := true
var preview_emitter: Node3D
var weapon_showcase: Node3D
var inspection_model: Node3D
var inspect_yaw := -1.12
var inspect_id := -1
var audio_volume := .8
var audio_streams: Dictionary = {}
var local_audio: Array[AudioStreamPlayer] = []
var audio_cursor := 0
var dust_mesh:MultiMeshInstance3D
var dust_puffs:Array[Dictionary]=[]
var dust_cursor:=0
var step_distance := 0.0
var shot_kick := 0.0
var look_sway := Vector2.ZERO
var hit_direction := 0.0
var aim_assist := true
var assist_factor := 1.0
var assist_timer := 0.0
var outline_timer := 0.0
var start_deadline := 0
var start_delay := 0.0
var player_elims := 0
var player_deaths := 0
var player_captures := 0
var shots_fired := 0
var shots_hit := 0
var impact_pool: Array[MeshInstance3D] = []
var impact_cursor := 0
const SFX_KEYS := ["pulse","close","precision","support","reload","swap","contact","damage","confirm","heal"]
var menu_dirty := true
const SKIN_NAMES := ["ЗАВОДСКОЙ", "ЛАЗУРЬ", "ПЕСКИ", "ГРАФИТ"]
const SKIN_TINTS := [Color("#de6a30"),Color("#3d9bb4"),Color("#b39d72"),Color("#4a505b")]
const GRAPHICS_NAMES := ["60 FPS / АДАПТИВНО", "БАЛАНС", "ДЕТАЛИЗАЦИЯ"]
const PREF_FILE := "user://arena_preferences.cfg"

func _ready() -> void:
	rng.seed = 709
	Engine.max_fps = 60
	print("ARENA_RENDERER method=",RenderingServer.get_current_rendering_method()," driver=",RenderingServer.get_current_rendering_driver_name()," adapter=",RenderingServer.get_video_adapter_name())
	load_preferences()
	if OS.has_feature("mobile"):
		render_scale = [.85,.9,1.0][graphics_mode]
		get_viewport().scaling_3d_scale = render_scale
	art = preload("res://game/frontier.gd").new(self)
	self_test = "--self-test" in OS.get_cmdline_user_args()
	create_world()
	if "--dump-light-layout" in OS.get_cmdline_user_args():
		art.export_light_layout(-sun_light.global_basis.z)
		get_tree().quit()
		return
	art.batch_static_geometry()
	setup_navigation()
	make_objective()
	player = make_actor(0, true, SPOTS_A[1])
	make_actor(0, false, SPOTS_A[0])
	make_actor(0, false, SPOTS_A[2])
	make_actor(0, false, SPOTS_A[3])
	for p in SPOTS_B:
		make_actor(1, false, p)
	make_hud()
	make_lobby_display()
	setup_audio()
	setup_impacts()
	setup_dust()
	apply_graphics()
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
	elif "--team-sim-test" in OS.get_cmdline_user_args():
		self_test=true
		objective_mode=false
		auto_fire=false
		begin_round()
		call_deferred("run_team_sim_test")
	elif "--visual-test" in OS.get_cmdline_user_args():
		self_test=true
		audio_volume=0.0
		graphics_mode=2
		apply_graphics()
		call_deferred("run_visual_test")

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
	var skymat := PanoramaSkyMaterial.new()
	skymat.panorama=load("res://assets/frontier_sky_baked.jpg")
	sky.sky_material = skymat
	e.sky = sky
	if RenderingServer.get_current_rendering_method()=="mobile":
		e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	# Keep sunlit wood below clipping and preserve cooler shaded surfaces
	# rather than washing the whole plaza with unmodulated orange light.
	e.adjustment_enabled=true
	e.adjustment_brightness=.96
	e.adjustment_contrast=1.10
	e.adjustment_saturation=1.06
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#c4d2e7")
	e.ambient_light_energy = 0.38
	e.fog_enabled = true
	e.fog_density = 0.0045
	e.fog_light_color = Color("#bca99d")
	e.fog_sky_affect = 0.0
	world.environment = e
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun_light=sun
	sun.rotation_degrees = Vector3(-39,-53,0)
	sun.light_energy = .76
	sun.light_color = Color("#ffe7d4")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 28.0
	sun.shadow_bias = .10
	sun.shadow_normal_bias = 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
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
	var ring_plane:=PlaneMesh.new()
	ring_plane.size=Vector2.ONE*(HILL_RADIUS*2.0+.45)
	var glow:=MeshInstance3D.new()
	glow.mesh=ring_plane
	capture_glow_mat=ShaderMaterial.new()
	capture_glow_mat.shader=preload("res://assets/capture_ring.gdshader")
	capture_glow_mat.set_shader_parameter("tint",PALE)
	capture_glow_mat.set_shader_parameter("radius",HILL_RADIUS/(HILL_RADIUS*2.0+.45))
	glow.material_override=capture_glow_mat
	glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	capture_ring.add_child(glow)
	glow.position.y=-.018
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
			if side==0 and alive(player) and Vector2(player.position.x,player.position.z).length()<=HILL_RADIUS: player_captures+=1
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
	capture_glow_mat.set_shader_parameter("tint",capture_color())
	capture_sign.modulate=capture_color()
	if max(score[0],score[1])>=HILL_LIMIT:
		finish_round()

func make_actor(team: int, is_player: bool, pos: Vector3) -> CharacterBody3D:
	var a := CharacterBody3D.new()
	a.collision_layer = 2
	a.collision_mask = 3
	a.floor_snap_length = 0.32
	a.floor_constant_speed = true
	a.floor_stop_on_slope = true
	a.set_meta("team",team)
	a.set_meta("health",100.0)
	a.set_meta("armor",MAX_ARMOR)
	var slot: int = actors.size() % 4
	a.set_meta("lane",[-1,0,0,1][slot] if team==1 else [0,-1,0,1][slot])
	a.set_meta("role",["support","flank","assault","flank"][slot] if team==0 else ["flank","assault","support","flank"][slot])
	a.set_meta("think",rng.randf_range(.04,.25))
	a.set_meta("goal",pos)
	a.set_meta("path",PackedVector3Array())
	a.set_meta("path_index",0)
	a.set_meta("seen",false)
	if a.has_meta("enemy"): a.remove_meta("enemy")
	a.set_meta("state","advance")
	a.set_meta("steer_timer",0.0)
	a.set_meta("steer_dir",Vector3.ZERO)
	a.set_meta("anim_accum",0.0)
	a.set_meta("dust_distance",0.0)
	a.set_meta("stuck_time",0.0)
	a.set_meta("shift_until",0.0)
	a.set_meta("shift_next",rng.randf_range(1.0,2.4))
	a.set_meta("shift_goal",pos)
	a.set_meta("cover_until",0.0)
	a.set_meta("cover_goal",pos)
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
		camera.fov = 60
		camera.near = 0.05
		camera.far = 75.0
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
	a.set_meta("rig_variant",variant)
	var asset:=load("res://assets/ranger_f.glb" if variant==0 else "res://assets/ranger_m.glb") as PackedScene
	var figure:Node3D=asset.instantiate()
	model.add_child(figure)
	figure.rotation.y=PI
	figure.scale=Vector3.ONE*(1.055 if variant==0 else 1.0)
	var outline:=ShaderMaterial.new()
	outline.shader=preload("res://assets/team_outline.gdshader")
	outline.set_shader_parameter("team_tint", team_color)
	model.set_meta("team_outline",outline)
	model.set_meta("rig_figure",figure)
	model.set_meta("outline_enabled",not OS.has_feature("mobile"))
	for child in figure.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		for surf in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(surf)
			if mat is StandardMaterial3D:
				var own:=mat.duplicate() as StandardMaterial3D
				own.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				own.metallic=0.0
				own.metallic_specular=.22
				own.roughness=.86
				own.normal_scale=.75
				own.albedo_texture=load("res://assets/ranger_"+("f" if variant==0 else "m")+"_"+("a" if team==0 else "b")+".jpg")
				if not OS.has_feature("mobile"): own.next_pass=outline
				mi.set_surface_override_material(surf,own)
	var animator := figure.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if animator:
		for anim in animator.get_animation_list():
			animator.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
		animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		animator.play("Ready")
		model.set_meta("animator",animator)
	var emitter: Node3D = (load("res://assets/emitter_carbine_v3_lod.glb") as PackedScene).instantiate()
	model.add_child(emitter)
	emitter.rotation.y = PI
	emitter.position = Vector3(.10,1.24 if variant==1 else 1.18,-.36)
	emitter.scale = Vector3.ONE*.62
	model.set_meta("prop_lod",emitter)
	var skeleton:=figure.find_child("Skeleton3D",true,false) as Skeleton3D
	if skeleton:
		model.set_meta("rig_skeleton",skeleton)
		model.set_meta("right_hand",skeleton.find_bone("RightHand"))
		model.set_meta("left_hand",skeleton.find_bone("LeftHand"))
	var bot_flash:=ball(model,Vector3(.11,1.27,-.81),Vector3(.11,.105,.17),Color("#ffe5a0"))
	bot_flash.name="BotPulseFlash"
	var bfm:=StandardMaterial3D.new()
	bfm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	bfm.albedo_color=Color("#ffe5a0")
	bot_flash.material_override=bfm
	bot_flash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bot_flash.hide()
	a.set_meta("pulse_flash_left",0.0)
	# A cheap grounded contact patch is used if adaptive rendering drops
	# animated shadow casters; the character still has visible floor contact.
	var contact_mesh:=PlaneMesh.new()
	contact_mesh.size=Vector2(1.05,1.05)
	var contact:=MeshInstance3D.new()
	contact.name="GroundContact"
	contact.mesh=contact_mesh
	var cm:=StandardMaterial3D.new()
	cm.albedo_texture=load("res://assets/frontier_contact.png")
	cm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	contact.material_override=cm
	contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(contact)
	contact.position.y=.018
	contact.hide()
	var tag := Label3D.new()
	tag.name="TeamTag"
	a.set_meta("callsign",["ТЕРРА","ВЕКТОР","БЛИК","РАДА","КОБАЛЬТ","ПУЛЬС","ИСКРА","ФОРТ"][actors.size()-1])
	tag.text = "▼"
	tag.font_size=24
	tag.outline_size=5
	tag.modulate = team_color
	tag.pixel_size = 0.0032
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.03
	a.add_child(tag)

func load_preferences() -> void:
	if "--self-test" in OS.get_cmdline_user_args() or "--sim-test" in OS.get_cmdline_user_args() or "--team-sim-test" in OS.get_cmdline_user_args() or "--visual-test" in OS.get_cmdline_user_args(): return
	var cfg := ConfigFile.new()
	if cfg.load(PREF_FILE)!=OK: return
	selected_weapon=clampi(int(cfg.get_value("loadout","weapon",0)),0,3)
	selected_operative=clampi(int(cfg.get_value("loadout","operative",0)),0,1)
	selected_mode=clampi(int(cfg.get_value("match","mode",0)),0,1)
	objective_mode=selected_mode==0
	for i in range(4): selected_skin[i]=clampi(int(cfg.get_value("loadout","skin_%d"%i,0)),0,3)
	sensitivity_multiplier=clampf(float(cfg.get_value("controls","sensitivity",1.0)),.5,2.0)
	auto_fire=bool(cfg.get_value("controls","auto_fire",true))
	graphics_mode=clampi(int(cfg.get_value("graphics","mode",0)),0,2)
	show_fps=bool(cfg.get_value("graphics","show_fps",true))
	audio_volume=clampf(float(cfg.get_value("audio","volume",.8)),0.0,1.0)
	aim_assist=bool(cfg.get_value("controls","aim_assist",true))
	print("ARENA_PREFS_LOADED weapon=",selected_weapon," skin=",selected_skin[selected_weapon]," sensitivity=",sensitivity_multiplier," mode=",selected_mode," operative=",selected_operative)

func save_preferences() -> void:
	if self_test: return
	var cfg := ConfigFile.new()
	cfg.set_value("loadout","weapon",selected_weapon)
	cfg.set_value("loadout","operative",selected_operative)
	cfg.set_value("match","mode",selected_mode)
	for i in range(4): cfg.set_value("loadout","skin_%d"%i,selected_skin[i])
	cfg.set_value("controls","sensitivity",sensitivity_multiplier)
	cfg.set_value("controls","auto_fire",auto_fire)
	cfg.set_value("graphics","mode",graphics_mode)
	cfg.set_value("graphics","show_fps",show_fps)
	cfg.set_value("audio","volume",audio_volume)
	cfg.set_value("controls","aim_assist",aim_assist)
	var error := cfg.save(PREF_FILE)
	if error!=OK: push_warning("Could not save arena preferences")
	else: print("ARENA_PREFS_SAVED weapon=",selected_weapon," skin=",selected_skin[selected_weapon]," quality=",graphics_mode," mode=",selected_mode," operative=",selected_operative)

func setup_impacts() -> void:
	var shape:=SphereMesh.new()
	shape.radius=.07
	shape.height=.14
	shape.radial_segments=6
	shape.rings=3
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("#ffe3a2")
	for i in range(8):
		var n:=MeshInstance3D.new()
		n.mesh=shape
		n.material_override=mat
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		n.hide()
		n.set_meta("life",0.0)
		impact_pool.append(n)

func impact_at(point:Vector3,normal:Vector3) -> void:
	if impact_pool.is_empty():return
	var n:=impact_pool[impact_cursor%impact_pool.size()]
	impact_cursor+=1
	n.position=point+normal*.05
	n.scale=Vector3.ONE
	n.set_meta("life",.13)
	n.show()

func update_impacts(delta:float) -> void:
	for n in impact_pool:
		if not n.visible: continue
		var life:=float(n.get_meta("life",0.0))-delta
		n.set_meta("life",life)
		if life<=0:n.hide()
		else:n.scale=Vector3.ONE*(.4+life/.13)

func setup_dust() -> void:
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=quad
	mm.instance_count=24
	dust_mesh=MultiMeshInstance3D.new()
	dust_mesh.multimesh=mm
	dust_mesh.custom_aabb=AABB(Vector3(-32,-2,-36),Vector3(64,12,72))
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/foot_dust.gdshader")
	dust_mesh.material_override=mat
	dust_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust_mesh)
	for i in range(mm.instance_count):
		dust_puffs.append({"life":0.0,"duration":.5,"pos":Vector3(0,-20,0),"drift":Vector3.ZERO})
		mm.set_instance_custom_data(i,Color(0,0,0,0))
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.001),Vector3(0,-20,0)))
	dust_mesh.hide()

func clear_dust() -> void:
	if not is_instance_valid(dust_mesh):return
	for i in range(dust_puffs.size()):
		dust_puffs[i].life=0.0
		dust_mesh.multimesh.set_instance_custom_data(i,Color(0,0,0,0))

func step_dust(a:CharacterBody3D,real:Vector3,speed:float,delta:float) -> void:
	if not is_instance_valid(dust_mesh) or speed<1.25 or not a.is_on_floor():return
	var distance:=float(a.get_meta("dust_distance",0.0))+speed*delta
	if distance<.84:
		a.set_meta("dust_distance",distance)
		return
	a.set_meta("dust_distance",fmod(distance,.84))
	if a.position.distance_squared_to(player.position)>225.0:return
	# Positional footsteps use the original non-musical contact effect.
	if a.has_meta("step_audio") and audio_streams.has("contact") and audio_volume>.001:
		var snd:=a.get_meta("step_audio") as AudioStreamPlayer3D
		if snd and not snd.playing:
			snd.stream=audio_streams["contact"]
			snd.volume_db=linear_to_db(maxf(.001,audio_volume*.14))
			snd.pitch_scale=.92+.13*sin(float(a.get_instance_id()))
			snd.play()
	if shadow_tier>=2:return
	var slot:=dust_cursor%dust_puffs.size()
	dust_cursor+=1
	var life:=.44+.10*sin(float(dust_cursor)*2.1)
	var side:=Vector3(real.z,0,-real.x).normalized()*(.13 if dust_cursor%2==0 else -.13)
	dust_puffs[slot]={"life":life,"duration":life,"pos":a.position+Vector3.UP*.10+side-real.normalized()*.20,"drift":Vector3.UP*.17-real.normalized()*.27}

func update_dust(delta:float) -> void:
	if not is_instance_valid(dust_mesh):return
	var mm:=dust_mesh.multimesh
	for i in range(dust_puffs.size()):
		var p:Dictionary=dust_puffs[i]
		var life:=float(p.life)
		if life<=0.0:continue
		life=maxf(0.0,life-delta)
		p.life=life
		p.pos=Vector3(p.pos)+Vector3(p.drift)*delta
		var t:=1.0-life/float(p.duration)
		var size:=.20+.47*t
		mm.set_instance_transform(i,Transform3D(camera.global_basis.scaled(Vector3(size,size*.64,size)),p.pos))
		mm.set_instance_custom_data(i,Color(.30*(1.0-t),0,0,0))
		dust_puffs[i]=p

func setup_audio() -> void:
	for key in SFX_KEYS:
		var file: String="res://assets/sfx/"+key+".wav"
		if ResourceLoader.exists(file): audio_streams[key]=load(file)
	if DisplayServer.get_name()=="headless": return
	for i in range(6):
		var player_audio:=AudioStreamPlayer.new()
		add_child(player_audio)
		local_audio.append(player_audio)
	for a in actors:
		if a==player: continue
		var spatial:=AudioStreamPlayer3D.new()
		spatial.position.y=1.2
		spatial.max_distance=28.0
		spatial.unit_size=2.0
		a.add_child(spatial)
		a.set_meta("pulse_audio",spatial)
		var step_audio:=AudioStreamPlayer3D.new()
		step_audio.position.y=.12
		step_audio.max_distance=14.0
		step_audio.unit_size=2.0
		a.add_child(step_audio)
		a.set_meta("step_audio",step_audio)

func sound_event(key: String, gain:=1.0, pitch_scale:=1.0) -> void:
	if local_audio.is_empty() or audio_volume<=0.001 or not audio_streams.has(key): return
	var p:=local_audio[audio_cursor%local_audio.size()]
	audio_cursor+=1
	p.stream=audio_streams[key]
	p.volume_db=linear_to_db(maxf(.001,audio_volume*gain))
	p.pitch_scale=pitch_scale
	p.play()

func bot_sound(a: CharacterBody3D) -> void:
	if audio_volume<=.001 or not a.has_meta("pulse_audio") or not audio_streams.has("pulse"): return
	var p:=a.get_meta("pulse_audio") as AudioStreamPlayer3D
	if not is_instance_valid(p): return
	p.stream=audio_streams["pulse"]
	p.volume_db=linear_to_db(maxf(.001,audio_volume*.32))
	p.pitch_scale=1.0
	p.play()

func refresh_outlines(delta: float) -> void:
	outline_timer-=delta
	if outline_timer>0: return
	outline_timer=.3
	for a in actors:
		if a==player or not alive(a): continue
		var f:=a.get_node_or_null("Fighter") as Node3D
		if f==null or not f.has_meta("rig_figure"): continue
		var show_outline:bool = a.position.distance_squared_to(player.position)<256 and (graphics_mode==2 or fps>=55.0)
		var prev:bool=f.get_meta("outline_enabled",false)
		if prev==show_outline: continue
		f.set_meta("outline_enabled",show_outline)
		var rig:Node3D=f.get_meta("rig_figure")
		for c in rig.find_children("*","MeshInstance3D",true,false):
			var m:=c as MeshInstance3D
			for i in range(m.mesh.get_surface_count()):
				var own:=m.get_active_material(i) as StandardMaterial3D
				if own: own.next_pass=f.get_meta("team_outline") if show_outline else null

func refresh_aim_assist(delta: float) -> void:
	if not aim_assist:
		assist_factor=1.0
		return
	assist_timer-=delta
	if assist_timer>0:return
	assist_timer=.12
	var nearest:=INF
	var mid:=get_viewport().get_visible_rect().size*.5
	for candidate in actors:
		if not alive(candidate) or candidate.get_meta("team")==0: continue
		var point:Vector3=candidate.position+Vector3.UP*1.25
		if camera.is_position_behind(point):continue
		var d:=camera.unproject_position(point).distance_to(mid)
		if d<90 and d<nearest:
			var hit:=ray_hit(camera.global_position,point,player)
			if hit.get("collider")==candidate: nearest=d
	assist_factor=1.0 if nearest>=90 else lerpf(.67,1.0,nearest/90.0)

func apply_graphics() -> void:
	if OS.has_feature("mobile"):
		render_scale=[.85,.9,1.0][graphics_mode]
		get_viewport().scaling_3d_scale=render_scale
	low_fps_time=0
	high_fps_time=0
	very_low_fps_time=0
	set_shadow_tier(0 if graphics_mode==2 else 1)

func set_shadow_tier(tier: int) -> void:
	shadow_tier=clampi(tier,0,3)
	if not is_instance_valid(sun_light): return
	sun_light.directional_shadow_max_distance=[28.0,20.0,13.0,13.0][shadow_tier]
	sun_light.shadow_enabled=shadow_tier<3
	get_viewport().mesh_lod_threshold=1.0 if graphics_mode==2 else [1.3,2.0,3.0,4.0][shadow_tier]
	get_viewport().msaa_3d=Viewport.MSAA_2X if graphics_mode==2 and RenderingServer.get_current_rendering_method()=="mobile" else Viewport.MSAA_DISABLED
	if art.has_method("set_render_tier"): art.set_render_tier(shadow_tier)
	for a in actors:
		if a==player: continue
		var fig:=a.get_node_or_null("Fighter") as Node3D
		if fig==null: continue
		for child in fig.find_children("*","MeshInstance3D",true,false):
			var mi:=child as MeshInstance3D
			if mi.name=="GroundContact" or mi.name=="BotPulseFlash": continue
			mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow_tier==0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var contact:=fig.get_node_or_null("GroundContact") as MeshInstance3D
		if contact: contact.visible=shadow_tier>0

func tint_emitter(model: Node3D, skin: int) -> int:
	var painted := 0
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			var original:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if original==null: continue
			if not "copper-orange" in original.resource_name.to_lower(): continue
			painted+=1
			if skin==0:
				mi.set_surface_override_material(i,null)
				continue
			var colored:=original.duplicate() as StandardMaterial3D
			# Retain the original geometry, roughness and normal map, replace only fictional paint.
			colored.albedo_texture=load("res://assets/emitter_skin_%d.jpg"%skin)
			colored.albedo_color=Color.WHITE
			colored.roughness=.49
			mi.set_surface_override_material(i,colored)
	return painted

func refresh_preview() -> void:
	if not is_instance_valid(lobby_figure): return
	if is_instance_valid(preview_emitter):
		lobby_figure.remove_child(preview_emitter)
		preview_emitter.queue_free()
	preview_emitter=new_emitter(selected_weapon)
	lobby_figure.add_child(preview_emitter)
	preview_emitter.position=Vector3(0,1.29 if selected_operative==0 else 1.18,.30)
	preview_emitter.scale=Vector3.ONE*.65
	tint_emitter(preview_emitter,selected_skin[selected_weapon])
	if not is_instance_valid(weapon_showcase):
		weapon_showcase=Node3D.new()
		camera.add_child(weapon_showcase)
		weapon_showcase.position=Vector3(.88,-.09,-1.82)
		var light:=OmniLight3D.new()
		light.omni_range=3.0
		light.light_energy=1.25
		light.light_color=Color("#eaf1ff")
		weapon_showcase.add_child(light)
		light.position=Vector3(-.6,.65,.6)
	if is_instance_valid(inspection_model):
		weapon_showcase.remove_child(inspection_model)
		inspection_model.queue_free()
	inspection_model=new_emitter(selected_weapon)
	weapon_showcase.add_child(inspection_model)
	inspection_model.scale=Vector3.ONE*1.12
	inspection_model.rotation=Vector3(-.13,inspect_yaw,-.13)
	tint_emitter(inspection_model,selected_skin[selected_weapon])
	for c in inspection_model.find_children("*","MeshInstance3D",true,false):
		(c as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	refresh_menu_scene()

func refresh_menu_scene() -> void:
	if not is_instance_valid(lobby_figure) or not is_instance_valid(weapon_showcase):return
	var inspection:=not active and menu_page=="arsenal"
	weapon_showcase.visible=inspection
	lobby_figure.visible=not active and not inspection
	inspect_id=-1

func menu_action(action: String) -> void:
	if action.begins_with("weapon_"):
		selected_weapon=clampi(int(action.trim_prefix("weapon_")),0,3)
		refresh_preview()
		save_preferences()
	elif action.begins_with("skin_"):
		selected_skin[selected_weapon]=clampi(int(action.trim_prefix("skin_")),0,3)
		tint_emitter(weapons[selected_weapon],selected_skin[selected_weapon])
		refresh_preview()
		save_preferences()
	elif action.begins_with("graphics_"):
		graphics_mode=clampi(int(action.trim_prefix("graphics_")),0,2)
		apply_graphics()
		save_preferences()
	else:
		match action:
			"play":
				objective_mode=selected_mode==0
				begin_round()
			"mode_control":
				selected_mode=0
				objective_mode=true
				save_preferences()
			"mode_team":
				selected_mode=1
				objective_mode=false
				save_preferences()
			"operative_next":
				selected_operative=(selected_operative+1)%2
				rebuild_lobby_operative()
				refresh_preview()
				update_player_operative()
				save_preferences()
			"benchmark": start_benchmark()
			"resume": resume_round()
			"exit": leave_round()
			"arsenal": menu_page="arsenal"; refresh_preview()
			"settings": menu_page="settings"
			"back": menu_page="pause" if paused else "main"
			"sensitivity_minus": sensitivity_multiplier=maxf(.5,sensitivity_multiplier-.1); save_preferences()
			"sensitivity_plus": sensitivity_multiplier=minf(2.0,sensitivity_multiplier+.1); save_preferences()
			"auto": auto_fire=not auto_fire; save_preferences()
			"fps": show_fps=not show_fps; save_preferences()
			"volume_minus": audio_volume=maxf(0.0,audio_volume-.1); save_preferences()
			"volume_plus": audio_volume=minf(1.0,audio_volume+.1); save_preferences()
			"assist": aim_assist=not aim_assist; save_preferences()
	refresh_menu_scene()
	sound_event("confirm",.42)
	menu_dirty=true
	print("ARENA_MENU ",action)

func benchmark_summary(frames: Array[float]) -> Vector2:
	if frames.is_empty(): return Vector2.ZERO
	var total:=0.0
	for frame in frames: total+=frame
	var sorted:=frames.duplicate()
	sorted.sort()
	var count:=maxi(1,ceili(sorted.size()*.01))
	var slow_sum:=0.0
	for i in range(sorted.size()-count,sorted.size()): slow_sum+=sorted[i]
	return Vector2(float(frames.size())/maxf(total,.001),float(count)/maxf(slow_sum,.001))

func start_benchmark() -> void:
	if active: return
	objective_mode=selected_mode==0
	begin_round()
	start_deadline=0
	start_delay=0.0
	benchmark_active=true
	benchmark_previous_auto=auto_fire
	auto_fire=true
	benchmark_started_usec=Time.get_ticks_usec()
	benchmark_last_usec=benchmark_started_usec
	benchmark_seconds=0.0
	benchmark_route_index=0
	benchmark_frames.clear()
	benchmark_result=""
	print("ARENA_BENCHMARK_START quality=",graphics_mode," renderer=",RenderingServer.get_current_rendering_method())

func finish_benchmark(cancelled:=false) -> void:
	if not benchmark_active: return
	benchmark_active=false
	auto_fire=benchmark_previous_auto
	if not cancelled:
		var result:=benchmark_summary(benchmark_frames)
		benchmark_result="%.1f FPS • 1%% LOW %.1f"%[result.x,result.y]
		print("ARENA_BENCHMARK_RESULT avg_fps=",snappedf(result.x,.01)," low1_fps=",snappedf(result.y,.01)," frames=",benchmark_frames.size()," quality=",graphics_mode," scale=",render_scale," renderer=",RenderingServer.get_current_rendering_method())
	else:
		benchmark_result="ТЕСТ ОСТАНОВЛЕН"
	leave_round()
	menu_page="settings"
	menu_dirty=true

func benchmark_frame(now:int) -> void:
	if not benchmark_active: return
	benchmark_seconds=float(now-benchmark_started_usec)/1000000.0
	var frame_time:=float(now-benchmark_last_usec)/1000000.0
	benchmark_last_usec=now
	if benchmark_seconds>5.0 and frame_time>0.0: benchmark_frames.append(frame_time)
	if benchmark_seconds>=65.0: finish_benchmark()

func benchmark_input() -> Vector2:
	var target:Vector3=BENCHMARK_ROUTE[benchmark_route_index]
	var offset:Vector3=(target-player.position).slide(Vector3.UP)
	if offset.length()<.8:
		benchmark_route_index=(benchmark_route_index+1)%BENCHMARK_ROUTE.size()
		target=BENCHMARK_ROUTE[benchmark_route_index]
		offset=(target-player.position).slide(Vector3.UP)
	var direction:=offset.normalized()
	yaw=lerp_angle(yaw,atan2(-direction.x,-direction.z),.14)
	player.rotation.y=yaw
	camera.rotation.x=lerpf(camera.rotation.x,0.0,.1)
	var local:=player.basis.inverse()*direction
	return Vector2(local.x,local.z)*.91

func pause_round() -> void:
	if not active: return
	paused=true
	menu_page="pause"
	move_id=-1
	look_id=-1
	fire_id=-1
	trigger=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu_dirty=true

func resume_round() -> void:
	paused=false
	menu_page="main"
	menu_dirty=true
	if not OS.has_feature("mobile") and not self_test: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func leave_round() -> void:
	active=false
	paused=false
	finished=false
	menu_page="main"
	capture_ring.hide()
	capture_sign.hide()
	gun.hide()
	if is_instance_valid(dust_mesh):
		clear_dust()
		dust_mesh.hide()
	lobby_figure.show()
	player.position=Vector3(-1.5,.12,6.8)
	player.rotation.y=0
	camera.rotation.x=0
	player.reset_physics_interpolation()
	camera.fov=60
	refresh_preview()
	menu_dirty=true

func polish_visual_material(mat:StandardMaterial3D) -> void:
	if mat==null:return
	if mat.ao_enabled:
		mat.ao_light_affect=.22
		mat.ao_on_uv2=true
	var name_:=mat.resource_name.to_lower()
	var texture_path:=""
	if "ivory weathered" in name_:texture_path="visual_ivory_n.jpg"
	elif "copper-orange" in name_ or "burnt orange cuff" in name_:texture_path="visual_copper_n.jpg"
	elif "graphite forged" in name_:texture_path="visual_graphite_n.jpg"
	elif "exposed brushed" in name_:texture_path="visual_edge_n.jpg"
	elif "textile gloves" in name_ or "tactical cotton" in name_ or "cuff webbing" in name_:texture_path="visual_weave_n.jpg"
	if not texture_path.is_empty():
		mat.normal_enabled=true
		mat.normal_texture=load("res://assets/"+texture_path)
		mat.normal_scale=.45
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func new_emitter(slot: int) -> Node3D:
	var asset: String = "res://assets/"+WEAPON_ASSETS[slot]+".glb"
	if not ResourceLoader.exists(asset):
		asset = "res://assets/pulse_emitter.glb"
	var model:Node3D=(load(asset) as PackedScene).instantiate() as Node3D
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			polish_visual_material(mat)
	return model

func make_weapon() -> void:
	gun = Node3D.new()
	camera.add_child(gun)
	gun.position = Vector3(.41,-.245,-.68)
	gun.rotation.y = deg_to_rad(19.0)
	for slot in range(MAGAZINES.size()):
		var emitter := new_emitter(slot)
		gun.add_child(emitter)
		emitter.rotation.y = PI
		emitter.position = Vector3(0,0,-.08)
		emitter.scale = Vector3.ONE*.88
		emitter.visible = slot==0
		weapons.append(emitter)
		tint_emitter(emitter,selected_skin[slot])
	weapon_model = weapons[0]
	secondary_model = weapons[1]
	var arms := (load("res://assets/view_arms_v3_ao.glb") as PackedScene).instantiate() as Node3D
	player_arms=arms
	gun.add_child(arms)
	arms.rotation.y = PI
	arms.position = weapon_model.position
	arms.scale = weapon_model.scale
	flash = ball(gun,Vector3(0,0.03,-0.76),Vector3(0.12,0.10,0.16),Color("#ffe49d"))
	flash.material_override = flash.material_override.duplicate()
	var fm := flash.material_override as StandardMaterial3D
	fm.emission_enabled = true
	fm.emission = Color("#ffe4a0")
	flash.visible = false
	for child in gun.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			polish_visual_material(mat)

func update_player_operative() -> void:
	if not is_instance_valid(player_arms):return
	for child in player_arms.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and "slate tactical cotton" in mat.resource_name.to_lower():
				var own:=mat.duplicate() as StandardMaterial3D
				if selected_operative==1:
					own.albedo_texture=load("res://assets/operative_teal_fabric.jpg")
					own.albedo_color=Color.WHITE
				mi.set_surface_override_material(i,own)

func rebuild_lobby_operative() -> void:
	if not is_instance_valid(lobby_figure):return
	if is_instance_valid(lobby_rig):
		lobby_figure.remove_child(lobby_rig)
		lobby_rig.queue_free()
	var sex:="m" if selected_operative==0 else "f"
	lobby_rig=(load("res://assets/ranger_"+sex+".glb") as PackedScene).instantiate() as Node3D
	lobby_figure.add_child(lobby_rig)
	lobby_rig.scale=Vector3.ONE*(1.055 if selected_operative==1 else 1.0)
	for child in lobby_rig.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat:
				var own:=mat.duplicate() as StandardMaterial3D
				own.albedo_texture=load("res://assets/ranger_"+sex+"_a.jpg")
				own.metallic=0.0
				own.metallic_specular=.22
				own.roughness=.86
				own.normal_scale=.75
				mi.set_surface_override_material(i,own)
	var animator:=lobby_rig.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if animator:
		animator.get_animation("Ready").loop_mode=Animation.LOOP_LINEAR
		animator.play("Ready")

func make_lobby_display() -> void:
	# The showcase uses the actual saloon interior, then begin_round restores the spawn.
	player.position=Vector3(-1.5,0.12,6.8)
	player.rotation.y=0.0
	lobby_figure = Node3D.new()
	camera.add_child(lobby_figure)
	lobby_figure.position = Vector3(1.20,-1.23,-2.36)
	lobby_figure.rotation.y = -.82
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
	rebuild_lobby_operative()
	refresh_preview()
	update_player_operative()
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
	player_elims=0
	player_deaths=0
	player_captures=0
	shots_fired=0
	shots_hit=0
	start_deadline=0 if self_test or DisplayServer.get_name()=="headless" else Time.get_ticks_msec()+3000
	start_delay=0.0 if start_deadline==0 else 3.0
	remaining = ROUND_TIME
	capture_owner=-1
	capture_progress=0
	capture_contested=false
	capture_tick=0
	capture_ring.visible=objective_mode
	capture_mat.albedo_color=PALE
	capture_glow_mat.set_shader_parameter("tint",PALE)
	capture_sign.visible=objective_mode
	feed_time=0
	medkits=3
	med_time=0
	med_cooldown=0
	active = true
	fps=-1
	profile_start_usec=0
	profile_frames=0
	paused = false
	menu_page = "main"
	menu_dirty = true
	finished = false
	lobby_figure.hide()
	if is_instance_valid(weapon_showcase):weapon_showcase.hide()
	gun.show()
	clear_dust()
	if is_instance_valid(dust_mesh):dust_mesh.show()
	print("ARENA_MATCH_STARTED")
	yaw = 0.0
	pitch = 0.0
	for a in actors:
		reset_actor(a)
	if not OS.has_feature("mobile") and not self_test:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func reset_actor(a: CharacterBody3D) -> void:
	a.position = a.get_meta("home")
	a.reset_physics_interpolation()
	a.set_meta("think",0.0)
	a.set_meta("path",PackedVector3Array())
	a.set_meta("path_index",0)
	a.set_meta("steer_timer",0.0)
	a.set_meta("steer_dir",Vector3.ZERO)
	a.set_meta("anim_accum",0.0)
	a.set_meta("dust_distance",0.0)
	a.set_meta("stuck_time",0.0)
	a.set_meta("shift_until",0.0)
	a.set_meta("shift_next",ROUND_TIME-remaining+rng.randf_range(.8,2.0))
	a.set_meta("shift_goal",a.position)
	a.set_meta("cover_until",0.0)
	a.set_meta("cover_goal",a.position)
	if a.has_meta("enemy"): a.remove_meta("enemy")
	a.set_meta("seen",false)
	a.velocity = Vector3.ZERO
	a.visible = true
	a.collision_layer = 2
	a.set_meta("health",100.0)
	a.set_meta("armor",MAX_ARMOR)
	a.set_meta("respawn",0.0)
	if a == player:
		weapon_slot=selected_weapon
		ammo_slots=MAGAZINES.duplicate()
		reserve_slots=RESERVES.duplicate()
		reserve=RESERVES[weapon_slot]
		aim_down=false
		for i in range(weapons.size()): weapons[i].visible=i==weapon_slot
		ammo = MAGAZINES[weapon_slot]
		sprinting = false
		weapon_change = 0
		shot_kick=0.0
		look_sway=Vector2.ZERO
		step_distance=0.0
		flash.position.z=[-.762,-.579,-.787,-.737][weapon_slot]
		reload_left = 0.0
		fire_left = 0.0
		camera.rotation.x = 0.0
		a.rotation.y = 0.0
		yaw = 0.0
		pitch = 0.0

func alive(a: CharacterBody3D) -> bool:
	return float(a.get_meta("health")) > 0.0

func damage(target: CharacterBody3D, amount: float, source_team: int, source_position:=Vector3.INF) -> void:
	if not active or not alive(target) or int(target.get_meta("team")) == source_team:
		return
	var armor := float(target.get_meta("armor",0.0))
	var absorbed := minf(armor,amount)
	target.set_meta("armor",armor-absorbed)
	var health := maxf(0,float(target.get_meta("health"))-(amount-absorbed))
	target.set_meta("health",health)
	if target == player:
		hit_flash = .29
		if source_position!=Vector3.INF:
			var local:=player.basis.inverse()*(source_position-player.position)
			hit_direction=atan2(local.x,-local.z)
		sound_event("damage",.5)
	if health <= 0.0:
		score[source_team] += 3 if objective_mode else 1
		feed = ("СИНИЕ" if source_team==0 else "ОРАНЖЕВЫЕ")+" +"+str(3 if objective_mode else 1)
		feed_time=1.6
		target.set_meta("respawn",2.5)
		if target==player:
			med_time=0
			player_deaths+=1
		target.collision_layer = 0
		target.velocity = Vector3.ZERO
		if target != player:
			target.visible = false
		if score[source_team] >= (HILL_LIMIT if objective_mode else SCORE_LIMIT):
			finish_round()

func finish_round() -> void:
	if benchmark_active:
		finish_benchmark()
		return
	active = false
	paused = false
	menu_page="main"
	menu_dirty=true
	finished = true
	capture_ring.hide()
	capture_sign.hide()
	lobby_figure.show()
	if is_instance_valid(weapon_showcase):weapon_showcase.hide()
	gun.hide()
	if is_instance_valid(dust_mesh):
		clear_dust()
		dust_mesh.hide()
	player.position=Vector3(-1.5,.12,6.8)
	player.rotation.y=0
	camera.rotation.x=0
	player.reset_physics_interpolation()
	camera.fov=60
	move_id = -1
	look_id = -1
	trigger = false
	fire_id = -1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func ray_hit(from: Vector3, to: Vector3, source: CharacterBody3D) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from,to,3,[source.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func magazine_size() -> int:
	return MAGAZINES[weapon_slot]

func switch_weapon() -> void:
	if not active or not alive(player): return
	ammo_slots[weapon_slot]=ammo
	reserve_slots[weapon_slot]=reserve
	weapon_slot=(weapon_slot+1)%MAGAZINES.size()
	print("ARENA_WEAPON_SLOT ",weapon_slot)
	ammo=ammo_slots[weapon_slot]
	reserve=reserve_slots[weapon_slot]
	reload_left=0
	gun.rotation.z=0
	aim_down=false
	fire_left=.24
	for i in range(weapons.size()): weapons[i].visible=i==weapon_slot
	weapon_change = .24
	sound_event("swap",.7)
	flash.position.z=[-.762,-.579,-.787,-.737][weapon_slot]
	if ammo==0: reload_weapon()

func use_medkit() -> void:
	if active and alive(player) and medkits>0 and med_cooldown<=0 and float(player.get_meta("health"))<100:
		medkits-=1
		med_time=2.0
		med_cooldown=5.0
		sound_event("heal",.6)

func reload_weapon() -> void:
	if reload_left <= 0.0 and ammo < magazine_size() and reserve>0:
		reload_left = RELOADS[weapon_slot]
		sound_event("reload",.7)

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
	shots_fired+=1
	if not hit.is_empty(): impact_at(hit.get("position",Vector3.ZERO),hit.get("normal",Vector3.UP))
	fire_left = CADENCE[weapon_slot]
	fire_flash = 0.065
	shot_kick=maxf(shot_kick,[.035,.069,.056,.025][weapon_slot])
	sound_event(SFX_KEYS[weapon_slot],.84)
	if enemy:
		var amount: float = DAMAGE[weapon_slot]
		hit_number=int(amount)
		hit_number_time=.48
		shots_hit+=1
		damage(target,amount,0,player.position)
		if not alive(target): player_elims+=1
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

func setup_navigation() -> void:
	if art.has_method("route_nodes"):
		var nodes: Array[Vector3] = art.route_nodes()
		for i in range(nodes.size()): navigation.add_point(i,nodes[i])
		for e in art.route_edges():
			if navigation.has_point(e.x) and navigation.has_point(e.y): navigation.connect_points(e.x,e.y)
		covers = art.cover_anchors()

func world_clear(from: Vector3,to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from+Vector3.UP*.65,to+Vector3.UP*.65,1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func route_to(from: Vector3, to: Vector3) -> PackedVector3Array:
	if world_clear(from,to) or navigation.get_point_count()==0: return PackedVector3Array([to])
	var a := navigation.get_closest_point(from)
	var b := navigation.get_closest_point(to)
	var result := navigation.get_point_path(a,b)
	if result.is_empty(): return PackedVector3Array([to])
	result.append(to)
	return result

func visible_enemy(a: CharacterBody3D, enemy: CharacterBody3D) -> bool:
	if not is_instance_valid(enemy) or not alive(enemy) or a.position.distance_squared_to(enemy.position)>400.0: return false
	var hit := ray_hit(a.global_position+Vector3.UP*1.25,enemy.global_position+Vector3.UP*1.2,a)
	return hit.get("collider")==enemy

func bot_think(a: CharacterBody3D) -> void:
	var enemy := nearest_enemy(a)
	var seen := visible_enemy(a,enemy)
	if not seen:
		for candidate in actors:
			if candidate!=a and alive(candidate) and candidate.get_meta("team")!=a.get_meta("team") and visible_enemy(a,candidate):
				enemy=candidate
				seen=true
				break
	a.set_meta("enemy",enemy)
	a.set_meta("seen",seen)
	var lane: float = a.get_meta("lane")
	var side := 1.0 if a.get_meta("team")==0 else -1.0
	var role: String = a.get_meta("role")
	var target := Vector3.ZERO
	var state := "advance"
	if role=="flank":
		var flank_x := lane*18.0
		target=Vector3(flank_x,0,side*6.0)
		if a.position.z*side<9.0: target=Vector3(lane*13.0,0,-side*6.0)
	elif role=="support":
		target=Vector3(-side*5.0,0,side*7.0)
	else:
		target=Vector3(side*1.6,0,side*1.2)
	if not objective_mode and is_instance_valid(enemy):
		if role!="flank" or a.position.z*side<0.0:
			target=enemy.position
			if not seen:target+=Vector3(lane*2.2,0,side*1.50)
	if seen:
		var distance := a.position.distance_to(enemy.position)
		if distance<14.0 and (role!="flank" or a.position.z*side<0.0 or distance<7.5):
			state="engage"
			target=a.position
			var elapsed:=ROUND_TIME-remaining
			var shift_until:=float(a.get_meta("shift_until",0.0))
			var shift_next:=float(a.get_meta("shift_next",0.0))
			if elapsed<shift_until:
				state="shift"
				target=a.get_meta("shift_goal")
			elif elapsed>=shift_next and distance>3.5:
				var away:Vector3=(enemy.position-a.position).slide(Vector3.UP).normalized()
				var lateral:=away.rotated(Vector3.UP,PI*.5)*(1.0 if rng.randf()<.5 else -1.0)
				var candidate:=a.position+lateral*rng.randf_range(1.3,2.5)
				var open:=world_clear(a.position,candidate)
				for squad in actors:
					if squad!=a and alive(squad) and squad.position.distance_squared_to(candidate)<1.44:open=false
				if open:
					state="shift"
					target=candidate
					a.set_meta("shift_goal",candidate)
					a.set_meta("shift_until",elapsed+.8)
				a.set_meta("shift_next",elapsed+rng.randf_range(1.6,2.8))
		if float(a.get_meta("health"))+float(a.get_meta("armor"))<(95 if role=="support" else 70) or distance<3.0:
			var best := INF
			for c in covers:
				var cost := a.position.distance_squared_to(c)
				if cost<best and cost<144 and not world_clear(c,enemy.position):
					best=cost
					target=c
					state="cover"
			if state=="cover":
				a.set_meta("cover_goal",target)
				a.set_meta("cover_until",ROUND_TIME-remaining+1.35)
		elif distance>14.0 and role!="flank":
			target=enemy.position
	# Keep local squad spacing even during an otherwise stationary exchange.
	if state=="engage":
		var gap:=Vector3.ZERO
		for mate in actors:
			if mate!=a and alive(mate) and mate.get_meta("team")==a.get_meta("team"):
				var offset:Vector3=(a.position-mate.position).slide(Vector3.UP)
				if offset.length_squared()<3.24 and offset.length_squared()>.02:
					gap+=offset.normalized()*(1.8-offset.length())
		if gap.length()>.28:
			var candidate:=a.position+gap.normalized()*1.25
			if world_clear(a.position,candidate):
				state="shift"
				target=candidate
				a.set_meta("shift_goal",candidate)
				a.set_meta("shift_until",ROUND_TIME-remaining+.55)
	if ROUND_TIME-remaining<float(a.get_meta("cover_until",0.0)):
		target=a.get_meta("cover_goal")
		state="cover"
	var old_goal: Vector3 = a.get_meta("goal")
	if target.distance_squared_to(old_goal)>1.0 or a.get_meta("path").is_empty():
		a.set_meta("path",route_to(a.position,target))
		a.set_meta("path_index",0)
	a.set_meta("goal",target)
	a.set_meta("state",state)

func bot_tick(a: CharacterBody3D,delta: float) -> void:
	var think := float(a.get_meta("think"))-delta
	if think<=0:
		bot_think(a)
		think=rng.randf_range(.20,.34)
	a.set_meta("think",think)
	var enemy: CharacterBody3D = a.get_meta("enemy") if a.has_meta("enemy") else null
	var goal: Vector3 = a.get_meta("goal")
	var path: PackedVector3Array = a.get_meta("path")
	var index: int = a.get_meta("path_index")
	while index<path.size() and Vector2(a.position.x-path[index].x,a.position.z-path[index].z).length()<.7: index+=1
	a.set_meta("path_index",index)
	var waypoint := path[index] if index<path.size() else goal
	var movement := (waypoint-a.position).slide(Vector3.UP)
	var desired := Vector3.ZERO
	var state: String = a.get_meta("state")
	if movement.length()>.45 and state!="engage":
		var direction := movement.normalized()
		for other in actors:
			if other==a or not alive(other): continue
			var offset: Vector3=(a.position-other.position).slide(Vector3.UP)
			var dist:=offset.length()
			if dist>.02 and dist<1.6: direction+=offset.normalized()*(1.6-dist)*.70
		direction=direction.normalized()
		var steer_timer:=float(a.get_meta("steer_timer",0.0))-delta
		var old_dir:Vector3=a.get_meta("steer_dir",Vector3.ZERO)
		if steer_timer<=0 or old_dir.dot(direction)<.65:
			if not world_clear(a.position,a.position+direction*1.1):
				for angle in [.65,-.65,1.25,-1.25]:
					var alternate := direction.rotated(Vector3.UP,angle)
					if world_clear(a.position,a.position+alternate*1.25):
						direction=alternate
						break
			a.set_meta("steer_dir",direction)
			steer_timer=.10
		else:
			direction=old_dir
		a.set_meta("steer_timer",steer_timer)
		var pace:=3.40 if a.get_meta("role")=="flank" else (2.95 if a.get_meta("role")=="support" else 3.18)
		desired=direction*(2.0 if state=="shift" else pace)
	var horizontal := Vector3(a.velocity.x,0,a.velocity.z).move_toward(desired,delta*13.0)
	a.velocity=horizontal+Vector3.UP*maxf(a.velocity.y-9.8*delta,-12.0)
	a.move_and_slide()
	var real := a.get_real_velocity().slide(Vector3.UP)
	var speed := real.length()
	step_dust(a,real,speed,delta)
	var stuck:=float(a.get_meta("stuck_time",0.0))+delta if desired.length()>.8 and speed<.12 else 0.0
	if stuck>.55:
		a.set_meta("think",0.0)
		a.set_meta("path",PackedVector3Array())
		a.set_meta("steer_timer",0.0)
		stuck=0.0
	a.set_meta("stuck_time",stuck)
	var flash_time:=maxf(0,float(a.get_meta("pulse_flash_left",0.0))-delta)
	a.set_meta("pulse_flash_left",flash_time)
	var botflash:=a.get_node_or_null("Fighter/BotPulseFlash") as MeshInstance3D
	if botflash:botflash.visible=flash_time>0
	var heading := real.normalized()
	if speed<.10 and is_instance_valid(enemy):
		heading=(enemy.position-a.position).slide(Vector3.UP).normalized()
	if heading.length_squared()>.01:
		a.rotation.y=lerp_angle(a.rotation.y,atan2(-heading.x,-heading.z),minf(delta*(9.0 if speed>.10 else 13.0),1.0))
	var delay := float(a.get_meta("delay"))-delta
	if is_instance_valid(enemy) and alive(enemy) and bool(a.get_meta("seen")) and speed<.7 and delay<=0 and visible_enemy(a,enemy):
		damage(enemy,11.0,int(a.get_meta("team")),a.position)
		bot_sound(a)
		a.set_meta("pulse_flash_left",.065)
		if botflash:botflash.visible=true
		delay=rng.randf_range(.65,1.25)
	a.set_meta("delay",delay)
	var tag := a.get_node("TeamTag") as Label3D
	var title := "%s  %d\n▼" % [a.get_meta("callsign"),int(a.get_meta("health"))]
	if tag.text!=title: tag.text=title
	var model := a.get_node("Fighter") as Node3D
	var animator := model.get_meta("animator",null) as AnimationPlayer
	if animator:
		var prior:=animator.current_animation
		var clip:="Ready"
		if speed>(.16 if prior=="Ready" else .075):
			clip="Stride" if speed>(1.65 if prior=="Stride" else 2.10) else "Walk"
		if prior != clip: animator.play(clip,.16)
		var nominal := 1.4 if clip=="Walk" else 2.8
		animator.speed_scale=1.0 if clip=="Ready" else clampf(speed/(nominal*(1.055 if int(a.get_meta("rig_variant",1))==0 else 1.0)),.1,1.7)
		# Near characters remain at 60Hz. At a distance reduce animation work
		# without slowing the actual simulation or changing root displacement.
		var accumulated:=float(a.get_meta("anim_accum",0.0))+delta
		var dist_sq:=a.position.distance_squared_to(player.position)
		var interval:=delta if dist_sq<144.0 else (1.0/30.0 if dist_sq<400.0 else 1.0/15.0)
		if accumulated+.0001>=interval:
			animator.advance(accumulated)
			follow_bot_hands(model)
			accumulated=0
		a.set_meta("anim_accum",accumulated)

func follow_bot_hands(model:Node3D) -> void:
	var skeleton:=model.get_meta("rig_skeleton",null) as Skeleton3D
	var prop:=model.get_meta("prop_lod",null) as Node3D
	if skeleton==null or prop==null:return
	var left:int=model.get_meta("left_hand",-1)
	var right:int=model.get_meta("right_hand",-1)
	if left<0 or right<0:return
	# The visual prop follows the actual animated hands, not the actor origin.
	var l:=model.to_local(skeleton.to_global(skeleton.get_bone_global_pose(left).origin))
	var r:=model.to_local(skeleton.to_global(skeleton.get_bone_global_pose(right).origin))
	prop.position=(l+r)*.5+Vector3(.09,.025,-.05)
	var f:=model.get_node_or_null("BotPulseFlash") as MeshInstance3D
	if f:f.position=prop.position+Vector3(0,.04,-.48)

func _process(_delta: float) -> void:
	if not active or paused or DisplayServer.get_name()=="headless":
		if is_instance_valid(inspection_model) and weapon_showcase.visible and inspect_id<0:
			inspection_model.rotation.y=lerp_angle(inspection_model.rotation.y,inspect_yaw+sin(Time.get_ticks_msec()*.0007)*.12,minf(_delta*4.0,1.0))
		profile_start_usec=0
		profile_frames=0
		return
	refresh_outlines(_delta)
	var now:=Time.get_ticks_usec()
	benchmark_frame(now)
	if not active: return
	if profile_start_usec==0:
		profile_start_usec=now
		profile_frames=0
		return
	profile_frames+=1
	perf_elapsed=float(now-profile_start_usec)/1000000.0
	if perf_elapsed<1.0: return
	fps=roundf(float(profile_frames)/perf_elapsed)
	if OS.has_feature("mobile") and graphics_mode!=2:
		low_fps_time=low_fps_time+perf_elapsed if fps<55.0 else 0.0
		very_low_fps_time=very_low_fps_time+perf_elapsed if fps<43.0 else 0.0
		if very_low_fps_time>=4.0 and shadow_tier<3:
			set_shadow_tier(shadow_tier+1)
			very_low_fps_time=0.0
		high_fps_time=high_fps_time+perf_elapsed if fps>=59.0 else 0.0
		if low_fps_time>=2.0:
			render_scale=maxf(.55 if graphics_mode==0 else .7,render_scale-.05)
			low_fps_time=0.0
			get_viewport().scaling_3d_scale=render_scale
		elif high_fps_time>=8.0 and render_scale<(.9 if graphics_mode==0 else 1.0):
			render_scale=minf(.9 if graphics_mode==0 else 1.0,render_scale+.025)
			high_fps_time=0.0
			get_viewport().scaling_3d_scale=render_scale
	print("ARENA_PROFILE fps=",fps," scale=",render_scale," shadows=",shadow_tier," calls=",int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))," tris=",int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))," physics_ms=",snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,.01))
	profile_start_usec=now
	profile_frames=0
	perf_elapsed=0.0

func _physics_process(delta: float) -> void:
	if not active or paused:
		return
	if start_deadline>0:
		start_delay=maxf(0,float(start_deadline-Time.get_ticks_msec())/1000.0)
		if start_delay>0:return
		start_deadline=0
	update_impacts(delta)
	update_dust(delta)
	hit_number_time=maxf(0,hit_number_time-delta)
	feed_time=maxf(0,feed_time-delta)
	med_cooldown=maxf(0,med_cooldown-delta)
	if med_time>0 and alive(player):
		med_time=maxf(0,med_time-delta)
		player.set_meta("health",minf(100,float(player.get_meta("health"))+25*delta))
	refresh_aim_assist(delta)
	look_sway=look_sway.lerp(Vector2.ZERO,minf(delta*8.0,1.0))
	shot_kick=move_toward(shot_kick,0,delta*.45)
	camera.fov=lerpf(camera.fov,(32.0 if weapon_slot==2 else 46.0) if aim_down else (66.0 if sprinting else 60.0),minf(delta*12,1))
	gun.position.x=lerpf(gun.position.x,(.02 if aim_down else .41)+look_sway.x*.025,minf(delta*12,1))
	remaining -= delta
	if remaining <= 0:
		remaining = 0
		finish_round()
		return
	hit_flash = maxf(0, hit_flash-delta)
	fire_flash = maxf(0, fire_flash-delta)
	fire_left = maxf(0, fire_left-delta)
	flash.visible = fire_flash>0
	gun.position.z = lerpf(gun.position.z,-.68+shot_kick,delta*20)
	var speed:float=player.get_real_velocity().slide(Vector3.UP).length()
	movement_phase+=delta*speed*2.85
	var bob:float=sin(movement_phase)*.013*minf(speed/5.0,1.0)
	var reload_phase:=0.0 if reload_left<=0.0 else 1.0-clampf(reload_left/RELOADS[weapon_slot],0,1)
	var reload_dip:=sin(reload_phase*PI)*.15
	weapon_change=maxf(0,weapon_change-delta)
	gun.position.y=lerpf(gun.position.y,(-.29 if aim_down else (-.50 if sprinting else -.245))+bob-weapon_change*.55-reload_dip+look_sway.y*.018,delta*12)
	gun.rotation.x=lerpf(gun.rotation.x,(-.20 if sprinting else 0.0)-shot_kick*.65+look_sway.y*.04,delta*12)
	gun.rotation.y=lerpf(gun.rotation.y,(0.0 if aim_down else deg_to_rad(19.0))+look_sway.x*.045,delta*12)
	camera.position.y=lerpf(camera.position.y,1.60+bob*.33,delta*12)
	if reload_left > 0:
		reload_left -= delta
		gun.rotation.z = sin(reload_phase*PI)*.48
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
			if benchmark_active:
				input=benchmark_input()
			elif move_id>=0:
				input = (move_now-move_origin).limit_length(64.0)/64.0
			else:
				input = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).limit_length()
			if input.length()<.08: input=Vector2.ZERO
			sprinting=input.y<-.86 and not aim_down and not trigger and fire_left<=0 and reload_left<=0
			var move: Vector3 = a.basis*Vector3(input.x,0,input.y)
			var desired := move*(3.0 if aim_down else (5.0 if sprinting else 3.8))
			var horizontal := Vector3(a.velocity.x,0,a.velocity.z).move_toward(desired,delta*(22.0 if input.length()>.08 else 28.0))
			a.velocity.x=horizontal.x
			a.velocity.z=horizontal.z
			a.velocity.y = maxf(a.velocity.y-9.8*delta,-12.0)
			a.move_and_slide()
			if a.is_on_floor():
				step_distance+=a.get_real_velocity().slide(Vector3.UP).length()*delta
				var step_length:=1.35 if sprinting else 1.05
				if step_distance>=step_length:
					step_distance=fmod(step_distance,step_length)
					sound_event("contact",.28 if sprinting else .22,1.0)
			if trigger or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or auto_fire:
				shoot(trigger or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		else:
			bot_tick(a,delta)
	if active and objective_mode:
		update_objective(delta)

func aim_motion(motion: Vector2) -> void:
	var sensitivity := (.0018 if aim_down else .003)*sensitivity_multiplier*assist_factor
	look_sway=Vector2(clampf(motion.x/100.0,-1.0,1.0),clampf(motion.y/100.0,-1.0,1.0))
	yaw -= motion.x*sensitivity
	pitch = clampf(pitch-motion.y*sensitivity,-1.32,1.32)
	player.rotation.y = yaw
	camera.rotation.x = pitch

func _input(event: InputEvent) -> void:
	if hud==null: return
	if benchmark_active:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: finish_benchmark(true)
		elif event is InputEventScreenTouch and event.pressed and event.position.x<160 and event.position.y<110: finish_benchmark(true)
		return
	if not active or paused:
		if menu_page=="arsenal" and is_instance_valid(inspection_model):
			if event is InputEventScreenTouch:
				if event.pressed and event.position.x>get_viewport().get_visible_rect().size.x*.54:
					inspect_id=event.index
					return
				elif not event.pressed and event.index==inspect_id:
					inspect_id=-1
					return
			elif event is InputEventScreenDrag and event.index==inspect_id:
				inspect_yaw+=event.relative.x*.012
				inspection_model.rotation.y=inspect_yaw
				return
		if event is InputEventScreenTouch and event.pressed:
			hud.menu_tap(event.position)
		elif event is InputEventMouseButton and not OS.has_feature("mobile") and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			hud.menu_tap(event.position)
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_ESCAPE:
				if menu_page=="settings" or menu_page=="arsenal": menu_action("back")
				elif paused: resume_round()
			elif event.keycode==KEY_ENTER:
				if paused: resume_round()
				elif menu_page=="main": begin_round()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER and not active:
			begin_round()
		if event.keycode == KEY_R:
			reload_weapon()
		if event.keycode == KEY_Q: switch_weapon()
		if event.keycode == KEY_E: use_medkit()
		if event.keycode == KEY_F: aim_down=not aim_down
		if event.keycode == KEY_ESCAPE:
			pause_round()
			return
	if event is InputEventMouseMotion and active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		aim_motion(event.relative)
	if event is InputEventMouseButton and event.pressed and not active:
		begin_round()
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		var s := get_viewport().get_visible_rect().size
		if event.pressed:
			if p.x<160 and p.y<110:
				pause_round()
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
				save_preferences()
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

func save_visual_frame(name:String) -> bool:
	for i in range(3):await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	if image==null or image.is_empty():return false
	var folder:=ProjectSettings.globalize_path("res://build/evidence")
	DirAccess.make_dir_recursive_absolute(folder)
	var path:=folder+"/visual-"+name+".png"
	var ok:=image.save_png(path)==OK
	print("ARENA_VISUAL_FRAME ",name," ",image.get_width(),"x",image.get_height()," ",ok)
	return ok

func run_visual_test() -> void:
	# A render-only QA tour. Staged shots are explicitly named; live shots
	# come from the normal gameplay simulation. Never label staging as a match test.
	var ok:=true
	ok=(await save_visual_frame("lobby")) and ok
	menu_action("operative_next")
	menu_action("mode_team")
	ok=(await save_visual_frame("lobby-operative-team")) and ok
	menu_action("operative_next")
	menu_action("mode_control")
	menu_action("arsenal")
	ok=(await save_visual_frame("armory")) and ok
	menu_action("weapon_2")
	menu_action("skin_1")
	ok=(await save_visual_frame("armory-precision")) and ok
	menu_action("back")
	menu_action("settings")
	ok=(await save_visual_frame("settings")) and ok
	menu_action("back")
	selected_weapon=0
	selected_skin[0]=0
	tint_emitter(weapons[0],0)
	begin_round()
	for i in range(55):await get_tree().physics_frame
	ok=(await save_visual_frame("live-spawn")) and ok
	# Drive the same touch control as a player for a genuine approach.
	auto_fire=false
	var tap:=InputEventScreenTouch.new()
	tap.index=3
	tap.position=Vector2(135,500)
	tap.pressed=true
	_input(tap)
	var drag:=InputEventScreenDrag.new()
	drag.index=3
	drag.position=Vector2(135,434)
	drag.relative=Vector2(0,-66)
	_input(drag)
	for i in range(145):await get_tree().physics_frame
	tap.pressed=false
	_input(tap)
	for i in range(12):await get_tree().physics_frame
	ok=(await save_visual_frame("live-approach")) and ok
	auto_fire=true
	# Deterministic camera/pose alignment used to compare against concept art.
	set_physics_process(false)
	var positions:Array[Vector3]=[Vector3(-2.2,.12,6.4),Vector3(-2.1,.12,4.1),Vector3(3.0,.12,2.1),Vector3(-5.0,.12,-.5),Vector3(.8,.12,-.4),Vector3(4.0,.12,-6),Vector3(-3.5,.12,-9),Vector3(10,.12,-8)]
	for i in range(actors.size()):
		reset_actor(actors[i])
		actors[i].position=positions[i]
		actors[i].rotation.y=PI if i>=4 else (-.25 if i==1 else 0.0)
		actors[i].reset_physics_interpolation()
		if i>0:
			var model:=actors[i].get_node("Fighter") as Node3D
			var animator:=model.get_meta("animator",null) as AnimationPlayer
			if animator:
				animator.play("Stride" if i==1 or i==2 else "Ready")
				animator.advance(.16+float(i%3)*.10)
				follow_bot_hands(model)
	yaw=-.40
	pitch=.025
	player.rotation.y=yaw
	camera.rotation.x=pitch
	player.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	capture_owner=0
	capture_progress=1.0
	capture_contested=false
	hit_flash=0.0
	hit_number_time=0.0
	feed_time=0.0
	capture_mat.albedo_color=BLUE
	capture_glow_mat.set_shader_parameter("tint",BLUE)
	capture_sign.modulate=BLUE
	score=[86,64]
	remaining=272
	# Reposition the real in-world camera to the agreed plaza composition.
	for i in range(4):await get_tree().process_frame
	ok=(await save_visual_frame("staged-plaza")) and ok
	# Actual same scene at the adaptive fallback tier (not an FPS benchmark).
	set_shadow_tier(3)
	ok=(await save_visual_frame("staged-low-tier-plaza")) and ok
	set_shadow_tier(0)
	player.rotation.y=-.55
	player.position=Vector3(1.0,.12,5.9)
	player.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	ok=(await save_visual_frame("staged-saloon-close")) and ok
	var outside_pos:=player.position
	var outside_yaw:=player.rotation.y
	var hero_basis:=Basis(Vector3.UP,deg_to_rad(-58.0))
	player.position=Vector3(10.8,0,-4.8)+hero_basis*Vector3(0,.12,1.28)*.92
	player.rotation.y=deg_to_rad(-58.0)
	camera.rotation.x=.02
	player.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	ok=(await save_visual_frame("staged-saloon-interior")) and ok
	player.position=Vector3(17.5,.12,-7.0)
	player.rotation.y=-.24
	camera.rotation.x=.02
	player.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	ok=(await save_visual_frame("staged-rail-spur")) and ok
	player.position=outside_pos
	player.rotation.y=outside_yaw
	camera.rotation.x=pitch
	player.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	# Resume actual AI movement from the staged state for a gameplay render.
	score=[0,0]
	remaining=ROUND_TIME
	capture_owner=-1
	capture_progress=0
	set_physics_process(true)
	for i in range(120):await get_tree().physics_frame
	ok=(await save_visual_frame("live-plaza")) and ok
	# Sequential actual rendered frames for gait / hand-pose inspection.
	# Keep these explicitly diagnostic: the match resumed from staged positions.
	for i in range(6):
		for step in range(5):await get_tree().physics_frame
		ok=(await save_visual_frame("motion-%02d"%i)) and ok
	print("ARENA_VISUAL_TEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

func run_self_test() -> void:
	for i in range(20):
		await get_tree().physics_frame
	set_physics_process(false)
	var ok := true
	ok = check(actors.size()==8,"eight actors and team composition") and ok
	ok = check(art.modules.size()>=30,"frontier kit and walkable layout imported") and ok
	ok = check(navigation.get_point_count()>60 and covers.size()>12,"three-lane navigation and cover") and ok
	var connected:=true
	var center_id:=navigation.get_closest_point(HILL_POS)
	for a in actors:
		var start_id:=navigation.get_closest_point(a.get_meta("home"))
		if navigation.get_point_path(start_id,center_id).is_empty(): connected=false
	ok = check(connected,"all eight spawns connected to central objective") and ok
	set_shadow_tier(2)
	ok = check(shadow_tier==2 and (actors[1].get_node("Fighter/GroundContact") as MeshInstance3D).visible,"adaptive contact shadow fallback") and ok
	set_shadow_tier(3)
	ok = check(not sun_light.shadow_enabled and (art.ground_material.get_shader_parameter("static_shadow_strength")>0.9 or art.fallback_sun_shadow.visible),"low tier baked directional ground shading") and ok
	ok=check(art.ground_material.get_shader_parameter("baked_ground_mode")==true and art.ground_material.get_shader_parameter("has_light_map")==true,"adaptive ground uses precomputed color and soft static shading") and ok
	set_shadow_tier(0)
	var rig := actors[1].get_node("Fighter") as Node3D
	var rig_anim := rig.get_meta("animator",null) as AnimationPlayer
	ok = check(rig_anim != null and rig_anim.has_animation("Ready") and rig_anim.has_animation("Stride") and rig_anim.has_animation("Walk"),"rigged character and three grounded animation clips") and ok
	var prop:Node3D=rig.get_meta("prop_lod")
	var prop_tris:=0
	var prop_surfaces:=0
	for child in prop.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		prop_surfaces+=mi.mesh.get_surface_count()
		for si in range(mi.mesh.get_surface_count()):
			prop_tris+=int(mi.mesh.surface_get_array_index_len(si)/3.0)
	ok = check(prop_surfaces==1 and prop_tris>500 and prop_tris<1500,"lightweight one-material held prop") and ok
	var normal_surfaces:=0
	for child in weapons[0].find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		for si in range(mi.mesh.get_surface_count()):
			var mat:=mi.get_active_material(si) as StandardMaterial3D
			if mat and mat.normal_enabled and mat.normal_texture!=null:normal_surfaces+=1
	ok=check(normal_surfaces>=3,"decorative first-person material normal maps are loaded") and ok

	var pose_model:=actors[1].get_node("Fighter") as Node3D
	var pose_animator:=pose_model.get_meta("animator") as AnimationPlayer
	pose_animator.play("Ready")
	pose_animator.seek(.12,true)
	follow_bot_hands(pose_model)
	var ready_position:Vector3=pose_model.get_meta("prop_lod").position
	pose_animator.play("Stride")
	pose_animator.seek(.12,true)
	follow_bot_hands(pose_model)
	var stride_position:Vector3=pose_model.get_meta("prop_lod").position
	ok=check(ready_position.distance_to(stride_position)>.04,"held prop follows animated hands") and ok
	pose_animator.play("Ready")
	ok = check(camera.current and player.is_on_floor(),"player camera and ground collision") and ok
	ok = check(ammo==27 and remaining>0,"round initializes") and ok
	var open_door:Dictionary=ray_hit(Vector3(-7.1,1.5,-1.6),Vector3(-8.95,1.5,-1.6),player)
	var closed_wall:Dictionary=ray_hit(Vector3(-7.65,1.5,-.05),Vector3(-8.1,1.5,-.05),player)
	ok = check(open_door.is_empty() and not closed_wall.is_empty(),"saloon doorway and solid storefront collision") and ok
	var hero_origin:=Vector3(10.8,0,-4.8)
	var hero_basis:=Basis(Vector3.UP,deg_to_rad(-58.0))
	var hero_front:=hero_origin+hero_basis*Vector3(0,1.3,5.4)*.92
	var hero_back:=hero_origin+hero_basis*Vector3(0,1.3,-5.7)*.92
	var front_clear:=PhysicsRayQueryParameters3D.create(hero_front,hero_back,1)
	var blocked:=PhysicsRayQueryParameters3D.create(hero_origin+hero_basis*Vector3(3.0,1.3,4.2)*.92,hero_origin+hero_basis*Vector3(3.0,1.3,1.9)*.92,1)
	ok=check(get_world_3d().direct_space_state.intersect_ray(front_clear).is_empty() and not get_world_3d().direct_space_state.intersect_ray(blocked).is_empty(),"hero saloon front and rear doors pass through, wall solid") and ok
	var hero_inside:=navigation.get_closest_point(hero_origin+hero_basis*Vector3(0,.12,-.8)*.92)
	ok=check(not navigation.get_point_path(hero_inside,center_id).is_empty(),"real saloon interior connected to plaza navigation") and ok
	# A real CharacterBody3D traverses the visible saloon stairs onto its balcony.
	player.position=hero_origin+hero_basis*Vector3(5.52,.12,-1.82)*.92
	player.reset_physics_interpolation()
	var stair_top:=false
	for i in range(130):
		await get_tree().physics_frame
		var forward:=hero_basis*Vector3(0,0,3.8)
		player.velocity=Vector3(forward.x,maxf(player.velocity.y-9.8/60.0,-7.0),forward.z)
		player.move_and_slide()
		var local:=hero_basis.inverse()*(player.position-hero_origin)/.92
		if local.z>3.78 and local.y>3.0:
			stair_top=true
			break
	var balcony_reached:=false
	if stair_top:
		for i in range(50):
			await get_tree().physics_frame
			var across:=hero_basis*Vector3(-3.3,0,0)
			player.velocity=Vector3(across.x,maxf(player.velocity.y-9.8/60.0,-7.0),across.z)
			player.move_and_slide()
			var local:=hero_basis.inverse()*(player.position-hero_origin)/.92
			if local.x<4.18 and local.y>3.0:
				balcony_reached=true
				break
	ok=check(stair_top and balcony_reached,"player physically climbs exterior saloon stairs and enters balcony") and ok
	player.velocity=Vector3.ZERO

	var enemy: CharacterBody3D = actors[4]
	player.position=Vector3(0,.12,24)
	player.rotation.y=0.0
	player.reset_physics_interpolation()
	enemy.position = player.position+Vector3(0,0,-5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok = check(shoot(true) and ammo==26,"shoot consumes ammo through actual raycast") and ok
	ok = check(float(enemy.get_meta("health"))==100.0 and float(enemy.get_meta("armor"))==25.0,"raycast damages enemy armor") and ok
	damage(enemy,125,0)
	ok = check(score[0]==1 and not alive(enemy),"elimination and score") and ok
	reset_actor(enemy)
	ok = check(alive(enemy) and enemy.collision_layer==2,"respawn restores health and collision") and ok
	reload_weapon()
	ok = check(reload_left>0,"reload starts") and ok
	score[0]=SCORE_LIMIT-1
	damage(enemy,150,0)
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
	for i in range(3): switch_weapon()
	ok = check(weapon_slot==0 and ammo==27,"switch restores primary ammo") and ok
	pause_round()
	ok = check(paused and menu_page=="pause","pause menu opens") and ok
	menu_action("settings")
	menu_action("sensitivity_plus")
	ok = check(menu_page=="settings" and is_equal_approx(sensitivity_multiplier,1.1),"sensitivity setting applies") and ok
	menu_action("graphics_1")
	ok = check(graphics_mode==1,"graphics preset applies") and ok
	menu_action("back")
	menu_action("resume")
	ok = check(active and not paused,"resume restores play") and ok
	leave_round()
	menu_action("arsenal")
	menu_action("weapon_2")
	menu_action("skin_1")
	ok = check(menu_page=="arsenal" and selected_weapon==2 and selected_skin[2]==1 and tint_emitter(weapons[2],1)>0,"arsenal selection and real paint material") and ok
	ok = check(weapon_showcase.visible and not lobby_figure.visible and is_instance_valid(inspection_model),"actual enlarged item inspection") and ok
	ok = check(audio_streams.size()==10,"original game sound effects imported") and ok
	menu_action("back")
	menu_action("play")
	ok = check(weapon_slot==2 and ammo==MAGAZINES[2] and weapons[2].visible,"selected loadout starts match") and ok
	leave_round()
	var sample:Array[float]=[.02,.02,.02,.02]
	var metrics:=benchmark_summary(sample)
	ok = check(is_equal_approx(metrics.x,50.0) and is_equal_approx(metrics.y,50.0),"benchmark frame statistics") and ok
	start_benchmark()
	ok = check(benchmark_active and active and benchmark_input().length()>.5,"automated real-match benchmark starts") and ok
	finish_benchmark(true)
	ok = check(not active and not benchmark_active and menu_page=="settings","benchmark cancellation returns settings") and ok
	menu_action("back")
	menu_action("mode_team")
	menu_action("play")
	ok=check(active and not objective_mode and not capture_ring.visible and float(player.get_meta("armor"))==MAX_ARMOR,"selectable 4v4 team battle has its own scoring and armor") and ok
	leave_round()
	menu_action("mode_control")
	menu_action("operative_next")
	ok=check(selected_mode==0 and selected_operative==1 and is_instance_valid(lobby_rig),"selectable operative and capture mode") and ok
	menu_action("operative_next")
	ok=check(selected_operative==0 and is_instance_valid(player_arms),"operative selection updates actual cosmetic sleeves") and ok

	print("ARENA_SELF_TEST "+("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func run_sim_test() -> void:
	for i in range(25):
		await get_tree().physics_frame
	var initial := player.position
	var bot_initial: Vector3 = actors[4].position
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
	ok = check((actors[4] as CharacterBody3D).position.distance_to(bot_initial)>0.2,"bot AI moves") and ok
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
	ok = check(ammo==27 and reload_left<=0.0,"reload completes in real physics loop") and ok
	var approach := false
	var flank_left := false
	var flank_right := false
	for i in range(1200):
		await get_tree().physics_frame
		for a in actors:
			if a!=player and alive(a) and Vector2(a.position.x,a.position.z).length()<=HILL_RADIUS:
				approach=true
			if a!=player and alive(a) and absf(a.position.z)<14:
				if a.position.x < -12: flank_left=true
				if a.position.x > 12: flank_right=true
	ok = check(flank_left and flank_right,"AI uses both flanking lanes") and ok
	ok = check(approach,"bots reach contested capture zone in live physics simulation") and ok
	ok=check(dust_cursor>0 and dust_puffs.size()==24,"actual grounded movement emits pooled footstep particles") and ok
	remaining=0.01
	for i in range(3):
		await get_tree().physics_frame
	ok = check(finished and not active,"timer ends match") and ok
	print("ARENA_SIM_TEST "+("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)

func run_team_sim_test() -> void:
	var approached:=false
	var spread:=false
	var scored:=false
	for i in range(1800):
		await get_tree().physics_frame
		if i%30==0:
			var near:Array[Vector3]=[]
			for a in actors:
				if a!=player and alive(a) and absf(a.position.z)<14:
					near.append(a.position)
			if near.size()>=4 and i>360:
				approached=true
				for p in near:
					for q in near:
						if p.distance_to(q)>12.0:spread=true
			if score[0]+score[1]>0:scored=true
		if finished:break
	var ok:=check(not objective_mode and not capture_ring.visible,"team battle has no capture objective")
	ok=check(approached and spread,"team battle uses separated arena routes") and ok
	ok=check(scored,"bots complete actual team eliminations") and ok
	print("ARENA_TEAM_SIM_TEST "+("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
