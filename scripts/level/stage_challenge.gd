class_name StageChallenge
extends Node2D
## Особые правила действуют только внутри закрытого боя. Отрисовка на земле
## и физика используют одну точку цели. После предупреждения цель не следует за игроком.

const Kind := ChallengeData.Kind
const BOX: Texture2D = preload("res://assets/backgrounds/breakables/crate.png")
const GOLD := FightPanel.GOLD
const MINT := FightPanel.MINT
const PINK := FightPanel.PINK
const INK := FightPanel.INK
const DEVICE_SCENE: PackedScene = preload("res://scenes/props/breakable.tscn")

var rules: ChallengeData
var active: bool = false
var resolved: bool = false
var target: Vector2
var _level: LevelData
var _player: Player
var _spawner: EnemySpawner
var _center: Vector2
var _segment: int
var _time: float
var _elapsed: float
var _progress: float
var _exposure: float
var _direction: int
var _alarm: Breakable
var _meter := Node2D.new()
var _struck: Array[int] = []
var _notice: String
var _success: bool
var _effect_time: float
var _moving: bool


func setup(level: LevelData, player: Player, spawner: EnemySpawner, hud: LevelHud) -> void:
	_level = level
	rules = level.challenge
	_player = player
	_spawner = spawner
	hud.add_child(_meter)
	_meter.position = Vector2(640, 28)
	_meter.draw.connect(_draw_meter)
	Events.segment_started.connect(begin)
	Events.segment_cleared.connect(finish)
	Events.duel_started.connect(finish)
	set_physics_process(false)


func begin(index: int) -> void:
	if index < rules.first_segment or _level.segments[index].is_boss_arena:
		return
	_segment = index
	_center = Vector2(_level.segments[index].lock_x, _level.depth_to_y(0.5))
	_time = 0.0
	_elapsed = 0.0
	_progress = 0.0
	_exposure = 0.0
	_effect_time = 0.0
	_direction = -1 if index % 2 else 1
	active = true
	resolved = false
	_moving = false
	_notice = ""
	if rules.kind == Kind.ALARM:
		_alarm = DEVICE_SCENE.instantiate() as Breakable
		_alarm.data = rules.device
		target = _center + Vector2(196 * _direction, -57 if index % 2 else 57)
		_spawner.street.spawn_actor(_alarm, target)
		_alarm.died.connect(_silenced)
		Sound.effect(&"alert", -8)
	elif rules.kind == Kind.SEARCHLIGHT:
		target = _center
	elif rules.kind == Kind.TRAFFIC or rules.kind == Kind.CRANE:
		_elapsed = rules.interval - maxf(rules.first_hit_delay, rules.warning)
	_meter.show()
	set_physics_process(true)


func finish(_index: int) -> void:
	if not active:
		return
	if rules.kind == Kind.MUD:
		for fighter in _fighters():
			fighter.terrain_speed = 1.0
	elif rules.kind == Kind.SEARCHLIGHT and not resolved:
		Game.score += rules.bonus
		Sound.effect(&"cash", -4)
		print("Прожектор обойдён: +", rules.bonus)
	if is_instance_valid(_alarm):
		_alarm.queue_free()
	active = false
	set_physics_process(false)
	_meter.hide()
	queue_redraw()


func _silenced() -> void:
	if not active or resolved:
		return
	resolved = true
	_success = true
	_notice = "ALARM OFF   +%d"
	_meter.queue_redraw()
	queue_redraw()
	set_physics_process(false)
	Game.score += rules.bonus
	Sound.effect(&"cash", -4)
	print("Сигнализация отключена: +", rules.bonus)


func _backup() -> void:
	resolved = true
	set_physics_process(false)
	_success = false
	_notice = "BACKUP INBOUND"
	Sound.effect(&"alert", -5)
	_spawner.spawn(rules.backup, _direction, 0.28 if _direction > 0 else 0.72)
	if is_instance_valid(_alarm):
		_alarm.queue_free()
	print("Вызвано подкрепление: ", rules.backup.enemy_type)


func _physics_process(delta: float) -> void:
	if not _player.is_alive():
		return
	_time += delta
	_elapsed += delta
	_effect_time = maxf(_effect_time - delta, 0.0)
	match rules.kind:
		Kind.ALARM:
			_progress = clampf(1.0 - _elapsed / rules.warning, 0, 1)
			if _elapsed >= rules.warning:
				_backup()
		Kind.SEARCHLIGHT:
			var angle: float = TAU * _elapsed / rules.interval
			target = _center + Vector2(sin(angle) * 442 * _direction, sin(angle * 2.0) * 58)
			var exposed: bool = _inside(_player.position, target)
			_exposure = clampf(_exposure + delta * (1.0 if exposed else -rules.exposure_decay), 0, rules.warning)
			_progress = _exposure / rules.warning
			if _exposure >= rules.warning:
				_backup()
		Kind.MUD:
			for fighter in _fighters():
				var immune: bool = fighter is Enemy and (fighter as Enemy).data.marsh_boots
				fighter.terrain_speed = rules.pace if not immune and in_mud(fighter.position) else 1.0
		Kind.TRAFFIC, Kind.CRANE:
			_hazard(delta)
	_meter.queue_redraw()
	queue_redraw()


func _fighters() -> Array[Actor]:
	var list: Array[Actor] = [_player]
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var foe := node as Enemy
		if foe != null and foe.is_alive():
			list.append(foe)
	return list


func _inside(point: Vector2, at: Vector2) -> bool:
	return ((point - at) / rules.radius).length_squared() <= 1.0


func _bog(side: int) -> Vector2:
	return _center + Vector2(side * 208, side * _direction * 57)


func in_mud(point: Vector2) -> bool:
	return _inside(point, _bog(-1)) or _inside(point, _bog(1))


func _hazard(delta: float) -> void:
	var traffic: bool = rules.kind == Kind.TRAFFIC
	if not _moving and _elapsed >= rules.interval - rules.warning and _notice.is_empty():
		_notice = "CHANGE LANES" if traffic else "MOVE OUT"
		_struck.clear()
		_direction *= -1
		target = _player.position
		if traffic:
			target.x = _center.x - _direction * (640 + rules.radius.x)
			target.y = clampf(target.y, _level.walk_top + rules.radius.y, _level.walk_bottom - rules.radius.y)
		Sound.effect(&"horn" if traffic else &"alert", -5)
	if _notice.is_empty():
		return
	_progress = clampf((rules.interval - _elapsed) / rules.warning, 0, 1)
	if _elapsed < rules.interval:
		return
	if not _moving:
		_moving = true
		Sound.effect(&"pass" if traffic else &"quake")
	if traffic:
		target.x += _direction * rules.speed * delta
	for fighter in _fighters():
		var id: int = fighter.get_instance_id()
		if not fighter.can_be_hit() or _struck.has(id):
			continue
		var dx: float = absf(fighter.position.x - target.x)
		var dy: float = absf(fighter.position.y - target.y)
		if traffic:
			if dx > rules.radius.x or dy > rules.radius.y or fighter.height >= rules.jump_clearance:
				continue
		elif not _inside(fighter.position, target):
			continue
		_struck.append(id)
		fighter.take_stage_hit(rules.attack, target.x - _direction * rules.radius.x if traffic else target.x)
		Sound.effect(&"smash")
	if not traffic or absf(target.x - _center.x) > 640 + rules.radius.x:
		_elapsed = 0.0
		_notice = ""
		_moving = false
		_effect_time = 0.43


func _draw_meter() -> void:
	if not active:
		return
	var label: String = tr(_notice if not _notice.is_empty() else rules.hint)
	var color: Color = GOLD
	var fraction: float = -1
	if resolved:
		if rules.kind == Kind.ALARM and _success:
			label = label % rules.bonus
		color = MINT if _success else PINK
	elif rules.kind == Kind.ALARM:
		label += "   %.1f" % maxf(0, rules.warning - _elapsed)
		fraction = _progress
		color = PINK if _progress < 0.4 else GOLD
	elif rules.kind == Kind.SEARCHLIGHT:
		fraction = _progress
		color = PINK if _progress > 0.45 else GOLD
	elif rules.kind == Kind.MUD and _player.terrain_speed < 1.0 and not _player.is_airborne():
		label = tr("STUCK   /   JUMP")
	elif not _notice.is_empty():
		color = PINK
		fraction = _progress
	if (_time > 5 and fraction < 0 and _notice.is_empty() and label == tr(rules.hint)):
		return
	_meter.draw_colored_polygon(PackedVector2Array([Vector2(-146, -7), Vector2(156, -7),
			Vector2(145, 34), Vector2(-156, 34)]), Color(INK, 0.94))
	_meter.draw_string(FightPanel.TITLE, Vector2(-144, 22), label, HORIZONTAL_ALIGNMENT_CENTER, 288, FightPanel.fit(FightPanel.TITLE, label, 24, 275), color)
	if fraction >= 0:
		_meter.draw_rect(Rect2(-146, 31, 291, 4), Color("#514156"))
		_meter.draw_rect(Rect2(-146, 31, fraction * 291, 4), color)


func _draw() -> void:
	if not active or resolved:
		return
	match rules.kind:
		Kind.ALARM:
			var tip := target + Vector2(0, -137 + 5 * sin(_time * 8))
			draw_circle(target + Vector2(0, -104), 34, Color(PINK, 0.19 + 0.1 * cos(9 * _time)))
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-12, -14), tip + Vector2(12, -14)]), GOLD)
		Kind.SEARCHLIGHT:
			_spotlight()
		Kind.MUD:
			_draw_bog(-1)
			_draw_bog(1)
		Kind.TRAFFIC:
			if not _notice.is_empty():
				_draw_traffic()
		Kind.CRANE:
			if not _notice.is_empty() or _effect_time > 0:
				_draw_crane()


func _spotlight() -> void:
	var tint: Color = PINK if _inside(_player.position, target) else GOLD
	var top := _center + Vector2(-_direction * 280, -545)
	var foot := Vector2(rules.radius.x, 0)
	draw_polygon(PackedVector2Array([top, target - foot, target + foot]),
			PackedColorArray([Color(tint, 0.04), Color(tint, 0.38), Color(tint, 0.38)]))
	draw_set_transform(target, 0, rules.radius / rules.radius.x)
	draw_circle(Vector2.ZERO, rules.radius.x, Color(tint, 0.31))
	draw_circle(Vector2.ZERO, rules.radius.x, tint, false, 3.5, true)
	draw_circle(Vector2.ZERO, rules.radius.x - 14, Color(tint, 0.6), false, 1.4, true)


func _draw_bog(side: int) -> void:
	var at: Vector2 = _bog(side)
	for layer in 3:
		var contour := PackedVector2Array()
		for i in 64:
			var a: float = TAU * i / 64
			var ripple: float = 1.0 + 0.052 * sin(a * 7 + side) + 0.026 * sin(a * 13 + _time)
			contour.append(at + Vector2.from_angle(a) * rules.radius * (ripple - layer * 0.09))
		var tint: Color = [Color("#806738"), Color("#493e2d"), Color("#1b3130")][layer]
		draw_colored_polygon(contour, Color(tint, 0.91))
	for j in 11:
		var pos := at + Vector2(sin(j * 28.1) * 85, cos(j * 11.7) * 21)
		var t: float = fposmod(_time * 0.46 + j * 0.37, 1)
		draw_set_transform(pos, 0.0, Vector2(1, 0.54))
		draw_arc(Vector2.ZERO, 3 + t * 14, 0.12, 4.9, 20, Color(0.78, 0.73, 0.41, 1 - t), 1.6, true)
	draw_set_transform(Vector2.ZERO)


func _draw_traffic() -> void:
	var band := Rect2(_center.x - 640, target.y - rules.radius.y, 1280, 2 * rules.radius.y)
	draw_rect(band, Color(PINK, 0.17 + 0.05 * sin(_time * 17)))
	for y: float in [band.position.y, band.end.y]:
		draw_dashed_line(Vector2(band.position.x, y), Vector2(band.end.x, y), GOLD, 3.0, 21.0)
	for j in 14:
		var at := Vector2(band.position.x + fposmod(j * 96 + _time * _direction * 160, 1344), target.y)
		var d := Vector2(14 * _direction, 12)
		draw_polyline(PackedVector2Array([at - d, at, at + Vector2(-d.x, d.y)]), Color(GOLD, 0.84), 5, true)
	if _moving:
		draw_set_transform(target, 0.0, Vector2(_direction, 1))
		draw_line(Vector2(-133, 6), Vector2(133, 6), Color(INK, 0.76), 17)
		draw_texture_rect_region(StageLife.VEHICLES, Rect2(-151, -97, 302, 110), StageLife.CRUISER)
		draw_circle(Vector2(-12, -90), 20, Color(PINK if sin(_time * 18) < 0 else Color.CYAN, 0.68))


func _draw_crane() -> void:
	draw_set_transform(target, 0, Vector2(1, rules.radius.y / rules.radius.x))
	var radius: float = rules.radius.x
	if _effect_time > 0:
		var t: float = _effect_time / 0.43
		draw_circle(Vector2.ZERO, radius * (1.5 - t * 0.8), Color(GOLD, t), false, 8, true)
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(BOX, Rect2(target - Vector2(76, 142), Vector2(152, 149)), false, Color(1, 1, 1, t))
		return
	draw_circle(Vector2.ZERO, radius, Color(PINK, 0.34))
	draw_circle(Vector2.ZERO, radius, PINK, false, 6.0, true)
	draw_circle(Vector2.ZERO, radius * _progress, GOLD, false, 4.0, true)
	for side in [-1, 1]:
		draw_line(Vector2(38, 38 * side), Vector2(-38, -38 * side), GOLD, 8, true)
	draw_set_transform(Vector2.ZERO)
	var drop: float = 1.0 - _progress
	var box := target - Vector2(0, 74 + 484 * (1.0 - pow(drop, 4.2)))
	for side in [-1, 1]:
		draw_line(Vector2(box.x, 0), box + Vector2(side * 56, -49), INK, 4.0, true)
	draw_texture_rect(BOX, Rect2(box - Vector2(76, 75), Vector2(152, 149)), false)
