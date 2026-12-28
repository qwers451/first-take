extends Control
## Painted at a virtual 1440 × 810. The hit list uses the same rectangles as drawing.
const BASE := Color("12161c")
const WELL := Color("1b2028")
const ITEM := Color("252c35")
const EDGE := Color("36404b")
const INK := Color("f5f0e5")
const MUTED := Color("adb5c2")
const DIM := Color("818b9b")
const GOLD := Color("ffcb70")
const RED := Color("ff856b")
const MINT := Color("5ee0cd")
const NAMES := ["Мечник","Страж","Стрелок"]
const VERBS := ["Удар мечом","Выстрел","Удар ножом","Бросить нож","Бросить кружку","Пнуть стул"]
const NOTES := ["Сближение и удар","Один патрон","Нож со стола","Нож со стола","Сбивает атаку","Задерживает цель"]
const MODES := ["Тики","Шкалы","Скрыто"]
const MARK := ["A","B","C"]
var controller
var pointer := Vector2(-1,-1)
var hits: Array = []
var regular := SystemFont.new()
var heavy := SystemFont.new()
var state: Dictionary
var chosen := -1

func _ready() -> void:
	for font in [regular,heavy]:
		font.font_names = PackedStringArray(["Segoe UI","Arial","DejaVu Sans"])
	heavy.font_weight = 700

func pick(at: Vector2) -> Array:
	for i in range(hits.size()-1,-1,-1):
		if hits[i][0].has_point(at):
			return hits[i][1]
	return []

func area(r: Rect2, op: String, n := 0) -> bool:
	hits.append([r,[op,n]])
	return r.has_point(pointer)

func label(x: float, y: float, s: String, sz := 16, col := INK, bold := false, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(heavy if bold else regular, Vector2(x,y),s,align,w,sz,col)

func center(r: Rect2, s: String, sz := 16, col := INK, bold := true) -> void:
	label(r.position.x,r.get_center().y+sz*0.34,s,sz,col,bold,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func panel(r: Rect2, fill: Color, border := Color.TRANSPARENT, radius := 6) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	if border.a>0:
		box.border_color = border
		box.set_border_width_all(1)
	draw_style_box(box,r)

func button(r: Rect2, title: String, op: String, n := 0, selected := false, size_px := 16) -> void:
	var hot := area(r,op,n)
	var fill := GOLD if selected else EDGE if hot else ITEM
	panel(r,fill,INK if selected and hot else GOLD if hot else Color.TRANSPARENT)
	center(r,title,size_px,BASE if selected else INK)

func line(a: Vector2, b: Vector2, color: Color, thickness := 2.0) -> void:
	draw_line(a,b,color,thickness,true)

func icon(id: int, p: Vector2, c: Color) -> void:
	# Hand-drawn weapon and distraction glyphs, centred at p.
	var paths: Array = []
	match id:
		0: paths = [[-6,3,7,-10,11,-11,10,-6,-3,6],[-9,0,0,9],[-5,5,-11,11]]
		1: paths = [[-12,-7,12,-7,12,-2,-2,-2,-5,9,-11,9,-8,-2,-12,-2,-12,-7],[4,-2,3,2,-3,2]]
		2,3: paths = [[-4,2,10,-11,9,-4,6,0,-1,5,-4,2,-11,9,-8,12,-1,5]]
		4: paths = [[-10,-7,4,-7,4,10,-10,10,-10,-7],[4,-4,10,-4,10,5,4,5],[-10,-2,4,-2]]
		5: paths = [[-9,-11,-9,11],[-4,-10,-4,-1],[-9,0,10,0,10,4,-9,4],[8,4,8,11],[-9,-10,-4,-10]]
	if id==3: paths.append_array([[-12,0,-5,-7],[-8,-7,-4,-11]])
	for path in paths:
		for i in range(2,path.size(),2):
			line(p+Vector2(path[i-2],path[i-1]),p+Vector2(path[i],path[i+1]),c)

func _draw() -> void:
	if controller == null or controller.frames.is_empty():
		return
	hits.clear()
	state = controller.displayed
	chosen = controller.action
	_field()
	_header()
	_panel()
	_plan()
	if controller.modal != "":
		_dialog()

func _header() -> void:
	draw_rect(Rect2(0,0,1440,72),BASE)
	for i in 3:
		line(Vector2(30+i*10,49),Vector2(42+i*10,23),GOLD,6)
	label(82,46,"FIRST TAKE",26,INK,true)
	label(266,44,"/     ТАВЕРНА",17,MUTED,true)
	var stage := "ИСПОЛНЕНИЕ" if controller.playing else "ИТОГ" if controller.ended else "ПЛАНИРОВАНИЕ"
	label(435,44,stage,15,MINT,true)
	label(737,43,"ВРЕМЯ",14,MUTED,true)
	for i in 3:
		button(Rect2(810+i*91,17,86,38),MODES[i],"mode",i,controller.mode==i,15)
	if not controller.playing:
		button(Rect2(1111,17,149,38),"Баланс   F2","tune",0,false,15)
	button(Rect2(1270,17,145,38),"Правила   F1","help",0,false,15)

func _field() -> void:
	var arena = controller.arena
	var active: int = controller.active()
	var watching: bool = controller.playing or controller.ended
	var focus: int = controller.plan[active].id if watching else controller.target
	var h: Vector2 = arena.project(state.hero,0.05)
	if not watching and controller.frame>0:
		var last: Vector2 = arena.project(controller.frames[0].hero,0.05)
		for f in range(1,controller.frame+1):
			var next: Vector2 = arena.project(controller.frames[f].hero,0.05)
			if next.distance_to(last)>2:
				line(last,next,Color(MINT,0.7),3)
				last=next
	_ring(h,MINT,35)
	var aim: Vector2 = arena.project(state.enemies[focus].pos,0.06)
	if state.outcome == "" and state.enemies[focus].alive:
		draw_dashed_line(h,aim,Color(GOLD,0.64),2,8)
	if watching:
		var cmd: Dictionary = controller.plan[active]
		var span: Dictionary = controller.spans[active]
		var remaining: int = span.end-controller.frame
		if remaining <= 2 and state.outcome!="loss":
			line(arena.project(state.hero,1.1),arena.project(state.enemies[focus].pos,1.1),MINT if cmd.key in ["chair","mug"] else GOLD,4)
	if state.outcome=="loss":
		line(arena.project(state.enemies[state.killer].pos,1.2),h,RED,4)
	var hero_tag := "ГЕРОЙ" if watching or controller.frame==0 else "ПРОЕКЦИЯ"
	var tag := Rect2(clampf(h.x-56,6,911),clampf(h.y+27,76,595),112,28)
	panel(tag,Color("112924"),MINT)
	center(tag,hero_tag,13,MINT)
	var forecast: Dictionary = {}
	if not watching and controller.mode!=2 and state.outcome=="":
		var trial: Array = controller.sim.step(state,controller.Rules.ACTIONS[chosen],focus)
		if not trial.is_empty(): forecast = trial.back()
	var used: Array[Rect2] = []
	for i in 3:
		var e: Dictionary = state.enemies[i]
		if not e.alive: continue
		var feet: Vector2 = arena.project(e.pos,0.04)
		var head: Vector2 = arena.project(e.pos,1.9)
		var active_target: bool = i==focus
		var accent := GOLD if active_target else RED
		_ring(feet,accent,40 if active_target else 32)
		if not watching:
			area(Rect2(head.x-42,head.y-8,84,feet.y-head.y+34),"target",i)
		var r := Rect2(clampf(head.x-96,7,829),clampf(head.y-66,82,550),192,53)
		if r.end.y > head.y-6:
			r.position.x = head.x+55 if head.x<515 else head.x-247
			r.position.y = maxf(84,feet.y-83)
			line(r.get_center(),Vector2(head.x,head.y+15),Color(accent,0.65),1.5)
		for other in used:
			if r.intersects(other.grow(3)):
				r.position.y = other.end.y+4
		used.append(r)
		var hot := not watching and area(r,"target",i)
		panel(r,Color("14181ff2"),GOLD if hot or active_target else EDGE)
		var x := r.position.x
		var y := r.position.y
		panel(Rect2(x+8,y+7,27,27),accent)
		center(Rect2(x+8,y+7,27,27),MARK[i],16,BASE)
		label(x+43,y+26,e.phase,16,INK,true)
		var tint := MINT if e.stun>0 else RED
		if controller.mode==0:
			label(x+135,y+26,str(e.stun if e.stun>0 else e.left)+" т.",15,tint,true,49,HORIZONTAL_ALIGNMENT_RIGHT)
		if controller.mode!=2:
			var width := 174.0
			var bar := Rect2(x+9,y+40,width,5)
			draw_rect(bar,EDGE)
			draw_rect(Rect2(bar.position,Vector2(_progress(e)*width,5)),tint)
			if not forecast.is_empty():
				var after: Dictionary = forecast.enemies[i]
				if after.alive:
					var pos := bar.position + Vector2(_progress(after)*width,0)
					line(pos-Vector2(0,2),pos+Vector2(0,7),MINT if after.stun>0 else GOLD,3)
	if not watching and controller.frame==0:
		panel(Rect2(20,590,339,30),Color("0d1117dd"))
		center(Rect2(20,590,339,30),"ПКМ   Поворот     •     Колесо   Масштаб",14,MUTED)
	button(Rect2(886,590,125,30),"Сброс камеры","reset_camera",0,false,13)

func _progress(e: Dictionary) -> float:
	if e.stun>0:
		return clampf(e.stun/float(maxi(controller.sim.settings.mug_stun,controller.sim.settings.chair_stun)),0,1)
	return clampf(1-float(e.left)/maxi(1,e.total),0,1)

func _ring(p: Vector2, col: Color, radius: float) -> void:
	draw_set_transform(p,0,Vector2(1,0.77))
	draw_arc(Vector2.ZERO,radius,0,TAU,48,Color(col,0.22),8,true)
	draw_arc(Vector2.ZERO,radius,0,TAU,48,col,2,true)
	draw_set_transform(Vector2.ZERO)

func _action_rect(i: int) -> Rect2:
	return Rect2(1053,215+i*63+(39 if i>=4 else 0),364,57)

func _panel() -> void:
	var c = controller
	draw_rect(Rect2(1030,72,410,738),BASE)
	line(Vector2(1030,72),Vector2(1030,810),EDGE,1)
	var watching: bool = c.playing or c.ended
	var finished: bool = state.outcome!=""
	if watching or finished:
		_summary()
	else:
		label(1054,111,"ВЫБЕРИТЕ ЦЕЛЬ" if not c.editing() else "ИЗМЕНИТЬ ШАГ  %02d"%(c.cursor+1),17,INK,true)
		label(1346,111,"←   →",19,GOLD,true)
		for i in 3:
			var r := Rect2(1053+i*124,128,116,39)
			if state.enemies[i].alive:
				button(r,MARK[i]+"  "+NAMES[i],"target",i,i==c.target,15)
			else:
				panel(r,WELL)
				center(r,MARK[i]+"   ×",15,DIM)
		label(1054,201,"УСТРАНЕНИЕ",14,MUTED,true)
		label(1054,492,"ОТВЛЕЧЕНИЕ",14,MINT,true)
		if c.mode==0: label(1360,201,"Тики",14,MUTED,true)
		for i in 6:
			var r := _action_rect(i)
			var key: String = c.Rules.ACTIONS[i]
			var why: String = c.sim.reason(state,key,c.target)
			var locked := why!=""
			var tone := DIM if locked else GOLD if i<4 else MINT
			var hot := not locked and area(r,"action",i)
			panel(r,ITEM if hot or i==chosen else WELL, tone if i==chosen else Color.TRANSPARENT)
			var p := r.position
			icon(i,p+Vector2(29,28),tone)
			label(p.x+58,p.y+23,VERBS[i],17,DIM if locked else INK,true)
			label(p.x+58,p.y+44,why if locked else NOTES[i],14,DIM if locked else MUTED)
			if not locked:
				var ticks: int = c.sim.duration(state,key,c.target)
				if c.mode==0:
					label(p.x+257,p.y+35,str(ticks)+" т.",16,tone,true,56,HORIZONTAL_ALIGNMENT_RIGHT)
				elif c.mode==1:
					draw_rect(Rect2(p.x+244,p.y+26,70,6),EDGE)
					draw_rect(Rect2(p.x+244,p.y+26,70.0*minf(1,ticks/22.0),6),tone)
			center(Rect2(p.x+324,p.y+13,32,31),str(i+1),16,tone)
		var hint := "Shift + выбор добавит шаг перед текущим" if c.editing() else "Выберите действие, чтобы добавить шаг"
		label(1055,662,hint,15,MUTED)
	if c.conflict>=0:
		label(1053,704,"Шаг %d   ·   "%(c.conflict+1)+c.spans[c.conflict].error,16,RED,true)
	elif not watching and not finished:
		label(1053,704,"Патроны   %d/1      Нож   %d/1      Кружка   %d/1"%[int(state.shot),int(state.knife),int(state.mug)],15,INK,true)
	var play_rect := Rect2(1053,729,364,57)
	if c.plan.is_empty() or c.conflict>=0:
		panel(play_rect,ITEM)
		center(play_rect,"Разыграть план    /    Space",17,DIM)
	else:
		var title := "Разыграть план"
		if c.ended: title = "Повторить"
		if c.playing: title = "Продолжить" if c.paused else "Пауза"
		button(play_rect,title+"    /    Space","play",0,true,18)

func _summary() -> void:
	var c = controller
	var result: String = state.outcome
	var name_text := "План выполнен" if c.ended else "Ход боя"
	var sub := "Остались противники" if c.ended else "Симуляция идёт"
	var tone := GOLD
	if result != "" and not c.ended:
		name_text = "План составлен"
		sub = "Разыграйте схватку или измените шаг."
	elif result=="loss":
		name_text = "План сорван"
		tone = RED
		sub = "Шаг %d  ·  "%(c.active()+1)+state.cause
	elif result=="win":
		name_text = "Победа"
		tone = MINT
		sub = "Все три противника устранены."
	elif c.paused:
		sub = "Пауза"
	label(1054,135,name_text,30,tone,true)
	label(1054,172,sub,17)
	for i in 3:
		var e: Dictionary = state.enemies[i]
		var y := 212+i*59
		panel(Rect2(1053,y,364,49),WELL)
		label(1068,y+30,MARK[i]+"   "+NAMES[i],17,INK,true)
		label(1200,y+30,e.phase,16,RED if e.alive else DIM,true,200,HORIZONTAL_ALIGNMENT_RIGHT)
	if c.playing:
		var cmd: Dictionary = c.plan[c.active()]
		label(1054,446,"ШАГ  %02d   /   %02d"%[c.active()+1,c.plan.size()],15,GOLD,true)
		label(1054,488,VERBS[c.Rules.ACTIONS.find(cmd.key)]+"   →   "+MARK[cmd.id],22)
		button(Rect2(1053,550,360,47),"На один тик вперёд    /    .","tick")
	else:
		label(1054,445,"Выберите карточку в плане, чтобы",17,MUTED)
		label(1054,473,"изменить цель или действие.",17,MUTED)
	if c.playing or c.ended:
		button(Rect2(1053,625,364,54),"К планированию    /    Esc","back")
	else:
		button(Rect2(1053,625,364,54),"Изменить последний шаг","edit",c.plan.size()-1)

func _plan() -> void:
	var c = controller
	draw_rect(Rect2(0,636,1030,174),BASE)
	line(Vector2(0,636),Vector2(1030,636),EDGE,1)
	label(27,677,"ПЛАН СХВАТКИ",18,INK,true)
	if c.mode==0: label(208,677,"%d т."%state.tick,17,GOLD,true)
	var editable: bool = c.editing() and not c.playing and not c.ended
	if editable:
		button(Rect2(301,648,43,38),"←","move",-1)
		button(Rect2(350,648,43,38),"→","move",1)
		button(Rect2(400,648,106,38),"Удалить","remove",0,false,15)
		button(Rect2(514,648,124,38),"К концу","back",0,false,15)
	elif c.plan.size()>0 and not c.playing and not c.ended:
		button(Rect2(482,648,156,38),"Отменить шаг","remove",0,false,15)
	button(Rect2(654,648,165,38),"Скорость    ×"+str(c.SPEEDS[c.speed]),"speed",0,false,15)
	button(Rect2(830,648,179,38),"Новый план    R","clear",0,false,15)
	var start := clampi(c.active()-2,0,maxi(0,c.plan.size()-5))
	for column in 5:
		var i := start+column
		var r := Rect2(24+column*198,700,190,88)
		var p := r.position
		if i >= c.plan.size():
			panel(r,Color("181d24"),EDGE)
			if i==c.plan.size() and state.outcome=="":
				center(r,"+   Шаг %02d"%(i+1),16,MUTED)
			else:
				center(r,"%02d"%(i+1),16,EDGE)
			continue
		var cmd: Dictionary = c.plan[i]
		var id: int = c.Rules.ACTIONS.find(cmd.key)
		var hot: bool = not c.playing and area(r,"edit",i)
		var tone := MINT if id>=4 else GOLD
		if c.spans[i].error!="" or (c.ended and state.outcome=="loss" and c.active()==i):
			tone = RED
		var active: bool = c.active()==i
		panel(r,ITEM if hot or active else WELL,INK if hot else tone if active or tone==RED else EDGE)
		label(p.x+14,p.y+26,"%02d"%(i+1),15,tone,true)
		label(p.x+49,p.y+26,MARK[cmd.id]+"   "+NAMES[cmd.id],15,MUTED)
		label(p.x+14,p.y+61,VERBS[id],17,tone,true)
		if active and (c.playing or c.ended):
			var span: Dictionary = c.spans[i]
			draw_rect(Rect2(p.x+4,p.y+81,182.0*(c.frame-span.start)/maxi(1,span.end-span.start),3),tone)

func _dialog() -> void:
	var c = controller
	hits.clear()
	draw_rect(Rect2(0,0,1440,810),Color("060911cc"))
	panel(Rect2(353,48,734,713),BASE,EDGE,12)
	button(Rect2(943,75,115,40),"Закрыть","close")
	if c.modal=="help":
		label(393,112,"Как играть",30,GOLD,true)
		var lines := [
			"Устраните троих и останьтесь в живых. Одного удара достаточно.",
			"Выберите цель на поле или стрелками ← →. Добавляйте действия",
			"кликом, клавишами 1–6 или ↑ ↓ и Enter. Space запускает план.",
			"Бирюзовая фигура показывает позицию после выбранных шагов.",
			"Меч сам сближает с целью. Нож можно взять рядом со столом.",
			"Бросок кружки и пинок стула сбивают атаку и оглушают цель.",
			"После гибели стрелка страж ускоряется. Врагам ходить по очереди",
			"не нужно. Если вы ударите цель одновременно, ваш удар первый.",
			"Красная шкала заполняется до атаки, бирюзовая — время оглушения.",
			"Метку прогноза видно при выборе действия. T меняет режим времени.",
			"Выберите карточку шага для замены. Shift + действие вставит шаг.",
			"Shift + ← → меняет порядок. Backspace удаляет шаг, Esc — к плану.",
			"Пауза — Space. На паузе точка продвигает бой на один тик.",
		]
		for i in lines.size(): label(393,171+i*42,lines[i],17,INK)
	else:
		label(393,112,"Баланс схватки",29,GOLD,true)
		label(393,145,"Время в тиках (0,1 с). Настройки действуют до выхода.",17,MUTED)
		var titles := VERBS + ["Замах врага","Прицел стрелка","Оглушение кружкой","Оглушение стулом",
			"Скорость героя, см/тик","Скорость мечника, см/тик","Скорость стража, см/тик","Рывок стража, см/тик"]
		for i in titles.size():
			var y := 158+36*i
			var key: String = c.Rules.DEFAULTS.keys()[i]
			label(395,y+23,titles[i],17)
			button(Rect2(849,y,46,32),"−","adjust",-(i+1))
			center(Rect2(895,y,90,32),str(c.sim.settings[key]),17,GOLD)
			button(Rect2(985,y,46,32),"+","adjust",i+1)
		button(Rect2(395,672,636,52),"Вернуть исходные значения","defaults")
