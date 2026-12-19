class_name StageAtmosphere
extends Node2D
## Локальный свет над панорамой, за бойцами. Рисуем только видимую часть улицы.
## Координаты источников заданы в пикселях готовых панорам 2160×720.

const PANEL_WIDTH := 2160.0
const SEARCHLIGHT := Color("#93dfff")
const AMBER := Color("#ff963b")
const SHACK_LIGHTS: Array[Vector2] = [Vector2(715, 134), Vector2(898, 150), Vector2(1063, 126), Vector2(1328, 193)]
const PIER_LIGHTS: Array[Vector2] = [Vector2(1295, 176), Vector2(1480, 177)]

var level_id: String
var _light := GradientTexture2D.new()
var _time: float = 0.0


func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.66), Color(1, 1, 1, 0.17), Color(1, 1, 1, 0)])
	_light.gradient = gradient
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1, 0.5)
	_light.width = 128
	_light.height = 128
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var view: Rect2 = StreetCamera.get_visible_world_rect(get_viewport())
	var first: int = floori((view.position.x - 480.0) / PANEL_WIDTH)
	var last: int = floori((view.end.x + 480.0) / PANEL_WIDTH)
	for index in range(first, last + 1):
		draw_set_transform(Vector2(index * PANEL_WIDTH, 0.0))
		var second: bool = index % 2 != 0
		match level_id:
			"cellblock":
				_cellblock()
			"yard":
				_yard(second)
			"everglades":
				_bayou(second)
			"ocean_drive":
				_neon(second)
			"port":
				_harbor(second)
	draw_set_transform(Vector2.ZERO)
	_motes(view)


func _glow(at: Vector2, radius: Vector2, color: Color, intensity: float) -> void:
	draw_texture_rect(_light, Rect2(at - radius, radius * 2.0), false, Color(color, intensity))


func _cellblock() -> void:
	var red := Color("#ff2410")
	for x: float in [569.0, 1468.0]:
		var pulse: float = 0.5 + 0.5 * sin(_time * 4.0 + x * 0.004)
		_glow(Vector2(x, 93), Vector2(188, 136), red, 0.09 + pulse * 0.42)
		_glow(Vector2(x, 93), Vector2(322, 9), red, pulse * 0.44)
		_glow(Vector2(x, 486), Vector2(85, 140), red, pulse * 0.26)
	for x: float in [292.0, 1060.0, 1881.0]:
		_glow(Vector2(x, 110), Vector2(213, 97), Color.CYAN, 0.13 + 0.04 * sin(x + _time * 3.1))


func _yard(second: bool) -> void:
	if second:
		var flash: float = 0.5 + 0.5 * sin(_time * 5.0)
		_glow(Vector2(1678, 301), Vector2(152, 95), Color("#0a65ff"), flash * 0.85)
		_glow(Vector2(1720, 301), Vector2(150, 90), Color("#ff183e"), (1.0 - flash) * 0.8)
		_beam(Vector2(1746, 99), -210.0)
	else:
		# Лицевые линии замыкают разметку на обоих краях площадки.
		for x: float in [2.5, PANEL_WIDTH - 2.5]:
			draw_line(Vector2(x, 420), Vector2(x, 720), Color(0.83, 0.89, 1.0, 0.24), 5.0, true)
		_beam(Vector2(166, 127), 205.0)
		_beam(Vector2(1190, 96), -230.0)


func _beam(source: Vector2, sweep: float) -> void:
	var end := Vector2(source.x + sweep * (1.0 + sin(_time * 0.83 + source.x)), 494)
	var spread := Vector2(136, 0)
	draw_polygon(PackedVector2Array([source, end - spread, end + spread]),
			PackedColorArray([Color(SEARCHLIGHT, 0.3), Color(SEARCHLIGHT, 0.04), Color(SEARCHLIGHT, 0.04)]))
	_glow(end, Vector2(184, 46), SEARCHLIGHT, 0.21)
	_glow(source, Vector2(58, 44), SEARCHLIGHT, 0.55)


func _bayou(second: bool) -> void:
	var lamps: Array[Vector2] = PIER_LIGHTS if second else SHACK_LIGHTS
	for point in lamps:
		_glow(point, Vector2(62, 83), AMBER, 0.31 + 0.12 * sin(_time * 2.3 + point.x))


func _neon(second: bool) -> void:
	var pink := Color("#ff197b")
	var cyan := Color("#00f6ef")
	var pulse: float = 0.24 + 0.1 * sin(_time * 2.3)
	var x: float = 1080.0 if second else 1222.0
	_glow(Vector2(x, 240), Vector2(388, 99), cyan, pulse)
	_glow(Vector2(x, 477), Vector2(108, 169), cyan, pulse * 0.52)
	for light_x: float in [385.0, 1850.0]:
		_glow(Vector2(light_x, 160), Vector2(350, 224), pink, 0.42 - pulse)
		_glow(Vector2(light_x, 489), Vector2(126, 197), pink, 0.37 - pulse)


func _harbor(second: bool) -> void:
	var sun := Vector2(886, 249) if second else Vector2(957, 262)
	_glow(sun, Vector2(296, 256), AMBER, 0.28)
	_glow(sun, Vector2(535, 19), AMBER, 0.11)
	for i in 12:
		var point := Vector2(487 + i * 20, 324 + (i * 47) % 44)
		_glow(point, Vector2(29, 3), Color("#ffca7c"), 0.36 * (1.0 + sin(_time * 3.9 + i * 18.0)))


## Пылинки движутся медленнее камеры. На болотах вместо них светлячки.
func _motes(view: Rect2) -> void:
	var swamp: bool = level_id == "everglades"
	var span: float = view.size.x + 100.0
	for i in (40 if swamp else 22):
		var phase: float = _time * (0.64 + (i % 7) * 0.12) + i * 12.1
		var x: float = fposmod(i * 337.0 + _time * 10.0 - view.position.x * 0.64, span)
		var y: float = 121 + (i * 113) % 280
		var pos := Vector2(view.position.x + x - 50 + sin(phase) * 15, y + cos(phase) * 22)
		var color: Color = Color("#dfff55") if swamp else Color("#fff4bf")
		var strength: float = 0.5 + 0.5 * sin(phase * 1.4)
		if swamp:
			_glow(pos, Vector2(11, 11), color, strength * 0.5)
		draw_circle(pos, 1.7 if swamp else 1.1, Color(color, strength * 0.65), true, -1, true)
