extends Control
var arena: Node3D
const LIGHT := Color("#edf8fc")
const DIM := Color("#b7c8ce")
const BLUE := Color("#3dcee6")
const ORANGE := Color("#ff975d")
const BG := Color(0.025,0.07,0.10,0.84)
const SPORT_FONT := preload("res://assets/hud-bold-italic.ttf")
func _process(_delta: float) -> void:
	queue_redraw()
func label_at(t: String,p: Vector2,px:int=24,col:Color=LIGHT) -> void:
	var font: Font = SPORT_FONT if px>=24 else ThemeDB.fallback_font
	draw_string(font,p+Vector2(1.6,2.4),t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(.02,.025,.035,.68))
	draw_string(font,p,t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
func central(t:String,y:float,px:int,col:Color=LIGHT) -> void:
	var font: Font = SPORT_FONT if px>=24 else ThemeDB.fallback_font
	var w := font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	label_at(t,Vector2((size.x-w)/2,y),px,col)
func card(r: Rect2,c: Color=BG,cut: float=12.0) -> void:
	if r.size.x<1 or r.size.y<1: return
	cut=minf(cut,minf(r.size.x,r.size.y)*.45)
	var p := r.position
	var q := r.end
	draw_colored_polygon(PackedVector2Array([p+Vector2(cut,0),Vector2(q.x-cut,p.y),Vector2(q.x,p.y+cut),q+Vector2(-cut,0),Vector2(p.x+cut,q.y),Vector2(p.x,q.y-cut),p+Vector2(0,cut)]),c)
func outline_ring(p: Vector2,r: float,c: Color) -> void:
	draw_circle(p,r,Color(.02,.07,.10,.46))
	draw_arc(p,r,0,TAU,48,c,2.4,true)
func _draw() -> void:
	if arena == null or arena.player == null:
		return
	var s := size
	var mid := s/2
	if not arena.active:
		# A translucent left-aligned menu keeps the actual 3D map visible.
		draw_rect(Rect2(Vector2.ZERO,s),Color(.02,.04,.055,.28))
		draw_rect(Rect2(0,0,s.x*.44,s.y),Color(.02,.055,.075,.92))
		draw_rect(Rect2(30,46,5,62),BLUE)
		label_at("ARENA",Vector2(52,106),70)
		label_at("COPPER CROSSING",Vector2(56,147),31,BLUE)
		label_at("СЕТЬ НЕ ТРЕБУЕТСЯ",Vector2(56,199),18,DIM)
		draw_line(Vector2(56,220),Vector2(s.x*.39,220),Color(.34,.55,.59,.65),2)
		label_at("ЗАХВАТ ТОЧКИ",Vector2(56,263),24)
		label_at("4 × 4   •   БОТЫ",Vector2(56,299),21,DIM)
		if arena.finished:
			var title := "ПОБЕДА" if arena.score[0]>arena.score[1] else ("НИЧЬЯ" if arena.score[0]==arena.score[1] else "ПОРАЖЕНИЕ")
			label_at(title+"   "+str(arena.score[0])+" : "+str(arena.score[1]),Vector2(56,355),29)
		card(Rect2(56,s.y*.62, s.x*.34,76),Color("#137f96"),14)
		label_at("СЫГРАТЬ ЕЩЁ" if arena.finished else "НАЧАТЬ МАТЧ",Vector2(82,s.y*.62+49),30)
		label_at("Коснись экрана для старта",Vector2(56,s.y*.62+117),18,DIM)
		label_at("OFFLINE BUILD  /  v0.6.0",Vector2(56,s.y-33),15,DIM)
		# location and mode tag
		card(Rect2(s.x-310,24,280,56),BG)
		label_at("ОПЕРАТИВНИК  /  07",Vector2(s.x-285,59),19,LIGHT)
		card(Rect2(s.x-270,s.y-83,240,53),BG)
		label_at("МЕДНЫЙ ПЕРЕВАЛ",Vector2(s.x-252,s.y-50),18,LIGHT)
		return
	# Spacious arcadish overlay: a real image, not a mockup. Bright white stats with compact shadows.
	var secs := int(arena.remaining)
	# Floating original score strip with opposing color wedges.
	card(Rect2(mid.x-260,12,520,50),Color(.035,.06,.10,.65),18)
	card(Rect2(mid.x-164,20,88,31),Color("#159bc7"),8)
	card(Rect2(mid.x+76,20,88,31),Color("#e17c39"),8)
	card(Rect2(mid.x-72,12,144,50),Color(.02,.035,.06,.76),10)
	central("%02d:%02d" % [secs/60,secs%60],48,32)
	label_at("%02d" % int(arena.score[0]),Vector2(mid.x-236,47),34)
	label_at("%02d" % int(arena.score[1]),Vector2(mid.x+178,47),34)
	draw_rect(Rect2(mid.x-161,48,82*clampf(float(arena.score[0])/float(arena.HILL_LIMIT if arena.objective_mode else arena.SCORE_LIMIT),0,1),3),LIGHT)
	draw_rect(Rect2(mid.x+79,48,82*clampf(float(arena.score[1])/float(arena.HILL_LIMIT if arena.objective_mode else arena.SCORE_LIMIT),0,1),3),LIGHT)
	label_at("COPPER CROSSING",Vector2(27,35),19,LIGHT)
	label_at("КОНТРОЛЬ ТОЧКИ / 4×4",Vector2(27,59),13,DIM)
	label_at("%d FPS" % int(arena.fps),Vector2(27,82),16,BLUE if arena.fps>=55 else ORANGE)
	label_at(arena.WEAPON_NAMES[arena.weapon_slot],Vector2(mid.x+73,s.y-104),13,DIM)
	if arena.objective_mode:
		var color: Color = arena.capture_color()
		var status := "СПОРНАЯ ТОЧКА" if arena.capture_contested else ("УДЕРЖИВАЙТЕ" if arena.capture_owner==0 else "ЗАХВАТИТЕ")
		draw_circle(Vector2(mid.x,93),19,Color(.02,.04,.05,.68))
		draw_arc(Vector2(mid.x,93),19,0,TAU,32,color,3,true)
		central("A",101,22,color)
		central(status,128,15,color)
		draw_rect(Rect2(mid.x-48,134,96,4),Color(.02,.03,.04,.6))
		if absf(arena.capture_progress)>.001:
			draw_rect(Rect2(mid.x-48,134,96*absf(arena.capture_progress),4),color)
		if arena.feed_time>0:
			central(arena.feed,mid.y-94,19,color)
	var hp := float(arena.player.get_meta("health",100))
	var armor := float(arena.player.get_meta("armor",0))
	var hpx:float=mid.x-293
	var hpy:float=s.y-84
	card(Rect2(hpx-12,hpy-27,300,75),Color(.025,.025,.035,.48),12)
	# Health icon, numerical status and armor below; both independent.
	draw_rect(Rect2(hpx+3,hpy-17,8,24),LIGHT)
	draw_rect(Rect2(hpx-5,hpy-9,24,8),LIGHT)
	label_at("%03d" % int(hp),Vector2(hpx+36,hpy+3),32)
	draw_rect(Rect2(hpx+109,hpy-17,164,16),Color(.02,.01,.008,.38))
	card(Rect2(hpx+109,hpy-17,164*hp/100.0,16),Color("#efcf62") if hp>30 else ORANGE,3)
	var sp:=Vector2(hpx+6,hpy+17)
	draw_colored_polygon(PackedVector2Array([sp+Vector2(-12,-7),sp+Vector2(12,-7),sp+Vector2(10,9),sp+Vector2(0,16),sp+Vector2(-10,9)]),LIGHT)
	label_at("%02d" % int(armor),Vector2(hpx+36,hpy+36),30,Color("#efc75d"))
	draw_rect(Rect2(hpx+109,hpy+15,164,12),Color(.02,.01,.008,.38))
	card(Rect2(hpx+109,hpy+15,164*armor/arena.MAX_ARMOR,12),Color("#dca943"),3)
	var amx:float=mid.x+73
	card(Rect2(amx-15,s.y-100,220,72),Color(.025,.025,.035,.49),12)
	label_at("%02d/%02d" % [arena.ammo,arena.reserve],Vector2(amx,s.y-55),39)
	draw_rect(Rect2(amx,s.y-44,185,7),Color(.02,.01,.008,.38))
	draw_rect(Rect2(amx,s.y-44,185*float(arena.ammo)/float(arena.magazine_size()),7),Color("#f1e4c8"))
	var c := mid
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_line(c+d*5,c+d*16,LIGHT,2,true)
	draw_circle(c,1.4,LIGHT)
	var joy: Vector2 = arena.move_origin if arena.move_id>=0 else Vector2(135,s.y-184)
	var knob: Vector2 = joy+(arena.move_now-joy).limit_length(64) if arena.move_id>=0 else joy
	outline_ring(joy,83,Color(.85,.96,1,.22))
	draw_circle(knob,35,Color(.98,.98,.98,.89))
	draw_arc(knob,30,0,TAU,32,Color(.9,1,1,.5),1.5,true)
	if arena.hit_number_time>0:
		central(str(arena.hit_number),mid.y-38-arena.hit_number_time*14,28,Color("#ffdd86"))
	var med_p:=Vector2(s.x-100,150)
	outline_ring(med_p,43,Color(.88,.96,1,.6))
	draw_rect(Rect2(med_p-Vector2(7,22),Vector2(14,44)),LIGHT)
	draw_rect(Rect2(med_p-Vector2(22,7),Vector2(44,14)),LIGHT)
	label_at(str(arena.medkits),med_p+Vector2(-45,-42),24,LIGHT)
	if arena.med_cooldown>0:
		draw_arc(med_p,44,-PI/2,-PI/2+TAU*(1-arena.med_cooldown/5),40,Color("#f4cd67"),4,true)
	var aim_p:=Vector2(s.x-100,s.y-260)
	outline_ring(aim_p,43,BLUE if arena.aim_down else Color(.9,.96,1,.60))
	draw_arc(aim_p,20,0,TAU,32,LIGHT,3,true)
	for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(aim_p+axis*16,aim_p+axis*29,LIGHT,3,true)
	var swap_p:=Vector2(s.x-230,s.y-245)
	outline_ring(swap_p,40,Color(.9,.96,1,.60))
	draw_line(swap_p+Vector2(-20,-8),swap_p+Vector2(20,-8),LIGHT,3,true)
	draw_line(swap_p+Vector2(-20,8),swap_p+Vector2(20,8),LIGHT,3,true)
	draw_colored_polygon(PackedVector2Array([swap_p+Vector2(20,-15),swap_p+Vector2(28,-8),swap_p+Vector2(20,-1)]),LIGHT)
	draw_colored_polygon(PackedVector2Array([swap_p+Vector2(-20,1),swap_p+Vector2(-28,8),swap_p+Vector2(-20,15)]),LIGHT)
	var shoot_p := Vector2(s.x-100,s.y-100)
	outline_ring(shoot_p,58,Color(.9,.98,1,.62))
	var zig:=PackedVector2Array([shoot_p+Vector2(-24,-27),shoot_p+Vector2(16,-27),shoot_p+Vector2(-2,-4),shoot_p+Vector2(24,-4),shoot_p+Vector2(-16,31),shoot_p+Vector2(-7,7),shoot_p+Vector2(-27,7)])
	draw_colored_polygon(zig,LIGHT)
	var reload_p := Vector2(s.x-230,s.y-85)
	outline_ring(reload_p,44,Color(.9,.96,1,.60))
	draw_arc(reload_p,20,.35,TAU-.35,32,LIGHT,3,true)
	draw_colored_polygon(PackedVector2Array([reload_p+Vector2(14,-16),reload_p+Vector2(27,-16),reload_p+Vector2(20,-4)]),LIGHT)
	card(Rect2(s.x-174,16,150,44))
	label_at("АВТО "+("ВКЛ" if arena.auto_fire else "ВЫКЛ"),Vector2(s.x-160,44),18,BLUE if arena.auto_fire else DIM)
	if arena.reload_left>0:
		central("ПЕРЕЗАРЯДКА",mid.y+100,23)
	if arena.hit_flash > 0:
		draw_rect(Rect2(0,0,s.x,s.y),Color(.8,.1,.07,.08))
		draw_arc(mid,155,PI*1.14,PI*1.86,40,Color(.95,.12,.08,.72),10,true)
	if hp<=0:
		central("ВОЗВРАЩЕНИЕ В БОЙ",mid.y,36)
