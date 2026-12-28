extends SceneTree
## Integration smoke test of the actual main scene and input bindings.

var game
var failures := 0

func _initialize() -> void:
	call_deferred("_start")

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event,true)

func _start() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	if not _exercise():
		failures += 1
	print("Planner failures: ", failures)
	quit(1 if failures else 0)

func _exercise() -> bool:
	_check(game.mode==1 and game.plan.is_empty(),"Initial visual mode")
	press(KEY_3)
	_check(game.plan.is_empty(),"Knife unavailable at start")
	press(KEY_LEFT)
	press(KEY_5)
	press(KEY_RIGHT)
	press(KEY_1)
	var projection: Dictionary = game.current()
	_check(projection.tick==10 and not projection.enemies[0].alive,"Position after two steps")
	_check(game.arena.ghost.visible and game.arena.hero.position.z==projection.hero.y,"Ghost and projected hero")
	_check(game.arena.sentries[1].position.x==projection.enemies[1].pos.x,"Enemy position")
	press(KEY_RIGHT)
	press(KEY_2)
	press(KEY_1)
	var victory: Dictionary = game.current()
	_check(victory.outcome=="win","Complete plan")
	for i in 3:
		press(KEY_T)
		_check(game.mode==(i+2)%3 and game.current()==victory,"Mode is cosmetic")
		press(KEY_SPACE)
		press(KEY_SPACE)
		press(KEY_PERIOD)
		_check(game.paused and game.frame==1,"Single-step playback")
		press(KEY_SPACE)
		game._process(20)
		_check(game.ended and game.current()==victory,"Replay matches projection")
	game.dispatch("edit",0)
	game.dispatch("target",0)
	game.dispatch("action",1)
	_check(game.plan.size()==4 and game.conflict==1,"Keep invalid dependent steps")
	press(KEY_SPACE)
	_check(not game.playing,"Block invalid plan")
	game.dispatch("edit",0)
	game.dispatch("target",2)
	game.dispatch("action",4)
	_check(game.conflict==-1 and game.current()==victory,"Recover by changing one step")
	game.dispatch("edit",1)
	game.dispatch("move",-1)
	_check(game.plan[0].key=="sword" and game.plan.size()==4,"Move step")
	game.dispatch("remove")
	_check(game.plan.size()==3,"Delete step")
	press(KEY_R)
	press(KEY_1)
	press(KEY_RIGHT)
	press(KEY_2)
	press(KEY_SPACE)
	game._process(10)
	_check(game.ended and game.current().killer==2,"Defeat by shooter")
	press(KEY_ESCAPE)
	_check(game.cursor==1 and game.plan.size()==2 and game.current().tick==8,"Back to failed step")
	game.dispatch("edit",0)
	game.dispatch("target",2)
	game.assign(4,true)
	_check(game.plan.size()==3 and game.current().outcome=="","Insert distraction")
	game.dispatch("action",0)
	_check(game.current()==victory,"Corrected plan wins")
	game.dispatch("clear")
	game.dispatch("adjust",1)
	_check(game.sim.settings.sword==7,"Adjust sword duration")
	var baseline: int = game.sim.duration(game.current(),"sword",2)
	game.dispatch("adjust",11)
	_check(game.sim.settings.speed==51,"Adjust hero speed")
	game.sim.settings.speed = 15
	_check(game.sim.duration(game.current(),"sword",2)>baseline,"Travel time depends on speed")
	game.dispatch("defaults")
	_check(game.sim.settings.sword==6,"Reset parameters")
	press(KEY_LEFT)
	press(KEY_2)
	press(KEY_1)
	game.dispatch("edit",1)
	var heading: float = game.arena.hero.rotation.y
	_check(game.arena.pistol.visible,"Preview preserves last weapon")
	press(KEY_SPACE)
	for tick in 8:
		press(KEY_PERIOD)
	_check(game.frame==8 and game.arena.pistol.visible,"Weapon at shot boundary")
	_check(is_equal_approx(game.arena.hero.rotation.y,heading),"Pose matches replay")
	return true
