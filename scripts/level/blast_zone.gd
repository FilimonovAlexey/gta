class_name BlastZone
extends Node2D
## Место детонации фиксируется при броске. Полёт и запал не зависят от жизни метателя.

var _move: AttackData
var _barrel: Breakable
var _start: Vector2
var _clock: float
var _detonated: bool


func arm(source: Actor, move: AttackData, target: Vector2) -> void:
	_move = move
	_barrel = source as Breakable
	position = target
	_start = source.position - target + Vector2(92 * source.facing, -143)
	source.get_parent().add_child(self)
	add_to_group("blast_zones")
	z_index = 2
	Sound.effect(&"alert", -11)


func threatens(at: Vector2) -> bool:
	return not _detonated and ((at - global_position) / _move.ground_radius).length_squared() <= 1.0


func _physics_process(delta: float) -> void:
	_clock += delta
	if not _detonated and _clock >= _move.flight_time:
		_detonated = true
		_explode()
	if _clock >= _move.flight_time + _move.get_total_time():
		queue_free()
	queue_redraw()


func _explode() -> void:
	Sound.effect(&"blast", -2)
	var camera := get_viewport().get_camera_2d() as BeatCamera
	if camera != null:
		camera.shake(CombatEffects.STYLE.impact, CombatEffects.STYLE.shake_duration)
	for node in get_tree().get_nodes_in_group("actors"):
		var target := node as Actor
		if target == null or target.is_airborne() or not target.can_be_hit():
			continue
		if ((target.global_position - global_position) / _move.ground_radius).length_squared() > 1.0:
			continue
		if target is Player or (target is Enemy and _move.name == "blast"):
			target.take_stage_hit(_move, global_position.x)
		elif target is Breakable and is_instance_valid(_barrel):
			target.take_hit(_move, _barrel)
	if is_instance_valid(_barrel):
		_barrel.queue_free()


func _draw() -> void:
	var r: Vector2 = _move.ground_radius
	if not _detonated:
		var t: float = clampf(_clock / _move.flight_time, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, r.y / r.x))
		draw_circle(Vector2.ZERO, r.x, Color(FightPanel.PINK, 0.21))
		draw_circle(Vector2.ZERO, r.x, FightPanel.PINK, false, 6, true)
		draw_arc(Vector2.ZERO, r.x - 7, -PI / 2, TAU * t - PI / 2, 48, FightPanel.GOLD, 7, true)
		draw_set_transform(Vector2.ZERO)
		if _move.name == "grenade":
			var u: float = clampf(t * 1.32, 0, 1)
			var at: Vector2 = _start * (1 - u) - Vector2(0, 142 * sin(u * PI) + 13)
			draw_set_transform(at, u * TAU * 2)
			draw_rect(Rect2(-5, -17, 12, 12), FightPanel.INK)
			draw_circle(Vector2.ZERO, 13, FightPanel.INK)
			draw_circle(Vector2.ZERO, 10, Color("#699475"))
			draw_line(Vector2(-9, 0), Vector2(9, 0), FightPanel.GOLD, 5)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_circle(Vector2(0, -133), 19, FightPanel.INK)
			draw_string(FightPanel.TITLE, Vector2(-6, -122), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 35, FightPanel.GOLD)
		return
	var age: float = clampf((_clock - _move.flight_time) / _move.get_total_time(), 0, 1)
	var fade: float = 1.0 - age
	var radius: float = r.x * sqrt(age)
	var source := Vector2(0, -46 - age * 48)
	for i in 15:
		var normal := Vector2.from_angle(TAU * i / 15)
		var ray := normal * Vector2(1, 0.76)
		var at := source + radius * ray
		var side := ray.orthogonal() * fade * 31
		draw_colored_polygon(PackedVector2Array([at - side, at + side, at + ray * fade * 112]),
				Color(FightPanel.GOLD if i % 2 else FightPanel.PINK, fade))
		draw_circle(source + radius * ray * 0.6, (39 + i % 3 * 11) * fade, Color("#ff502c", fade))
	draw_circle(source, r.x * fade * 0.5, Color(FightPanel.GOLD, fade))
	draw_circle(source, r.x * fade * 0.32, Color(FightPanel.PAPER, fade))
