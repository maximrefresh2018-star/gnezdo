extends Control
var arena: Node3D
const LIGHT := Color("#edf8fc")
const DIM := Color("#b7c8ce")
const BLUE := Color("#3dcee6")
const ORANGE := Color("#ff975d")
const BG := Color(0.025,0.07,0.10,0.84)
func _process(_delta: float) -> void:
	queue_redraw()
func label_at(t: String,p: Vector2,px:int=24,col:Color=LIGHT) -> void:
	draw_string(ThemeDB.fallback_font,p,t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
func central(t:String,y:float,px:int,col:Color=LIGHT) -> void:
	var w := ThemeDB.fallback_font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	label_at(t,Vector2((size.x-w)/2,y),px,col)
func card(r: Rect2,c: Color=BG,cut: float=12.0) -> void:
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
		label_at("КОМАНДНЫЙ МАТЧ",Vector2(56,263),24)
		label_at("3 × 3   •   БОТЫ",Vector2(56,299),21,DIM)
		if arena.finished:
			var title := "ПОБЕДА" if arena.score[0]>arena.score[1] else ("НИЧЬЯ" if arena.score[0]==arena.score[1] else "ПОРАЖЕНИЕ")
			label_at(title+"   "+str(arena.score[0])+" : "+str(arena.score[1]),Vector2(56,355),29)
		card(Rect2(56,s.y*.62, s.x*.34,76),Color("#137f96"),14)
		label_at("СЫГРАТЬ ЕЩЁ" if arena.finished else "НАЧАТЬ МАТЧ",Vector2(82,s.y*.62+49),30)
		label_at("Коснись экрана для старта",Vector2(56,s.y*.62+117),18,DIM)
		label_at("OFFLINE BUILD  /  v0.3.1",Vector2(56,s.y-33),15,DIM)
		# location and mode tag
		card(Rect2(s.x-310,24,280,56),BG)
		label_at("ОПЕРАТИВНИК  /  07",Vector2(s.x-285,59),19,LIGHT)
		card(Rect2(s.x-270,s.y-83,240,53),BG)
		label_at("МЕДНЫЙ ПЕРЕВАЛ",Vector2(s.x-252,s.y-50),18,LIGHT)
		return
	# Spacious arcadish overlay: a real image, not a mockup. Bright white stats with compact shadows.
	var secs := int(arena.remaining)
	central("%02d:%02d" % [secs/60,secs%60],42,28)
	draw_rect(Rect2(mid.x-188,57,376,6),Color(0,0,0,.32))
	draw_rect(Rect2(mid.x-188,57,184*float(arena.score[0])/15.0,6),BLUE)
	draw_rect(Rect2(mid.x+4,57,184*float(arena.score[1])/15.0,6),ORANGE)
	label_at("%02d" % int(arena.score[0]),Vector2(mid.x-220,68),32)
	label_at("%02d" % int(arena.score[1]),Vector2(mid.x+174,68),32)
	label_at("COPPER CROSSING",Vector2(27,35),19,LIGHT)
	label_at("КОМАНДНЫЙ БОЙ / 3×3",Vector2(27,59),13,DIM)
	var hp := float(arena.player.get_meta("health",100))
	var hpx:float=mid.x-260
	draw_rect(Rect2(hpx-8,s.y-100,248,62),Color(.02,.015,.01,.23))
	label_at("%03d" % int(hp),Vector2(hpx,s.y-55),48)
	label_at("ЗДОРОВЬЕ",Vector2(hpx+104,s.y-57),16,Color("#fff6e8"))
	draw_rect(Rect2(hpx,s.y-43,230,9),Color(.02,.01,.008,.38))
	draw_rect(Rect2(hpx,s.y-43,230*hp/100.0,9),Color("#ebf7e6") if hp>30 else ORANGE)
	var amx:float=mid.x+70
	label_at("%02d/20" % arena.ammo,Vector2(amx,s.y-55),42)
	draw_rect(Rect2(amx,s.y-43,185,9),Color(.02,.01,.008,.38))
	draw_rect(Rect2(amx,s.y-43,185*float(arena.ammo)/20.0,9),Color("#f1e4c8"))
	var c := mid
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_line(c+d*5,c+d*16,LIGHT,2,true)
	draw_circle(c,1.4,LIGHT)
	var joy: Vector2 = arena.move_origin if arena.move_id>=0 else Vector2(135,s.y-184)
	var knob: Vector2 = joy+(arena.move_now-joy).limit_length(64) if arena.move_id>=0 else joy
	outline_ring(joy,83,Color(.85,.96,1,.22))
	draw_circle(knob,35,Color(.98,.98,.98,.89))
	draw_arc(knob,30,0,TAU,32,Color(.9,1,1,.5),1.5,true)
	var shoot_p := Vector2(s.x-100,s.y-100)
	outline_ring(shoot_p,58,Color(.9,.98,1,.74))
	draw_arc(shoot_p,43,0,TAU,32,Color(.86,.95,1,.28),2,true)
	for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(shoot_p+d*13,shoot_p+d*25,LIGHT,2.5,true)
	draw_circle(shoot_p,4,LIGHT)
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
