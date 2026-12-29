extends Control
var arena: Node3D
const LIGHT := Color("#edf8fc")
const DIM := Color("#b7c8ce")
const BLUE := Color("#3dcee6")
const ORANGE := Color("#ff975d")
const BG := Color(0.025,0.07,0.10,0.84)
const SPORT_FONT := preload("res://assets/hud-bold-italic.ttf")
var menu_buttons: Dictionary = {}
func _process(_delta: float) -> void:
	if arena==null: return
	if arena.active and not arena.paused:
		queue_redraw()
	elif arena.menu_dirty:
		arena.menu_dirty=false
		queue_redraw()

func button(id: String, r: Rect2, title: String, chosen:=false, px:=22) -> void:
	menu_buttons[id]=r
	card(r,Color("#157e94") if chosen else Color(.09,.17,.22,.93),10)
	var font: Font = SPORT_FONT if px>=24 else ThemeDB.fallback_font
	var w:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	label_at(title,Vector2(r.position.x+(r.size.x-w)*.5,r.position.y+r.size.y*.5+px*.35),px,LIGHT)

func menu_tap(point: Vector2) -> void:
	for id in menu_buttons:
		if (menu_buttons[id] as Rect2).has_point(point):
			arena.menu_action(id)
			queue_redraw()
			return

func render_menu() -> void:
	menu_buttons.clear()
	var s:=size
	draw_rect(Rect2(Vector2.ZERO,s),Color(.015,.03,.044,.26))
	if arena.menu_page=="main":
		draw_rect(Rect2(0,0,s.x*.44,s.y),Color(.02,.055,.075,.94))
		draw_rect(Rect2(30,46,5,62),BLUE)
		label_at("ARENA",Vector2(52,106),70)
		label_at("COPPER CROSSING",Vector2(56,147),31,BLUE)
		label_at("ЛОКАЛЬНЫЙ МАТЧ  •  4 × 4",Vector2(56,194),19,DIM)
		draw_line(Vector2(56,216),Vector2(s.x*.39,216),Color(.34,.55,.59,.65),2)
		label_at("КОНТРОЛЬ ТОЧКИ",Vector2(56,263),24)
		label_at("МЕДНЫЙ ПЕРЕВАЛ",Vector2(56,296),19,DIM)
		if arena.finished:
			var title: String="ПОБЕДА" if arena.score[0]>arena.score[1] else ("НИЧЬЯ" if arena.score[0]==arena.score[1] else "ПОРАЖЕНИЕ")
			label_at(title+"   "+str(arena.score[0])+" : "+str(arena.score[1]),Vector2(56,345),26)
		button("play",Rect2(56,s.y*.59,s.x*.34,65),"НАЧАТЬ МАТЧ",true,27)
		button("arsenal",Rect2(56,s.y*.70,s.x*.34,58),"ОРУЖЕЙНАЯ",false,23)
		button("settings",Rect2(56,s.y*.80,s.x*.34,58),"НАСТРОЙКИ",false,23)
		card(Rect2(s.x-310,24,280,56),BG)
		label_at("ОПЕРАТИВНИК  /  07",Vector2(s.x-285,59),19)
		label_at(arena.WEAPON_NAMES[arena.selected_weapon],Vector2(s.x*.57,s.y-48),24)
		label_at("OFFLINE BUILD  /  v0.6.4",Vector2(56,s.y-28),15,DIM)
	elif arena.menu_page=="arsenal":
		draw_rect(Rect2(0,0,s.x*.52,s.y),Color(.02,.055,.075,.96))
		label_at("ОРУЖЕЙНАЯ",Vector2(40,70),38)
		label_at("ВЫБЕРИ СНАРЯЖЕНИЕ",Vector2(40,105),17,DIM)
		for i in range(4):
			button("weapon_%d"%i,Rect2(40,128+68*i,s.x*.425,57),arena.WEAPON_NAMES[i],i==arena.selected_weapon,22)
		label_at("ОКРАСКА КОРПУСА",Vector2(40,435),22,BLUE)
		for i in range(4):
			var x:=40+(i%2)*s.x*.216
			var y:=455+floori(i/2.0)*62
			var r:=Rect2(x,y,s.x*.205,51)
			button("skin_%d"%i,r,arena.SKIN_NAMES[i],i==arena.selected_skin[arena.selected_weapon],15)
			draw_rect(Rect2(x+10,y+13,9,25),arena.SKIN_TINTS[i])
		button("back",Rect2(40,s.y-65,s.x*.425,50),"ГОТОВО",true,22)
		card(Rect2(s.x*.55,30,s.x*.41,100),BG)
		label_at(arena.WEAPON_NAMES[arena.selected_weapon],Vector2(s.x*.57,77),30)
		label_at("МАГАЗИН  %d   /   ЗАПАС  %d"%[arena.MAGAZINES[arena.selected_weapon],arena.RESERVES[arena.selected_weapon]],Vector2(s.x*.57,105),17,DIM)
		card(Rect2(s.x*.56,s.y-95,s.x*.40,65),BG)
		label_at("ОФЛАЙН • КАСТОМИЗАЦИЯ",Vector2(s.x*.58,s.y-54),17,DIM)
	elif arena.menu_page=="settings":
		draw_rect(Rect2(Vector2.ZERO,s),Color(.012,.036,.055,.93))
		label_at("НАСТРОЙКИ",Vector2(50,74),42)
		label_at("ГРАФИКА",Vector2(50,132),25,BLUE)
		for i in range(3):
			button("graphics_%d"%i,Rect2(50+i*(s.x-100)/3.0,155,(s.x-130)/3.0,64),arena.GRAPHICS_NAMES[i],i==arena.graphics_mode,17)
		label_at("ЦЕЛЬ: 60 FPS   •   3D-РАЗРЕШЕНИЕ ПОДСТРАИВАЕТСЯ В АДАПТИВНЫХ РЕЖИМАХ",Vector2(50,249),17,DIM)
		label_at("УПРАВЛЕНИЕ",Vector2(50,310),25,BLUE)
		label_at("ЧУВСТВИТЕЛЬНОСТЬ",Vector2(50,366),21)
		button("sensitivity_minus",Rect2(s.x*.52,332,70,53),"−",false,30)
		label_at("%d%%"%int(round(arena.sensitivity_multiplier*100)),Vector2(s.x*.63,368),24)
		button("sensitivity_plus",Rect2(s.x*.75,332,70,53),"+",false,30)
		label_at("АВТОМАТИЧЕСКИЙ ОГОНЬ",Vector2(50,440),22)
		button("auto",Rect2(s.x*.69,404,s.x*.25,56),"ВКЛ" if arena.auto_fire else "ВЫКЛ",arena.auto_fire,22)
		label_at("СЧЁТЧИК FPS",Vector2(50,513),22)
		button("fps",Rect2(s.x*.69,477,s.x*.25,56),"ВКЛ" if arena.show_fps else "ВЫКЛ",arena.show_fps,22)
		label_at("Изменения сохраняются на устройстве",Vector2(50,s.y-102),18,DIM)
		button("back",Rect2(50,s.y-75,310,55),"НАЗАД",true,22)
		if not arena.paused:
			button("benchmark",Rect2(s.x*.43,s.y-75,s.x*.44,55),"ТЕСТ FPS • 65 С",false,20)
			if not arena.benchmark_result.is_empty(): label_at(arena.benchmark_result,Vector2(s.x*.43,s.y-100),18,BLUE)
	else:
		draw_rect(Rect2(Vector2.ZERO,s),Color(.01,.025,.04,.76))
		var w:=s.x*.37
		var x:=(s.x-w)*.5
		central("ПАУЗА",s.y*.27,44)
		button("resume",Rect2(x,s.y*.37,w,70),"ПРОДОЛЖИТЬ",true,26)
		button("settings",Rect2(x,s.y*.49,w,64),"НАСТРОЙКИ",false,23)
		button("exit",Rect2(x,s.y*.61,w,64),"В ГЛАВНОЕ МЕНЮ",false,23)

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
	if not arena.active or arena.paused:
		render_menu()
		return
	menu_buttons.clear()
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
	card(Rect2(18,16,50,45),BG,8)
	for i in range(3):
		draw_line(Vector2(30,29+i*10),Vector2(56,29+i*10),LIGHT,3,true)
	label_at("COPPER CROSSING",Vector2(82,34),17,LIGHT)
	label_at("4×4",Vector2(82,56),13,DIM)
	if arena.show_fps: label_at("FPS —" if arena.fps<0 else "%d FPS" % int(arena.fps),Vector2(27,82),16,DIM if arena.fps<0 else (BLUE if arena.fps>=55 else ORANGE))
	if arena.benchmark_active:
		card(Rect2(27,100,230,38),BG,8)
		label_at("ТЕСТ FPS • %d С"%ceili(maxf(0,65.0-arena.benchmark_seconds)),Vector2(39,125),16,BLUE)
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
