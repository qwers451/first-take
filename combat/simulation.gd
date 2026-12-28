extends RefCounted

# Distances in metres on the XZ plane. Each tick lasts 0.1 seconds.
const ACTIONS = ["sword", "shot", "stab", "throw", "mug", "chair"]
const TABLE = Vector2(-1.95, 1.85)
const CHAIR = Vector2(1.4, 2.25)
const DEFAULTS = {
	"sword": 6, "shot": 8, "stab": 4, "throw": 7, "mug": 3, "chair": 4,
	"windup": 7, "aim": 12, "mug_stun": 15, "chair_stun": 10,
	"speed": 50, "advance": 20, "pursuit": 18, "rush": 30, # cm per tick
}
const HERO_REACH = 1.25
const ENEMY_REACH = 1.15
const SHOOTER = 2
const EPSILON = 0.00001

var settings: Dictionary = DEFAULTS.duplicate()


func initial() -> Dictionary:
	var state := {
		"tick": 0, "hero": Vector2(0, 2.4), "enemies": [],
		"shot": true, "knife": true, "mug": true, "chair": true,
		"outcome": "", "cause": "", "killer": -1,
	}
	for pos in [Vector2(-0.18, 0.075), Vector2(-4.1, -2.35), Vector2(3.3, -2.6)]:
		state.enemies.append({
			"pos": pos, "alive": true, "stun": 0, "stun_total": 0, "left": 0, "total": 0,
			"phase": "", "windup": settings.aim if state.enemies.size() == SHOOTER else settings.windup,
		})
	_update_threats(state)
	return state


func reason(state: Dictionary, action: String, target: int) -> String:
	if state.outcome != "":
		return "Бой окончен"
	if target < 0 or target >= state.enemies.size():
		return "Выберите цель"
	if not state.enemies[target].alive:
		return "Цель устранена"
	match action:
		"stab", "throw":
			if not state.knife:
				return "Нож уже использован"
			if state.hero.distance_to(TABLE) > 1.95:
				return "Подойдите к столу"
		"chair":
			if not state.chair:
				return "Стул уже использован"
			if state.hero.distance_to(CHAIR) > 1.6:
				return "Стул далеко"
		"mug":
			if not state.mug:
				return "Кружка разбита"
		"shot":
			if not state.shot:
				return "Нет патронов"
		"sword":
			pass
		_:
			return "Неизвестное действие"
	return ""


func _speed(state: Dictionary, index: int) -> float:
	if index == 0:
		return settings.advance * 0.01
	if index == 1:
		return settings.pursuit * 0.01 if state.enemies[SHOOTER].alive else settings.rush * 0.01
	return 0.0


func duration(state: Dictionary, action: String, target: int) -> int:
	if reason(state, action, target) != "":
		return 0
	var ticks: int = settings[action]
	if action == "sword" or action == "stab":
		# Include the target's own approach, but only after its stun expires.
		var foe: Dictionary = state.enemies[target]
		var gap: float = state.hero.distance_to(foe.pos) - HERO_REACH
		var closing := 0
		while gap > EPSILON:
			gap -= settings.speed * 0.01
			if closing >= foe.stun:
				gap -= _speed(state, target)
			closing += 1
		ticks += closing
	return ticks


func step(state: Dictionary, action: String, target: int) -> Array:
	var ticks := duration(state, action, target)
	var frames := []
	for i in range(ticks):
		state = state.duplicate(true)
		state.tick += 1
		if i == 0 and action != "sword":
			state["knife" if action in ["stab", "throw"] else action] = false
		if i < ticks - settings[action]:
			var pos: Vector2 = state.enemies[target].pos
			var gap: float = state.hero.distance_to(pos) - HERO_REACH
			state.hero = state.hero.move_toward(pos, minf(settings.speed * 0.01, gap))
		_advance_enemies(state)
		# Resolve hero impact first. Another foe can still kill on the same tick.
		if i == ticks - 1:
			_impact(state, action, target)
		_update_threats(state)
		frames.append(state)
		if state.outcome != "":
			break
	return frames


func _advance_enemies(state: Dictionary) -> void:
	for index in state.enemies.size():
		var foe: Dictionary = state.enemies[index]
		if not foe.alive:
			continue
		if foe.stun > 0:
			foe.stun -= 1
			continue
		var gap: float = foe.pos.distance_to(state.hero) - ENEMY_REACH
		if index != SHOOTER and gap > EPSILON:
			foe.pos = foe.pos.move_toward(state.hero, minf(gap, _speed(state, index)))
			foe.windup = settings.windup
		else:
			foe.windup -= 1


func _impact(state: Dictionary, action: String, index: int) -> void:
	var foe: Dictionary = state.enemies[index]
	if action in ["mug", "chair"]:
		foe.stun += settings[action + "_stun"]
		foe.stun_total = foe.stun
		foe.windup = settings.aim if index == SHOOTER else settings.windup
	else:
		foe.alive = false
		foe.fall_target = state.hero
		foe.stun = 0


func _update_threats(state: Dictionary) -> void:
	var survivors := 0
	for index in state.enemies.size():
		var foe: Dictionary = state.enemies[index]
		if not foe.alive:
			foe.left = 0
			foe.phase = "Устранён"
			continue
		survivors += 1
		var approach := 0
		if index != SHOOTER:
			var gap: float = foe.pos.distance_to(state.hero) - ENEMY_REACH
			approach = maxi(0, ceili((gap - EPSILON) / _speed(state, index)))
		foe.left = approach + foe.windup
		foe.total = maxi(foe.total, foe.left)
		foe.phase = "Прицел" if index == SHOOTER else "Замах"
		if approach > 0:
			foe.phase = "Рывок" if index == 1 and not state.enemies[SHOOTER].alive else "Сближение"
		if foe.stun > 0:
			foe.phase = "Оглушён"
		elif foe.left == 0 and state.outcome == "":
			state.outcome = "loss"
			state.killer = index
			state.cause = ["Удар бойца A", "Удар бойца B", "Выстрел стрелка C"][index]
	if survivors == 0:
		state.outcome = "win"
