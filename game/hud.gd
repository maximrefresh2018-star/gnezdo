extends Control
var arena: Node3D
const LIGHT := Color("#edf8fc")
const DIM := Color("#b7c8ce")
const BLUE := Color("#41c7ec")
const ORANGE := Color("#ff9a4e")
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
	card(Rect2(r.position+Vector2(2,3),r.size),Color(.01,.02,.025,.66),10)
	card(r,Color("#116f87") if chosen else Color(.075,.135,.17,.96),10)
	draw_line(r.position+Vector2(14,2),Vector2(r.end.x-14,r.position.y+2),Color(.64,.83,.88,.25) if chosen else Color(.44,.55,.57,.16),1.5,true)
	if chosen: draw_rect(Rect2(r.position+Vector2(5,11),Vector2(3,r.size.y-22)),BLUE)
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
		draw_rect(Rect2(0,0,s.x*.44,s.y),Color(.014,.036,.053,.94))
		draw_colored_polygon(PackedVector2Array([Vector2(0,0),Vector2(s.x*.43,0),Vector2(s.x*.18,s.y),Vector2(0,s.y)]),Color(.04,.10,.14,.42))
		draw_rect(Rect2(30,46,5,62),ORANGE)
		label_at("ARENA",Vector2(52,106),70)
		label_at("COPPER CROSSING",Vector2(56,147),31,ORANGE)
		label_at("ОФЛАЙН • КОМАНДНЫЙ МАТЧ",Vector2(56,194),18,DIM)
		draw_line(Vector2(56,216),Vector2(s.x*.39,216),Color(.34,.55,.59,.65),2)
		label_at("РЕЖИМ 4 × 4   •   БОТЫ",Vector2(56,245),16,DIM)
		button("mode_control",Rect2(56,257,s.x*.162,62),"КОНТРОЛЬ",arena.selected_mode==0,18)
		button("mode_team",Rect2(56+s.x*.177,257,s.x*.163,62),"КОМАНДНЫЙ",arena.selected_mode==1,16)
		if arena.finished:
			var title: String="ПОБЕДА" if arena.score[0]>arena.score[1] else ("НИЧЬЯ" if arena.score[0]==arena.score[1] else "ПОРАЖЕНИЕ")
			label_at(title+"   "+str(arena.score[0])+" : "+str(arena.score[1]),Vector2(56,354),26)
			var acc:=roundi(100.0*float(arena.shots_hit)/maxf(1,arena.shots_fired))
			label_at("УСТРАНЕНИЯ %d   /   ВОЗРОЖДЕНИЯ %d   /   ТОЧНОСТЬ %d%%"%[arena.player_elims,arena.player_deaths,acc],Vector2(56,389),14,DIM)
		button("play",Rect2(56,s.y*.59,s.x*.34,65),"НАЧАТЬ МАТЧ",true,27)
		button("arsenal",Rect2(56,s.y*.70,s.x*.34,58),"ОРУЖЕЙНАЯ",false,23)
		button("settings",Rect2(56,s.y*.80,s.x*.34,58),"НАСТРОЙКИ",false,23)
		button("operative_next",Rect2(s.x-332,23,302,58),("РЕЙНДЖЕР" if arena.selected_operative==0 else "РАЗВЕДЧИК")+"   ↔",false,19)
		label_at(arena.WEAPON_NAMES[arena.selected_weapon],Vector2(s.x*.57,s.y-48),24)
		label_at("OFFLINE BUILD  /  v0.7.4",Vector2(56,s.y-28),15,DIM)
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
		label_at("ПОВЕРНИ МОДЕЛЬ ПАЛЬЦЕМ",Vector2(s.x*.58,s.y-54),17,DIM)
		var xx:=s.x*.57
		var yy:=s.y-174
		for stat in range(3):
			var names:=["МОЩНОСТЬ","ТЕМП","ЁМКОСТЬ"]
			var vals: Array[float]=[float(arena.DAMAGE[arena.selected_weapon])/65.0,clampf(.18/float(arena.CADENCE[arena.selected_weapon]),.15,1.0),float(arena.MAGAZINES[arena.selected_weapon])/40.0]
			label_at(names[stat],Vector2(xx,yy+20*stat),15,LIGHT)
			draw_rect(Rect2(xx+130,yy-11+20*stat,s.x*.20,7),Color(.03,.07,.09,.75))
			draw_rect(Rect2(xx+130,yy-11+20*stat,s.x*.20*vals[stat],7),BLUE)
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
		label_at("ИГРОВЫЕ ЭФФЕКТЫ",Vector2(50,566),18)
		button("volume_minus",Rect2(s.x*.28,538,48,42),"−",false,24)
		label_at("%d%%"%int(round(arena.audio_volume*100)),Vector2(s.x*.34,565),21)
		button("volume_plus",Rect2(s.x*.42,538,48,42),"+",false,24)
		label_at("ПОМОЩЬ ПРИЦЕЛА",Vector2(s.x*.52,566),18)
		button("assist",Rect2(s.x*.79,538,s.x*.15,42),"ВКЛ" if arena.aim_assist else "ВЫКЛ",arena.aim_assist,18)
		label_at("Изменения сохраняются на устройстве",Vector2(50,s.y-102),16,DIM)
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
	draw_circle(p+Vector2(0,2),r+1,Color(.012,.026,.037,.24))
	draw_circle(p,r,Color(.016,.039,.055,.34))
	draw_arc(p,r,0,TAU,48,c,1.65,true)
	draw_arc(p,r-5,PI*1.12,PI*1.76,18,Color(.87,.97,1,.11),1.2,true)
func _draw() -> void:
	if arena == null or arena.player == null:
		return
	var s := size
	var mid := s/2
	if not arena.active or arena.paused:
		render_menu()
		return
	menu_buttons.clear()
	# Original competitive HUD with an unobstructed view of the actual arena.
	var secs:=int(arena.remaining)
	var score_limit:=float(arena.HILL_LIMIT if arena.objective_mode else arena.SCORE_LIMIT)
	var strip:=Rect2(mid.x-237,10,474,46)
	card(strip,Color(.037,.067,.108,.72),16)
	card(Rect2(mid.x-66,10,132,46),Color(.022,.035,.060,.84),10)
	var blue_width:=69.0+66.0*clampf(float(arena.score[0])/score_limit,0,1)
	var orange_width:=69.0+66.0*clampf(float(arena.score[1])/score_limit,0,1)
	draw_colored_polygon(PackedVector2Array([Vector2(mid.x-72-blue_width,18),Vector2(mid.x-78,18),Vector2(mid.x-68,44),Vector2(mid.x-62-blue_width,44)]),Color("#24b6db"))
	draw_colored_polygon(PackedVector2Array([Vector2(mid.x+78,18),Vector2(mid.x+72+orange_width,18),Vector2(mid.x+62+orange_width,44),Vector2(mid.x+68,44)]),Color("#f08b3f"))
	central("%02d:%02d"%[secs/60,secs%60],43,30)
	label_at("%02d"%int(arena.score[0]),Vector2(mid.x-225,42),31)
	label_at("%02d"%int(arena.score[1]),Vector2(mid.x+188,42),31)
	# Compact pause button and location with measured, not fictitious, FPS.
	var pause_p:=Vector2(47,44)
	outline_ring(pause_p,32,Color(.85,.94,1,.55))
	for i in range(3):
		draw_line(pause_p+Vector2(-13,-9+i*9),pause_p+Vector2(13,-9+i*9),LIGHT,3,true)
	label_at("COPPER CROSSING",Vector2(89,31),17,LIGHT)
	label_at("4×4 • "+("КОНТРОЛЬ" if arena.objective_mode else "КОМАНДНЫЙ"),Vector2(89,52),12,DIM)
	if arena.show_fps: label_at("FPS —" if arena.fps<0 else "%d FPS"%int(arena.fps),Vector2(89,73),14,DIM if arena.fps<0 else (BLUE if arena.fps>=55 else ORANGE))
	if arena.benchmark_active:
		card(Rect2(20,88,215,32),BG,8)
		label_at("ТЕСТ FPS • %d С"%ceili(maxf(0,65.0-arena.benchmark_seconds)),Vector2(31,110),15,BLUE)
	if arena.objective_mode:
		var color:Color=arena.capture_color()
		var status: String="СПОРНАЯ ТОЧКА" if arena.capture_contested else ("УДЕРЖИВАЙТЕ" if arena.capture_owner==0 else "ЗАХВАТИТЕ")
		var point:=Vector2(mid.x,84)
		draw_circle(point,21,Color(.027,.051,.068,.62))
		draw_arc(point,21,0,TAU,36,Color(.78,.89,.93,.35),2,true)
		draw_arc(point,20,-PI*.5,-PI*.5+TAU*maxf(.08,absf(arena.capture_progress)),36,color,3.8,true)
		central("A",91,22,LIGHT)
		central(status,122,15,color)
		if arena.feed_time>0:
			central(arena.feed,mid.y-92,18,color)
	elif arena.feed_time>0:
		central(arena.feed,mid.y-92,18,LIGHT)
	var hp:=float(arena.player.get_meta("health",100))
	var armor:=float(arena.player.get_meta("armor",0))
	# Slim, independent health/armor tracks, sharing the target's bottom layout.
	var hpx:float=mid.x-235
	var hpy:float=s.y-57
	card(Rect2(hpx-15,hpy-30,310,64),Color(.018,.034,.045,.58),9)
	draw_rect(Rect2(hpx+1,hpy-23,7,23),LIGHT)
	draw_rect(Rect2(hpx-7,hpy-15,23,7),LIGHT)
	label_at(str(int(hp*10)),Vector2(hpx+25,hpy-3),26)
	var bar_x:=hpx+103
	card(Rect2(bar_x,hpy-22,176,12),Color(.06,.05,.04,.65),3)
	card(Rect2(bar_x,hpy-22,176*hp/100.0,12),Color("#f3d567") if hp>30 else ORANGE,3)
	var sp:=Vector2(hpx+4,hpy+12)
	draw_colored_polygon(PackedVector2Array([sp+Vector2(-11,-9),sp+Vector2(11,-9),sp+Vector2(9,7),sp+Vector2(0,13),sp+Vector2(-9,7)]),LIGHT)
	label_at(str(int(armor*10)),Vector2(hpx+25,hpy+24),24,Color("#f1cf6b"))
	card(Rect2(bar_x,hpy+10,176,10),Color(.06,.05,.04,.65),3)
	card(Rect2(bar_x,hpy+10,176*armor/arena.MAX_ARMOR,10),Color("#e2b64b"),3)
	# Ammunition in a narrow lower-right module, clear of the main view.
	var amx:float=mid.x+115
	card(Rect2(amx-15,s.y-75,190,47),Color(.018,.034,.045,.62),10)
	for i in range(3):
		var x:=amx+6+i*7
		draw_colored_polygon(PackedVector2Array([Vector2(x-2,s.y-57),Vector2(x+2,s.y-63),Vector2(x+5,s.y-57),Vector2(x+5,s.y-43),Vector2(x-2,s.y-43)]),LIGHT)
	label_at("%02d / %02d"%[arena.ammo,arena.reserve],Vector2(amx+32,s.y-42),32)
	label_at(arena.WEAPON_NAMES[arena.weapon_slot],Vector2(amx-2,s.y-82),12,DIM)
	var c:=mid
	var gap:=5.0 if arena.aim_down else 6.5
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_line(c+d*gap,c+d*(gap+11),LIGHT,2.1,true)
	draw_circle(c,1.25,LIGHT)
	if arena.aim_down and arena.weapon_slot==2:
		var scope_r:=s.y*.36
		draw_arc(mid,scope_r,0,TAU,80,Color(.025,.038,.052,.90),7,true)
		draw_arc(mid,scope_r-7,0,TAU,80,Color(.79,.92,.95,.40),1.5,true)
	var joy:Vector2=arena.move_origin if arena.move_id>=0 else Vector2(135,s.y-184)
	var knob:Vector2=joy+(arena.move_now-joy).limit_length(64) if arena.move_id>=0 else joy
	outline_ring(joy,83,Color(.85,.96,1,.48))
	for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var ortho:Vector2=axis.orthogonal()
		draw_colored_polygon(PackedVector2Array([joy+axis*71,joy+axis*58+ortho*7,joy+axis*58-ortho*7]),Color(.89,.97,1,.46))
	draw_circle(knob,29,Color(.86,.95,1,.45))
	draw_arc(knob,29,0,TAU,36,Color(.93,.99,1,.78),2,true)
	if arena.hit_number_time>0:
		central(str(arena.hit_number*10),mid.y-38-arena.hit_number_time*14,28,Color("#ffdd86"))
		for d in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
			draw_line(c+d*12,c+d*18,Color("#ffe4a0"),2,true)
	var med_p:=Vector2(s.x-100,150)
	outline_ring(med_p,40,Color(.88,.96,1,.60))
	var med_box:=Rect2(med_p-Vector2(18,18),Vector2(36,36))
	card(med_box,Color(.90,.95,.95,.90),7)
	draw_rect(Rect2(med_p-Vector2(4,13),Vector2(8,26)),Color("#28535e"))
	draw_rect(Rect2(med_p-Vector2(13,4),Vector2(26,8)),Color("#28535e"))
	label_at(str(arena.medkits),med_p+Vector2(-39,-38),23,LIGHT)
	if arena.med_cooldown>0:
		draw_arc(med_p,42,-PI/2,-PI/2+TAU*(1-arena.med_cooldown/5),40,Color("#f4cd67"),3,true)
	var aim_p:=Vector2(s.x-100,s.y-260)
	outline_ring(aim_p,43,BLUE if arena.aim_down else Color(.9,.96,1,.60))
	draw_arc(aim_p,19,0,TAU,32,LIGHT,2.8,true)
	for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(aim_p+axis*15,aim_p+axis*29,LIGHT,3,true)
	draw_circle(aim_p,2.5,LIGHT)
	var swap_p:=Vector2(s.x-230,s.y-245)
	outline_ring(swap_p,38,Color(.9,.96,1,.57))
	for i in [-1,1]:
		var dy:=float(i)*9.0
		draw_line(swap_p+Vector2(-18,dy),swap_p+Vector2(18,dy),LIGHT,3.1,true)
		var tip:=swap_p+Vector2(21*i,dy)
		draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-9*i,-6),tip+Vector2(-9*i,6)]),LIGHT)
	var shoot_p:=Vector2(s.x-100,s.y-100)
	outline_ring(shoot_p,58,BLUE if arena.trigger else Color(.9,.98,1,.65))
	# A generic fictional energy burst pictogram rather than a weapon silhouette.
	for i in range(3):
		var off:=Vector2(-11+i*12,-8+i*12)
		var d:=Vector2(1,-1).normalized()
		var q:=d.orthogonal()
		var p:=shoot_p+off
		draw_colored_polygon(PackedVector2Array([p+d*25,p-d*2+q*7,p-d*19+q*4,p-d*10-q*4,p-d*3-q*7]),LIGHT)
	var reload_p:=Vector2(s.x-230,s.y-85)
	outline_ring(reload_p,42,Color(.9,.96,1,.60))
	draw_arc(reload_p,18,.38,TAU-.4,32,LIGHT,3,true)
	draw_colored_polygon(PackedVector2Array([reload_p+Vector2(14,-16),reload_p+Vector2(27,-16),reload_p+Vector2(20,-4)]),LIGHT)
	if arena.reload_left>0:
		draw_arc(reload_p,43,-PI/2,-PI/2+TAU*(1.0-clampf(arena.reload_left/float(arena.RELOADS[arena.weapon_slot]),0,1)),40,BLUE,3,true)
		central("ПЕРЕЗАРЯДКА",mid.y+90,18)
	card(Rect2(s.x-168,16,144,38),Color(.025,.061,.084,.65),9)
	label_at("АВТО "+("ВКЛ" if arena.auto_fire else "ВЫКЛ"),Vector2(s.x-155,41),16,BLUE if arena.auto_fire else DIM)
	if arena.hit_flash>0:
		var strength:=clampf(arena.hit_flash/.29,0,1)
		draw_rect(Rect2(0,0,s.x,s.y),Color(.8,.08,.04,.08*strength))
		var angle:float=-PI*.5+arena.hit_direction
		draw_arc(mid,150,angle-.55,angle+.55,32,Color(.98,.16,.09,.8*strength),9,true)
	if arena.start_delay>0:
		card(Rect2(mid.x-218,mid.y-94,436,152),Color(.018,.035,.060,.80),19)
		central("МАТЧ НАЧНЁТСЯ ЧЕРЕЗ",mid.y-45,24,ORANGE)
		central(str(ceili(arena.start_delay)),mid.y+36,80,LIGHT)
	elif hp<=0:
		central("ВОЗВРАЩЕНИЕ В БОЙ",mid.y,36)
