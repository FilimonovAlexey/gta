class_name StageLife
extends Node2D
## За игровой полосой. Всё движется в координатах панорамы и не участвует в бою.

const VEHICLES: Texture2D = preload("res://assets/sprites/city/transit.png")
const PEOPLE: Texture2D = preload("res://assets/sprites/city/bystanders.png")
const GUARDS: SpriteFrames = preload("res://assets/sprites/patrol/patrol.tres")
const CAR := Rect2(28, 193, 709, 216)
const CRUISER := Rect2(789, 146, 724, 263)
const BOAT := Rect2(23, 677, 721, 210)
const HELI := Rect2(799, 645, 718, 265)
const PANEL := 2160.0
const DARK := Color("#081020")
const TRACKS: Array[float] = [202.0, 546.0, 898.0, 1246.0]

var stage: String
var _time: float = 0.0
var _view: Rect2
var _opened: Dictionary[int, float] = {}
var _cleared: int = 0
var _garage: Texture2D
var _next_pass: Dictionary[int, float] = {}


func _ready() -> void:
	if stage == "yard":
		_garage = load("res://assets/backgrounds/yard/main_b.png") as Texture2D
	Events.segment_cleared.connect(_on_clear)


func _on_clear(index: int) -> void:
	_cleared = index + 1


func _process(delta: float) -> void:
	_time += delta
	_view = StreetCamera.get_visible_world_rect(get_viewport())
	if stage == "cellblock":
		_unlock(722, _time > 0.65)
		_unlock(1622, _cleared >= 1)
		_unlock(7202, _cleared >= 4)
	elif stage == "yard":
		_unlock(3247, _cleared >= 1)
		_unlock(7567, _cleared >= 4)
	elif stage == "ocean_drive":
		for i in 5:
			if absf(_car_x(i) - _view.get_center().x) < 405 and _time >= _next_pass.get(i, 0.0):
				_next_pass[i] = _time + 7.0
				Sound.effect(&"pass", -5)
	queue_redraw()


func _unlock(x: int, ready_to_open: bool) -> void:
	if ready_to_open and not _opened.has(x) and absf(_view.get_center().x - x) < 505.0:
		_opened[x] = _time
		Sound.effect(&"gate", -3.0)


func _open_amount(x: int, duration: float) -> float:
	if not _opened.has(x):
		return 0.0
	return smoothstep(0.0, duration, _time - _opened[x])


func _draw() -> void:
	var first: int = maxi(0, floori(_view.position.x / PANEL))
	var last: int = floori(_view.end.x / PANEL)
	for i in range(first, last + 1):
		draw_set_transform(Vector2(i * PANEL, 0))
		match stage:
			"cellblock":
				match i % 3:
					0:
						_bars(722, i)
						_bars(1622, i)
					1:
						_dispatch()
			"yard":
				if i % 2 == 1:
					_shutter(i)
			"everglades":
				_waterway(i, true)
			"port":
				if i % 2 == 0:
					_waterway(i, false)
	draw_set_transform(Vector2.ZERO)
	match stage:
		"ocean_drive":
			_pedestrians(false)
			_traffic()
		"port":
			_pedestrians(true)
		"yard":
			_helicopter()
			_patrol()


## Вертикальные прутья уходят за левый край проёма. Замок едет вместе с дверью.
func _bars(x: int, panel: int) -> void:
	var key: int = x + panel * int(PANEL)
	var amount: float = _open_amount(key, 1.15)
	var left: float = x - 101.0
	var width: float = (1.0 - amount) * 202.0
	if width <= 1:
		return
	draw_rect(Rect2(left, 157, width, 252), Color(0.01, 0.06, 0.08, 0.33))
	for j in 9:
		var bx: float = left + width - 5.0 - j * 24.0
		if bx < left + 3.0:
			break
		draw_rect(Rect2(bx - 4, 157, 9, 252), Color("#050b10"))
		draw_rect(Rect2(bx - 2, 158, 3, 248), Color("#426070"))
		draw_rect(Rect2(bx, 175, 1.2, 214), Color("#e4a962"))
		var foot := Vector2(bx, 415)
		draw_line(foot, foot + Vector2(-32, 58), Color(0.04, 0.02, 0.12, 0.18), 5.0)
	for h: float in [181.0, 262.0, 359.0, 397.0]:
		draw_rect(Rect2(left, h, width, 10), DARK)
		draw_rect(Rect2(left, h + 1, width, 2), Color("#527587"))
	if width > 31:
		var p := Vector2(left + width - 32, 268)
		draw_rect(Rect2(p, Vector2(33, 54)), DARK)
		draw_rect(Rect2(p + Vector2(2, 2), Vector2(28, 46)), Color("#294956"))
		draw_circle(p + Vector2(16, 27), 6, DARK)
		draw_rect(Rect2(p + Vector2(14, 28), Vector2(4, 10)), DARK)
		draw_rect(Rect2(p + Vector2(8, 7), Vector2(16, 4)), Color.AQUAMARINE if amount > 0.0 else Color.TOMATO)


## Внутри диспетчерской охранник виден только сквозь окна.
func _dispatch() -> void:
	var phase: float = fposmod(_time * 74.0, 1630.0)
	var px: float = 603.0 + minf(phase, 1630.0 - phase)
	var tex := _guard_frame()
	var dest := Rect2(px - 103.68, 200, 207.36, 161.28)
	for pane: Rect2 in [Rect2(570, 172, 283, 116), Rect2(885, 172, 292, 118), Rect2(1206, 172, 270, 109)]:
		var visible_part: Rect2 = dest.intersection(pane)
		if not visible_part.has_area():
			continue
		var source := Rect2((visible_part.position - dest.position) / 0.36, visible_part.size / 0.36)
		if phase > 815.0:
			source.position.x = tex.get_width() - source.end.x
			visible_part.size.x *= -1
		draw_texture_rect_region(tex, visible_part, source, Color(0.66, 0.63, 0.58, 0.83))
	for j in 4:
		var point := Vector2(993 + (j % 2) * 90, 183 + (j >> 1) * 54)
		draw_rect(Rect2(point, Vector2(65, 36)), Color(0.03, 0.65, 0.98, 0.13 + 0.08 * sin(11.0 * _time + j)))


func _guard_frame() -> Texture2D:
	return GUARDS.get_frame_texture(&"walk", int(_time * 6.0) % GUARDS.get_frame_count(&"walk"))


func _patrol() -> void:
	for i in 7:
		var px: float = fposmod(680.0 + 1240.0 * i - _time * 71.0, 8680.0) - 260.0
		if absf(_view.get_center().x - px) < 765.0:
			draw_texture_rect(_guard_frame(), Rect2(px - 86, 279, -173, 134), false, Color(0.48, 0.56, 0.78))


func _shutter(index: int) -> void:
	var t: float = _open_amount(index * int(PANEL) + 1087, 1.6)
	if t <= 0.0:
		return
	var opening := Rect2(863, 203, 451, 207)
	draw_rect(opening, DARK)
	for j in 3:
		var x: float = 898 + j * 140
		draw_rect(Rect2(x, 230, 84, 6), Color("#a9e6fc"))
		draw_colored_polygon(PackedVector2Array([Vector2(x, 237), Vector2(x + 84, 237),
				Vector2(x + 130, 404), Vector2(x - 44, 404)]), Color(0.24, 0.53, 0.73, 0.11))
	draw_texture_rect_region(VEHICLES, Rect2(906, 273, 349, 127), CRUISER, Color("#8799bc"))
	_lights(Vector2(1067, 281))
	# Поднимаем срез исходного полотна, оставляя на месте шлагбаум.
	var height: float = 207.0 - 184.0 * t
	draw_texture_rect_region(_garage, Rect2(863, 203, 451, height), Rect2(863, 410 - height, 451, height))
	draw_texture_rect_region(_garage, Rect2(866, 347, 449, 67), Rect2(866, 347, 449, 67))


func _pedestrians(port: bool) -> void:
	for i in (8 if port else 16):
		var side: float = -1.0 if i % 3 == 0 else 1.0
		var row: int = 2 if port else i % 2
		var speed: float = 62 + (i * 23) % 39
		var offset: float = i * (1097 if port else 543) + sin(i * 7.0) * 116.0
		var px: float = fposmod(offset + 785 + _time * speed * side, 8680.0) - 340.0
		if absf(_view.get_center().x - px) > 720:
			continue
		var frame: int = (int(_time * speed / 23.0) + i) % 4
		var h: float = 87.0 + i % 4 * 4.0
		var y: float = 397.0 + i % 3 * 4.0
		var rect := Rect2(TRACKS[frame] - 148, 5 + row * 359, 296, 354)
		draw_line(Vector2(px - 14, y), Vector2(px + 14, y), Color(0.07, 0.02, 0.12, 0.52), 4)
		draw_texture_rect_region(PEOPLE, Rect2(px - h * 0.42, y - h, side * h * 0.84, h),
				rect, Color("#a091a6") if port else Color("#aa95ba"))


func _car_x(i: int) -> float:
	var velocity: float = -490.0 if i % 2 == 1 else 415.0
	return fposmod(i * 2210.0 + _time * velocity, 11050.0) - 340.0


func _traffic() -> void:
	# Две полосы за бойцами. Машины движутся относительно дороги, камера может их обгонять.
	var center: float = _view.get_center().x
	for i in 5:
		var police: bool = i % 2 == 1
		var dir: float = -1.0 if police else 1.0
		var x: float = _car_x(i)
		if absf(x - center) > 925:
			continue
		var size := Vector2(345, 125) if police else Vector2(380, 116)
		var floor_y: float = 418.0 if police else 435.0
		draw_set_transform(Vector2(x, floor_y), 0, Vector2(dir, 1))
		draw_line(Vector2(-155, -2), Vector2(146, -2), Color(0.03, 0.02, 0.1, 0.7), 9)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x / 2 - 8, -45), Vector2(338, -63),
				Vector2(338, -6), Vector2(size.x / 2 - 8, -31)]), Color(1.0, 0.76, 0.36, 0.12))
		draw_texture_rect_region(VEHICLES, Rect2(Vector2(-size.x / 2, -size.y), size),
				CRUISER if police else CAR, Color("#d4bfde"))
		for j in 3:
			var tail := Vector2(-size.x / 2 + 5, -45 + 5 * j)
			draw_line(tail, tail + Vector2(-52 - 12 * j, 0), Color(1, 0.06, 0.19, 0.46), 3)
		if police:
			_lights(Vector2(-14, -118))
			_rim(Vector2(975, 354), CRUISER, size, 490.0)
			_rim(Vector2(1366, 354), CRUISER, size, 490.0)
		else:
			_rim(Vector2(163, 346), CAR, size, 415.0)
			_rim(Vector2(567, 346), CAR, size, 415.0)
	draw_set_transform(Vector2.ZERO)


## Вращаем рисунок диска внутри обода. Угол зависит от пройденного пути и радиуса колеса.
func _rim(hub: Vector2, region: Rect2, size: Vector2, speed: float) -> void:
	var ratio: Vector2 = size / region.size
	var center: Vector2 = (hub - region.position) * ratio - Vector2(size.x / 2, size.y)
	var radius: float = 60.0 if region == CAR else 53.0
	var angle: float = _time * speed / (radius * ratio.x)
	var polygon := PackedVector2Array()
	var uv := PackedVector2Array()
	for j in 20:
		var spoke: Vector2 = Vector2.from_angle(TAU * j / 20.0) * (radius - 13)
		polygon.append(center + spoke.rotated(angle) * ratio)
		uv.append((hub + spoke) / VEHICLES.get_size())
	draw_colored_polygon(polygon, Color("#d4bfde"), uv, VEHICLES)


func _lights(at: Vector2) -> void:
	var red: bool = fmod(_time, 0.38) < 0.19
	at.x += 11 if red else -11
	var tint := Color("#ff2457") if red else Color("#24adff")
	draw_circle(at, 20, Color(tint, 0.22))
	draw_line(at - Vector2(52, 0), at + Vector2(52, 0), Color(tint, 0.58), 3)
	draw_circle(at, 5, tint.lightened(0.6))


func _helicopter() -> void:
	var x: float = fposmod(_time * 172 + 480, 2380) - 500
	var y: float = 63 + 13 * sin(_time * 1.2)
	var p := _view.position + Vector2(x, y)
	draw_texture_rect_region(VEHICLES, Rect2(p - Vector2(87, 28), Vector2(174, 64)), HELI, Color("#8496af"))
	draw_line(p - Vector2(105, 22), p + Vector2(110, -22), Color(0.2, 0.32, 0.58, 0.45), 2.0)
	draw_circle(p + Vector2(-76, -19), 2.0, Color.RED if sin(_time * 5) > 0 else DARK)
	draw_polygon(PackedVector2Array([p + Vector2(50, 20), p + Vector2(131, 229), p + Vector2(275, 229)]),
			PackedColorArray([Color(0.69, 0.9, 1, 0.33), Color(0.52, 0.77, 1, 0.0), Color(0.52, 0.77, 1, 0.0)]))


func _waterway(panel: int, swamp: bool) -> void:
	var inlet := Rect2(449, 251, 1422, 112)
	if swamp:
		inlet = Rect2(420, 245, 670, 85) if panel % 2 == 0 else Rect2(569, 235, 641, 78)
	var offset: float = fposmod(_time * (115 if swamp else 178) + 493 + panel * 291, inlet.size.x + 496)
	var y: float = inlet.end.y - 4 + sin(_time * 5.2) * 1.2
	var h: float = 24.0 if swamp else 40.0
	var hull := Rect2(inlet.position.x + offset - 240, y - h, h * 3.43, h)
	var part := hull.intersection(inlet)
	if not part.has_area():
		return
	var scale_ratio: Vector2 = BOAT.size / hull.size
	draw_texture_rect_region(VEHICLES, part, Rect2(BOAT.position + (part.position - hull.position) * scale_ratio,
			part.size * scale_ratio), Color("#7fa5ae") if swamp else Color("#f1b8a1"))
	for j in 6:
		var end := Vector2(part.position.x + 10.0 + j * 4, y + j * 0.9)
		draw_line(Vector2(maxf(end.x - 95 + j * 7.0, inlet.position.x), end.y), end, Color(0.86, 0.95, 1, 0.45), 1.25)
