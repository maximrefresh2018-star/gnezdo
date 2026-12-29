extends Control
var arena: Node3D
const LIGHT := Color("#edf8fc")
const DIM := Color("#b7c8ce")
const BLUE := Color("#24bfd7")
const ORANGE := Color("#f78642")
const BG := Color(0.03,0.09,0.13,0.90)
func _process(_delta: float) -> void:
	queue_redraw()
func label_at(t: String,p: Vector2,px:int=24,col:Color=LIGHT) -> void:
	draw_string(ThemeDB.fallback_font,p,t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
func central(t:String,y:float,px:int,col:Color=LIGHT) -> void:
	var w := ThemeDB.fallback_font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	label_at(t,Vector2((size.x-w)/2,y),px,col)
func _draw() -> void:
	if arena == null or arena.player == null:
		return
	var s := size
	var mid := s/2
	draw_rect(Rect2(mid.x-170,16,340,50),BG)
	label_at(str(arena.score[0]),Vector2(mid.x-142,51),30,BLUE)
	label_at(str(arena.score[1]),Vector2(mid.x+100,51),30,ORANGE)
	var secs := int(arena.remaining)
	central("%02d:%02d" % [secs/60,secs%60],50,30)
	label_at("ARENA  /  HARBOR SHIFT",Vector2(24,39),18,DIM)
	label_at("3 V 3   •   AI MATCH",Vector2(24,64),16,DIM)
	draw_rect(Rect2(24, s.y-70, 258,46),BG)
	var hp := float(arena.player.get_meta("health",100))
	label_at("HP  %03d" % int(hp),Vector2(36,s.y-43),20)
	draw_rect(Rect2(36,s.y-36,224,6),Color("#243e49"))
	draw_rect(Rect2(36,s.y-36,224*hp/100.0,6),BLUE)
	draw_rect(Rect2(s.x-300, s.y-190,276,51),BG)
	label_at("CHARGE    %02d / 20" % arena.ammo,Vector2(s.x-286,s.y-158),24)
	var c := mid
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_line(c+d*5,c+d*16,LIGHT,2)
	draw_circle(c,1.4,LIGHT)
	var joy: Vector2 = arena.move_origin if arena.move_id>=0 else Vector2(135,s.y-184)
	var knob: Vector2 = joy+(arena.move_now-joy).limit_length(64) if arena.move_id>=0 else joy
	draw_circle(joy,76,Color(0.03,0.09,0.13,0.38))
	draw_arc(joy,76,0,TAU,48,Color(1,1,1,0.33),2)
	draw_circle(knob,33,Color(0.89,0.94,0.96,0.48))
	var shoot_p := Vector2(s.x-100,s.y-100)
	draw_circle(shoot_p,58,Color(0.08,0.16,0.2,0.69))
	draw_arc(shoot_p,58,0,TAU,48,Color(0.9,0.96,1,0.66),3)
	label_at("FIRE",shoot_p+Vector2(-28,7),23)
	var reload_p := Vector2(s.x-230,s.y-85)
	draw_circle(reload_p,44,Color(0.08,0.16,0.2,0.69))
	draw_arc(reload_p,44,0,TAU,40,Color(0.9,0.96,1,0.6),2)
	label_at("R",reload_p+Vector2(-9,9),24)
	draw_rect(Rect2(s.x-174,16,150,44),BG)
	label_at("AUTO "+("ON" if arena.auto_fire else "OFF"),Vector2(s.x-160,44),18,BLUE if arena.auto_fire else DIM)
	if arena.reload_left>0:
		central("RECHARGING",mid.y+100,24)
	if arena.hit_flash > 0:
		draw_rect(Rect2(0,0,s.x,s.y),Color(0.8,0.1,0.07,0.15))
	if hp<=0 and arena.active:
		central("RESPAWNING ...",mid.y,36)
	if not arena.active:
		draw_rect(Rect2(Vector2.ZERO,s),Color(0.025,0.065,0.085,0.84))
		central("ARENA",mid.y-72,76)
		central("HARBOR SHIFT",mid.y-24,28,BLUE)
		var title := "OFFLINE  /  TEAM MATCH"
		if arena.finished:
			title = "VICTORY" if arena.score[0]>arena.score[1] else ("DRAW" if arena.score[0]==arena.score[1] else "DEFEAT")
		central(title,mid.y+35,32)
		draw_rect(Rect2(mid.x-158,mid.y+72,316,61),Color("#116b82"))
		central("PLAY AGAIN" if arena.finished else "START MATCH",mid.y+113,25)
		central("Touch to start • Desktop: WASD, mouse, R",mid.y+177,18,DIM)
		central("TECHNICAL PROTOTYPE  /  v0.1",s.y-40,16,DIM)
