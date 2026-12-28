extends Node3D
## Planner and transport. All three views consume the same simulation result.
const Rules = preload("res://combat/simulation.gd")
const SPEEDS := [0.5, 1.0, 2.0]
@onready var arena = $Tavern
@onready var hud = $HUD

var sim := Rules.new()
var plan: Array = []
var frames: Array = []
var spans: Array = []
var cursor := 0
var frame := 0
var target := 0
var action := 0
var mode := 1
var speed := 0
var playing := false
var paused := false
var ended := false
var elapsed := 0.0
var modal := ""
var conflict := -1
var displayed: Dictionary

func _ready() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(1440,810)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	arena.build(Rules.TABLE,Rules.CHAIR,sim.initial().hero)
	hud.controller = self
	rebuild()

func current() -> Dictionary:
	return frames[frame]

func editing() -> bool:
	return cursor < plan.size()

func active() -> int:
	if playing or ended:
		return _frame_step()
	return cursor

func _frame_step() -> int:
	# A boundary belongs to the finishing attack, even while editing the next one.
	for i in spans.size():
		if frame <= spans[i].end:
			return i
	return -1

func rebuild() -> void:
	playing = false
	ended = false
	paused = false
	cursor = clampi(cursor,0,plan.size())
	frames = [sim.initial()]
	spans.clear()
	conflict = -1
	for i in plan.size():
		var cmd: Dictionary = plan[i]
		var start := frames.size()-1
		var why := sim.reason(frames.back(),cmd.key,cmd.id)
		if conflict >= 0:
			why = "Проверьте предыдущий шаг"
		elif why != "":
			conflict = i
		else:
			frames.append_array(sim.step(frames.back(),cmd.key,cmd.id))
		spans.append({"start":start,"end":frames.size()-1,"error":why})
	if conflict >= 0 and cursor > conflict:
		cursor = conflict
	frame = spans[cursor].start if editing() else frames.size()-1
	if editing():
		target = plan[cursor].id
		action = Rules.ACTIONS.find(plan[cursor].key)
	if not current().enemies[target].alive:
		cycle_target(1)
	if sim.reason(current(),Rules.ACTIONS[action],target) != "":
		action = 0
	refresh()

func cycle_target(dir: int) -> void:
	for i in 3:
		target = posmod(target+dir,3)
		if current().enemies[target].alive:
			break

func refresh() -> void:
	var i := _frame_step() if frame > 0 or playing else -1
	var aim := target
	var motion := 0.0
	if i >= 0:
		aim = plan[i].id
		motion = sin(PI*(frame-spans[i].start)/maxf(1,spans[i].end-spans[i].start))
	displayed = current()
	if playing and not paused and frame+1 < frames.size():
		# Only blend transforms. Outcomes and readiness always come from a whole tick.
		var alpha := clampf(elapsed*10,0,1)
		displayed = current().duplicate(true)
		displayed.hero = displayed.hero.lerp(frames[frame+1].hero,alpha)
		for j in 3:
			var e: Dictionary = displayed.enemies[j]
			e.pos = e.pos.lerp(frames[frame+1].enemies[j].pos,alpha)
	var weapon: String = plan[i].key if i>=0 else Rules.ACTIONS[action]
	arena.show_state(displayed,aim,not playing and not ended,motion,weapon)
	hud.queue_redraw()

func assign(index: int, insert := false) -> void:
	var key: String = Rules.ACTIONS[index]
	if sim.reason(current(),key,target) != "":
		return
	var cmd := {"key":key,"id":target}
	if editing() and not insert:
		plan[cursor] = cmd
	else:
		plan.insert(cursor,cmd)
	cursor = plan.size()
	action = 0
	rebuild()

func launch() -> void:
	if plan.is_empty() or conflict >= 0:
		return
	playing = true
	ended = false
	paused = false
	elapsed = 0
	frame = 0
	refresh()

func _process(dt: float) -> void:
	if not playing or paused or modal != "":
		return
	elapsed += dt*SPEEDS[speed]
	while elapsed >= 0.1 and playing:
		elapsed -= 0.1
		advance()
	if playing:
		refresh()

func advance() -> void:
	frame = mini(frame+1,frames.size()-1)
	if frame == frames.size()-1:
		playing = false
		ended = true
		paused = false
	refresh()

func dispatch(op: String, n := 0) -> void:
	match op:
		"close": modal = ""
		"help","tune": modal = op
		"mode": mode = n
		"speed": speed = (speed+1)%SPEEDS.size()
		"reset_camera":
			arena.yaw = -0.10
			arena.zoom = 11.1
			arena.orbit(0,0)
		"play":
			if playing: paused = not paused
			else: launch()
		"tick":
			if playing:
				paused = true
				elapsed = 0.0
				advance()
		"edit":
			cursor = n
			rebuild()
		"back":
			cursor = plan.size()
			if ended and current().outcome == "loss":
				cursor = active()
			rebuild()
		"clear":
			plan.clear()
			cursor = 0
			target = 0
			action = 0
			rebuild()
		"defaults":
			sim.settings = Rules.DEFAULTS.duplicate()
			rebuild()
		"adjust":
			var k: String = Rules.DEFAULTS.keys()[absi(n)-1]
			var velocity := k in ["speed","advance","pursuit","rush"]
			sim.settings[k] = clampi(sim.settings[k]+signi(n),5 if velocity else 1,90 if velocity else 40)
			rebuild()
		_:
			if playing or ended:
				return
			match op:
				"target":
					if current().enemies[n].alive: target = n
				"cycle": cycle_target(n)
				"action": assign(n,Input.is_key_pressed(KEY_SHIFT))
				"select": action = posmod(action+n,Rules.ACTIONS.size())
				"remove":
					if not plan.is_empty():
						plan.remove_at(mini(cursor,plan.size()-1))
						cursor = plan.size()
						rebuild()
				"move":
					var dest := cursor+n
					if editing() and dest>=0 and dest<plan.size():
						var cmd = plan.pop_at(cursor)
						plan.insert(dest,cmd)
						cursor = dest
						rebuild()
	refresh()

func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if event is InputEventMouseMotion:
		hud.pointer = event.position
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT and modal == "":
			arena.orbit(-event.relative.x*0.006,0)
		elif modal=="" and not playing and not ended:
			var hover = hud.pick(event.position)
			if not hover.is_empty() and hover[0]=="action":
				if action != hover[1]:
					action = hover[1]
					refresh()
		hud.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		hud.pointer = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hit = hud.pick(event.position)
			if not hit.is_empty():
				dispatch(hit[0],hit[1])
		elif modal == "" and event.position.x < 1030:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP: arena.orbit(0,-0.45)
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: arena.orbit(0,0.45)
		hud.queue_redraw()
	elif event is InputEventKey and event.pressed and not event.echo:
		if modal != "":
			if event.keycode in [KEY_ESCAPE,KEY_F1,KEY_F2]: dispatch("close")
			return
		match event.keycode:
			KEY_F1: dispatch("help")
			KEY_F2:
				if not playing: dispatch("tune")
			KEY_T: dispatch("mode",(mode+1)%3)
			KEY_R: dispatch("clear")
			KEY_SPACE: dispatch("play")
			KEY_ESCAPE: dispatch("back")
			KEY_PERIOD: dispatch("tick")
			KEY_TAB:
				if not playing and plan.size()>0: dispatch("edit",(cursor+1)%(plan.size()+1))
			KEY_BACKSPACE, KEY_DELETE: dispatch("remove")
			KEY_LEFT: dispatch("move" if event.shift_pressed else "cycle",-1)
			KEY_RIGHT: dispatch("move" if event.shift_pressed else "cycle",1)
			KEY_UP: dispatch("select",-1)
			KEY_DOWN: dispatch("select",1)
			KEY_ENTER, KEY_KP_ENTER: dispatch("action",action)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: dispatch("action",event.keycode-KEY_1)
