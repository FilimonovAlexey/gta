class_name StageWeather
extends Node2D
## Два плана дождя рисуем одним узлом. Свет освещает фон и бойцов, но не HUD.

const WET := preload("res://assets/shaders/wet_street.gdshader")
var _stage: String
var _clock: float
var _rain: bool
var _wet: ColorRect
var _lamps: Array[PointLight2D] = []
var _impact: PointLight2D
var _arena_x: float


func setup(level: LevelData, back: Node2D) -> void:
	_stage = level.level_id
	_arena_x = level.get_arena_x()
	_rain = _stage in ["yard", "ocean_drive"]
	if _rain:
		_wet = ColorRect.new()
		_wet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wet.size = Vector2(1280, 300)
		var mat := ShaderMaterial.new()
		mat.shader = WET
		mat.set_shader_parameter("strength", 0.58 if _stage == "ocean_drive" else 0.26)
		_wet.material = mat
		back.add_child(_wet)
	var gradient := GradientTexture2D.new()
	gradient.width = 128
	gradient.height = 128
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.5, 0.5)
	gradient.fill_to = Vector2(1, 0.5)
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color.TRANSPARENT])
	gradient.gradient.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	for i in 3:
		var lamp := PointLight2D.new()
		lamp.texture = gradient
		lamp.texture_scale = 4.7 if i < 2 else 2.85
		lamp.energy = 0
		add_child(lamp)
		_lamps.append(lamp)
	_impact = _lamps.pop_back()
	_impact.color = Color("#ffac55")
	Events.hit_landed.connect(_on_hit)


func _on_hit(_source: Actor, target: Actor, move: AttackData, blocked: bool) -> void:
	if not blocked and (move.knockdown or move.name == "club"):
		_impact.global_position = target.hurtbox.get_global_rect().get_center()
		_impact.energy = 1.12


func _process(delta: float) -> void:
	_clock += delta
	var view := StreetCamera.get_visible_world_rect(get_viewport())
	var left: float = view.get_center().x - 640
	_impact.energy = move_toward(_impact.energy, 0, delta * 7.3)
	if _wet != null:
		_wet.position = Vector2(left, 420)
		var mat := _wet.material as ShaderMaterial
		mat.set_shader_parameter("clock", _clock)
		mat.set_shader_parameter("scroll", left)
		queue_redraw()
	for i in _lamps.size():
		var lamp := _lamps[i]
		var pulse: float = 0.5 + 0.5 * sin(3.7 * _clock + i * PI)
		var side: float = 1 if i else -1
		var anchor: float = _arena_x + side * 290 if _arena_x - left < 990 else left + 640 + side * 390
		match _stage:
			"cellblock":
				lamp.color = Color("#ff362b")
				lamp.position = Vector2(_arena_x + side * 147, 185) if _arena_x - left < 990 else Vector2(anchor, 286)
				lamp.energy = 0.48 * pulse
			"ocean_drive":
				lamp.color = Color("#20ccff") if i else Color("#ff1685")
				lamp.position = Vector2(anchor + 155 * sin(_clock * 0.78 + i), 397)
				lamp.energy = 0.32 + 0.26 * pulse
			"yard":
				lamp.color = Color("#97d7ff")
				lamp.position = Vector2(anchor + 236 * cos(_clock * 0.79 + i), 328)
				lamp.energy = 0.24 + 0.09 * pulse
			_:
				lamp.color = Color("#ffa243") if _stage == "port" else Color("#ff7862")
				lamp.position = Vector2(anchor, 297 + pulse * 28)
				lamp.energy = 0.23 * pulse


func _draw() -> void:
	if not _rain:
		return
	var left := StreetCamera.get_visible_world_rect(get_viewport()).position.x
	var tint := Color("#a4defb") if _stage == "yard" else Color("#eabafe")
	for i in (213 if _stage == "yard" else 138):
		var near: bool = i % 4 == 0
		var speed: float = 1160 if near else 716
		var y: float = fposmod(i * 349.0 + _clock * speed, 780.0) - 30
		var shift: float = _clock * speed * 0.19 + left * (1.1 if near else 0.84)
		var x: float = left + fposmod(i * 87.1 - shift, 1340.0) - 30.0
		var drop := Vector2(x, y)
		draw_line(drop, drop + Vector2(-0.19, 1) * (34 if near else 18),
				Color(tint, 0.31 if near else 0.19), 1.6 if near else 1.0, true)
	for i in 32:
		var age: float = fposmod(_clock * 2 + i * 0.713, 1)
		var pos := Vector2(left + fposmod(i * 319.7 - left, 1280), 454 + (i * 87) % 258)
		draw_set_transform(pos, 0, Vector2(1, 0.28))
		draw_arc(Vector2.ZERO, 2 + 14 * age, 0, TAU, 12, Color(tint, 0.49 * (1 - age)), 2.3, true)
