extends Node3D
## Presentation only. Battle coordinates are metres on the XZ plane.

@onready var camera: Camera3D = $Camera3D
var yaw := -0.10
var zoom := 11.1
var sentries: Array[Node3D] = []
var hero: Node3D
var ghost: Node3D
var chair: Node3D
var knife: Node3D
var mug: Node3D
var materials := {}
var blade: Node3D
var pistol: Node3D
var poses := {}

func point(p: Vector2, height := 0.0) -> Vector3:
	return Vector3(p.x, height, p.y)

func project(p: Vector2, height := 0.0) -> Vector2:
	return camera.unproject_position(point(p, height))

func orbit(turn: float, delta_size: float) -> void:
	yaw += turn
	zoom = clampf(zoom + delta_size, 8.2, 13.5)
	camera.rotation = Vector3(-0.88, yaw, 0)
	camera.size = zoom
	# Keep the arena centred in the unobstructed part of the window.
	camera.position = camera.basis * Vector3(205, -6, 0) * zoom / 810.0 + camera.basis.z * 18.0

func group(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at
	return n

func shape(parent: Node3D, mesh: Mesh, pos: Vector3, color: String) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		if mat.albedo_color.a < 1:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if color == "ffda84":
			mat.emission_enabled = true
			mat.emission = Color("ffae42")
			mat.emission_energy_multiplier = 2.5
		materials[color] = mat
	obj.material_override = materials[color]
	obj.mesh = mesh
	parent.add_child(obj)
	obj.position = pos
	return obj

func box(parent: Node3D, at: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return shape(parent, mesh, at, color)

func drum(parent: Node3D, at: Vector3, radius: float, height: float, color: String, taper := 1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * taper
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	return shape(parent, mesh, at, color)

func build(table_pos: Vector2, chair_pos: Vector2, start: Vector2) -> void:
	orbit(0, 0)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101317")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cedafa")
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.53
	env.ssao_enabled = true
	env.ssao_intensity = 3.2
	env.ssao_radius = 0.65
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53,-38,0)
	sun.shadow_enabled = true
	sun.light_energy = 0.95
	sun.light_color = Color("fff0d6")
	add_child(sun)
	_room()
	_props(table_pos, chair_pos, start)
	hero = _fighter(-1)
	ghost = _fighter(-2)
	ghost.position = point(start)
	for i in 3:
		sentries.append(_fighter(i))

func _room() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	box(self, Vector3(0,-0.23,0), Vector3(13.4,0.3,10.6), "211b20")
	for i in 26:
		var x := -6.5
		while x < 6.48:
			var width := minf(6.5 - x, rng.randf_range(2.4,4.3))
			if 6.5 - x - width < 0.5:
				width = 6.5 - x
			var wood: String = ["594135","62483b","6a4e40","523e36"][rng.randi_range(0,3)]
			box(self, Vector3(x+width/2,-0.05,i*0.4-5),Vector3(width-0.012,0.1,0.388),wood)
			x += width
	# Inlaid training area and woven carpet.
	box(self, Vector3(0,0.008,0),Vector3(7.7,0.015,6.45),"503137")
	for s in [-1,1]:
		for offset in [0.0,0.12]:
			box(self, Vector3((3.72-offset)*s,0.02,0),Vector3(0.026,0.006,6.20-2*offset),"b58654")
			box(self, Vector3(0,0.02,(3.1-offset)*s),Vector3(7.45-2*offset,0.006,0.026),"b58654")
		for i in 33:
			box(self, Vector3((3.87)*s,0.012,i*0.19-3),Vector3(0.105,0.01,0.052),"b28b60")
	for r in [1.32,1.42,1.60]:
		var ring := TorusMesh.new()
		ring.inner_radius = r-0.013
		ring.outer_radius = r+0.013
		ring.rings = 12
		shape(self, ring, Vector3(0,0.021,0),"89533e")
	for i in 8:
		var spoke := group(self,Vector3.ZERO)
		spoke.rotation.y = PI*i/4
		box(spoke,Vector3(0,0.024,0.93),Vector3(0.12,0.008,0.12),"9d6747").rotation.y = PI/4
	for side in 4:
		var wall := group(self, Vector3.ZERO)
		wall.rotation.y = PI/2*side
		var length := 12 if side%2==0 else 10
		var depth := -4.85 if side%2==0 else -6.05
		for i in length:
			for j in 4:
				box(wall,Vector3(i-length*0.5+0.35+(j%2)*0.28,0.21+j*0.42,depth), Vector3(0.985,0.409,0.38),"403c3d" if (i+j)%3 else "484342")
		for i in 5:
			box(wall,Vector3((i-2)*length*0.24,1,depth+0.2),Vector3(0.32,2.1,0.42),"382825")
		box(wall,Vector3(0,1.76,depth),Vector3(length+0.3,0.24,0.57),"4c3426")
	for s in [-1,1]:
		for z in [-3.75,3.55]:
			var barrel := group(self,Vector3(s*5,0,z))
			drum(barrel,Vector3(0,0.53,0),0.49,1.06,"71452b")
			for h in [0.19,0.88,1.04]:
				drum(barrel,Vector3(0,h,0),0.505,0.07,"352d29")
			_lamp(barrel,Vector3(0,1.12,0))
		_lamp(self,Vector3(s*5.45,0.02,0.2))

func _lamp(parent: Node3D, pos: Vector3) -> void:
	drum(parent,pos+Vector3.UP*0.15,0.16,0.3,"ffda84")
	for h in [0.02,0.31]:
		drum(parent,pos+Vector3.UP*h,0.22,0.09,"322920")
	var lamp := OmniLight3D.new()
	parent.add_child(lamp)
	lamp.position = pos+Vector3.UP*0.51
	lamp.light_color = Color("ff9c46")
	lamp.light_energy = 3.7
	lamp.omni_range = 4.5

func _props(table_pos: Vector2, chair_pos: Vector2, start: Vector2) -> void:
	var table := group(self,point(table_pos))
	chair = group(self,point(chair_pos))
	for x in [-1,1]:
		for z in [-1,1]:
			box(table,Vector3(x*0.64,0.36,z*0.36),Vector3(0.13,0.72,0.13),"4f3022")
			box(chair,Vector3(x*0.24,0.26,z*0.24),Vector3(0.09,0.52,0.09),"735031")
	for i in 4:
		box(table,Vector3(0,0.78,i*0.27-0.405),Vector3(1.63,0.16,0.26),"aa7143" if i%2 else "94562e")
	_lamp(table,Vector3(-0.58,0.86,-0.24))
	knife = group(table, Vector3(0.21,0.91,0.08))
	knife.rotation.y = -0.47
	box(knife,Vector3.ZERO,Vector3(0.51,0.055,0.13),"e0efff")
	box(knife,Vector3(0.4,0,0),Vector3(0.29,0.08,0.085),"36241a")
	box(chair,Vector3(0,0.51,0), Vector3(0.68,0.12,0.68),"ad7442")
	for x in [-0.24,0.24]:
		box(chair,Vector3(x,0.86,0.26),Vector3(0.09,0.75,0.1),"916036")
	box(chair,Vector3(0,1.14,0.26),Vector3(0.64,0.23,0.1),"b5753a")
	chair.rotation.y = -0.45
	mug = group(self,point(start+Vector2(-0.68,0.1)))
	drum(mug,Vector3.UP*0.17,0.14,0.30,"deb77f")
	drum(mug,Vector3.UP*0.327,0.11,0.02,"623526")
	box(mug,Vector3(-0.16,0.18,0),Vector3(0.12,0.15,0.065),"deb77f")

func _fighter(id: int) -> Node3D:
	var root := group(self,Vector3.ZERO)
	var body := group(root,Vector3.ZERO)
	var cloth := "219d95" if id < 0 else ("c25738" if id != 2 else "9b3b48")
	if id == -2:
		drum(body,Vector3(0,0.97,0),0.29,0.68,"61ecdc36",1.14)
		drum(body,Vector3(0,1.61,0),0.22,0.45,"61ecdc36")
		for s in [-1,1]:
			box(body,Vector3(s*0.15,0.33,0),Vector3(0.20,0.61,0.21),"61ecdc36")
			box(body,Vector3(s*0.35,1.05,0),Vector3(0.16,0.48,0.21),"61ecdc36")
		return root
	drum(root,Vector3.ZERO,0.45,0.005,"120c1759")
	for s in [-1,1]:
		box(body,Vector3(0.145*s,0.34,0.072*s),Vector3(0.21,0.6,0.24),"242127")
		box(body,Vector3(0.145*s,0.12,0.072*s-0.045),Vector3(0.24,0.22,0.34),"3e2e28")
	drum(body,Vector3.UP*0.68,0.37,0.42,cloth,0.76)
	drum(body,Vector3.UP*1.03,0.27,0.52,"39434d",1.24)
	drum(body,Vector3.UP*0.85,0.31,0.10,"27212a")
	box(body,Vector3(0,1,0.27),Vector3(0.52,0.96,0.1),cloth).rotation.x = -0.21
	drum(body,Vector3.UP*1.33,0.345,0.15,cloth,0.94)
	drum(body,Vector3.UP*1.58,0.235,0.37,"c59974")
	if id == 2:
		drum(body,Vector3.UP*1.74,0.33,0.41,cloth,0.22)
		box(body,Vector3(0,1.48,0.12),Vector3(0.48,0.45,0.33),cloth)
	elif id < 0:
		drum(body,Vector3.UP*1.76,0.264,0.21,"251e24",0.77)
		drum(body,Vector3(0,1.91,0.15),0.109,0.17,"261e26")
		drum(body,Vector3.UP*1.66,0.27,0.07,"35d9c0")
	else:
		drum(body,Vector3.UP*1.69,0.284,0.38,"94a2aa",0.75)
		drum(body,Vector3.UP*1.59,0.302,0.075,"282334")
		box(body, Vector3(0,1.88,0.055),Vector3(0.095,0.18,0.43),cloth)
	var arms := group(body,Vector3(0,1.25,0))
	poses[root] = arms
	for s in [-1,1]:
		drum(arms,Vector3(0.355*s,-0.05,0),0.164,0.235,"b3c3c4",0.74)
		box(arms,Vector3(0.36*s,-0.21,-0.19),Vector3(0.165,0.19,0.54),cloth).rotation.x = -0.4
		box(arms,Vector3(0.36*s,-0.24,-0.44),Vector3(0.17,0.18,0.2),"352b2a")
	if id == 2:
		box(arms, Vector3(0,-0.22,-0.58), Vector3(0.105,0.12,0.92),"714b33")
		box(arms, Vector3(0,-0.22,-0.8), Vector3(0.96,0.09,0.095),"ba8950")
		box(arms, Vector3(0,-0.15,-0.75), Vector3(0.04,0.04,0.9),"bcc5ba")
	else:
		var sword := group(arms,Vector3(-0.37,-0.22,-0.45))
		sword.rotation.x = -0.91
		box(sword,Vector3(0,0.12,0),Vector3(0.4,0.08,0.105),"e6ad58")
		box(sword,Vector3(0,0.65,0),Vector3(0.116,1,0.065),"d9e8ef")
		if id == -1:
			blade = sword
			pistol = group(arms,Vector3(-0.37,-0.22,-0.45))
			box(pistol,Vector3(0,0.08,-0.15),Vector3(0.14,0.16,0.58),"20242d")
			box(pistol,Vector3(0,0.08,-0.39),Vector3(0.15,0.17,0.08),"e3b65b")
		if id == 1:
			box(arms, Vector3(0.42,-0.22,-0.55), Vector3(0.49,0.69,0.11),"92623e")
			box(arms, Vector3(0.42,-0.22,-0.62), Vector3(0.09,0.63,0.04),"b99969")
	return root

func _pose(actor: Node3D, pos: Vector2, dest: Vector2, down: bool, lean: float, swing: float) -> void:
	actor.position = point(pos,0.033)
	var dir := pos - dest
	if dir.length_squared() > 0.0001:
		actor.rotation.y = atan2(dir.x,dir.y)
	var body := actor.get_child(0) as Node3D
	body.rotation.z = PI/2 if down else 0.0
	body.position.y = 0.40 if down else 0.0
	body.rotation.x = lean
	var arms: Node3D = poses[actor]
	arms.rotation.x = swing

func show_state(state: Dictionary, target: int, preview: bool, motion: float, weapon: String) -> void:
	ghost.visible = preview and state.hero.distance_to(Vector2(ghost.position.x,ghost.position.z)) > 0.35
	blade.visible = weapon in ["sword","stab","throw"]
	blade.scale.y = 1.0 if weapon == "sword" else 0.5
	pistol.visible = weapon == "shot"
	var swing := 0.45 if pistol.visible else -0.7*motion
	_pose(hero,state.hero,state.enemies[target].pos,state.outcome=="loss", -0.13*motion, swing)
	for i in 3:
		var e: Dictionary = state.enemies[i]
		var lean := -0.42 if e.stun > 0 else (-0.17 if e.phase.begins_with("Сближ") else 0.0)
		var raise_arm: float = -0.65 if e.stun>0 else 0.32 if i==2 else 1.1*(1.0-float(e.left)/e.total)
		_pose(sentries[i], e.pos, state.hero if e.alive else e.fall_target, not e.alive, lean, raise_arm)
	chair.visible = state.chair
	knife.visible = state.knife
	mug.visible = state.mug
