extends SceneTree

const Simulation = preload("res://combat/simulation.gd")
var sim := Simulation.new()
var failures := 0


func _initialize() -> void:
	# A script error inside a test also counts as failure (no true return).
	for test in [_openings, _wins, _resources, _frames, _timing, _stacked_stun, _fallen_pose, _clearance]:
		if not test.call():
			failures += 1
	if failures == 0:
		print("All combat tests passed")
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _plan(actions: Array) -> Dictionary:
	var state := sim.initial()
	for pair in actions:
		var frames := sim.step(state, pair[0], pair[1])
		if frames.is_empty():
			_check(false, "Unexpected illegal action %s" % str(pair))
			break
		state = frames.back()
	return state


func _openings() -> bool:
	var shot := _plan([["sword", 0], ["shot", 2]])
	_check(shot.outcome == "loss" and shot.killer == 2 and shot.tick == 12, "C shoots first")
	_check(not shot.cause.is_empty() and shot.enemies[2].alive, "C interrupts the shot")
	_check(sim.step(shot, "sword", 1).is_empty(), "Loss ends playback")
	var cut := _plan([["shot", 2], ["sword", 0]])
	_check(cut.outcome == "loss" and cut.killer == 0 and cut.tick == 13, "A strikes first")
	return true


func _wins() -> bool:
	var first := _plan([["mug", 2], ["sword", 0], ["shot", 2], ["sword", 1]])
	_check(first.outcome == "win" and first.killer == -1, "Interrupt the shooter")
	_check(first.knife and first.chair, "Unused props remain available")
	var second := _plan([["mug", 0], ["shot", 2], ["sword", 0], ["throw", 1]])
	_check(second.outcome == "win" and not second.knife, "Stun A and finish B with knife")
	return true


func _resources() -> bool:
	var start := sim.initial()
	for pair in [["stab", 0], ["throw", 1], ["invalid", 0], ["shot", -1], ["shot", 3]]:
		_check(not sim.reason(start, pair[0], pair[1]).is_empty(), "Explain unavailable actions")
		_check(sim.step(start, pair[0], pair[1]).is_empty(), "Reject unavailable actions")
	var table := _plan([["sword", 0]])
	_check(not sim.reason(table, "chair", 1).is_empty(), "Out of chair range")
	_check(not sim.reason(table, "sword", 0).is_empty(), "Cannot attack a corpse")
	table = _plan([["mug", 2], ["sword", 0]])
	_check(not sim.reason(table, "mug", 1).is_empty(), "Mug is spent")
	for action in ["stab", "throw"]:
		var hit: Dictionary = sim.step(table, action, 1).back()
		_check(not hit.enemies[1].alive and not hit.knife, "Knife kills once")
		_check(not sim.reason(hit, "stab", 2).is_empty(), "Cannot reuse knife in melee")
		_check(not sim.reason(hit, "throw", 2).is_empty(), "Cannot throw knife again")
	var chair := _plan([["chair", 2]])
	_check(chair.enemies[2].stun == 10 and not chair.chair, "Chair delays target")
	_check(not sim.reason(chair, "chair", 0).is_empty(), "Chair is spent")
	var gun := _plan([["shot", 2]])
	_check(not sim.reason(gun, "shot", 0).is_empty(), "One bullet")
	return true


func _frames() -> bool:
	var start := sim.initial()
	var before := start.duplicate(true)
	var frames := sim.step(start, "sword", 0)
	_check(start == before and frames == sim.step(start, "sword", 0), "Deterministic preview")
	_check(frames.size() == 8 and sim.duration(start, "sword", 0) == 8, "Two closing ticks")
	var first: Dictionary = frames.front()
	_check(first.tick == 1 and first.enemies[0].alive, "First frame remains independent")
	_check(is_equal_approx(first.hero.distance_to(start.hero), 0.5), "Hero speed")
	_check(first.enemies[0].pos != start.enemies[0].pos, "A closes simultaneously")
	_check(first.enemies[1].pos != start.enemies[1].pos, "B closes simultaneously")
	_check(first.enemies[2].pos == start.enemies[2].pos, "Shooter stationary")
	var calm := sim.step(start, "shot", 0)
	var rush := sim.step(start, "shot", 2)
	_check(rush.back().enemies[1].left < calm.back().enemies[1].left, "B rushes after C dies")
	return true


func _timing() -> bool:
	var stunned := _plan([["mug", 2]])
	var shooter: Dictionary = stunned.enemies[2]
	_check(shooter.stun == 15 and shooter.left == 12, "Mug resets aim")
	var hit: Dictionary = sim.step(stunned, "sword", 0).back()
	_check(hit.enemies[2].stun == 8 and hit.enemies[2].left == 12, "Aim frozen while stunned")
	var tuned := Simulation.new()
	tuned.settings.aim = 8
	var tie: Dictionary = tuned.step(tuned.initial(), "shot", 2).back()
	_check(tie.outcome == "" and not tie.enemies[2].alive, "Hero wins ties against target")
	var other: Dictionary = tuned.step(tuned.initial(), "shot", 0).back()
	_check(other.killer == 2 and not other.enemies[0].alive, "Other foes still strike on ties")
	_check(sim.initial().enemies[2].left == 12, "Settings are per simulation")
	return true


func _stacked_stun() -> bool:
	var stacked := _plan([["mug", 0], ["chair", 0]])
	var foe: Dictionary = stacked.enemies[0]
	_check(foe.stun == 21 and foe.stun_total == 21, "Chair adds to remaining mug stun")
	var next: Dictionary = sim.step(stacked, "shot", 2).front().enemies[0]
	_check(next.stun == 20 and next.stun_total == 21, "Stacked stun drains from the first tick")
	return true


func _fallen_pose() -> bool:
	var shot := _plan([["shot", 2]])
	var moved: Dictionary = sim.step(shot, "sword", 1).front()
	_check(moved.hero != shot.hero, "Hero moved after the shot")
	_check(moved.enemies[2].fall_target == shot.hero, "Fallen shooter faces the hero's impact position")
	return true


func _clearance() -> bool:
	var table := Rect2(Simulation.TABLE - Vector2(0.82, 0.54), Vector2(1.64, 1.08))
	for frame in sim.step(sim.initial(), "sword", 1):
		var a: Vector2 = frame.enemies[0].pos
		_check(frame.hero.distance_to(a) > 0.65, "Opening charge to B should pass clear of A")
		_check(not table.grow(0.3).has_point(a), "A should clear the table")
	var setup := _plan([["shot", 2], ["mug", 0], ["chair", 0]])
	var charge := sim.step(setup, "sword", 1)
	var nearest := INF
	for frame in charge:
		nearest = minf(nearest, frame.hero.distance_to(frame.enemies[0].pos))
	_check(nearest > 0.65, "Delayed charge to B passes too close to A (%.2f m)" % nearest)
	var finish: Dictionary = sim.step(charge.back(), "sword", 0).back()
	_check(finish.outcome == "win", "Delayed charge should allow finishing A")
	return true
