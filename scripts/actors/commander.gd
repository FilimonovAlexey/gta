class_name Commander
extends Enemy
## Финальный поединок. Командир выбирает следующую атаку по рисунку фазы.
## С начала замаха направление фиксируется. При получении урона на восстановлении
## его можно прервать, сбить с ног и провести серию.

signal phase_changed(number: int)

const TELEGRAPH := Color("#ff3754")
const EDGE := Color("#ffcf45")

var stage: int = 1
var _rules: CommanderData
var _pattern_index: int = 0
var _wait: float = 0.0
var _closing: float = 0.0
var _striking: bool = false


func _ready() -> void:
	_rules = data as CommanderData
	_wait = _rules.opening_time
	super._ready()
	state = State.WAIT
	facing = -1
	print("Командир: фаза 1")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	queue_redraw()


func get_state_name() -> String:
	return "ROOK %d  %s" % [stage, super.get_state_name()]


func _update_behavior(delta: float) -> void:
	if not _is_target_valid():
		_target = _find_target()
	if _target == null:
		stop_attack()
		velocity = Vector2.ZERO
		state = State.WAIT
		return
	if current_attack != null:
		_attack_step()
		return
	var ratio: float = float(health) / data.max_health
	var phase: int = 3 if ratio <= _rules.phase_three else (2 if ratio <= _rules.phase_two else 1)
	if phase > stage:
		stage = phase
		_pattern_index = 0
		_closing = 0.0
		_wait = _rules.change_time
		Sound.effect(&"alert", -6)
		phase_changed.emit(stage)
		print("Командир: фаза ", stage)
	var offset: Vector2 = _target.position - position
	facing = 1 if offset.x >= 0.0 else -1
	_wait = maxf(0.0, _wait - delta)
	if _wait > 0.0 or not _target.can_be_hit():
		state = State.WAIT
		velocity = Vector2.ZERO
		return
	var pattern: PackedInt32Array = _rules.patterns[stage - 1]
	var move: AttackData = data.attacks[pattern[_pattern_index]]
	_closing += delta
	# Если героиня постоянно убегает, прерываем погоню отмеченным рывком.
	if _closing > _rules.approach_limit and absf(offset.x) > data.attack_range:
		move = data.attacks[0]
	var reach: float = _reach(move)
	var depth: float = move.ground_radius.y * 0.7 if move.ground_radius.y > 0.0 else ATTACK_DEPTH_TOLERANCE
	if absf(offset.x) > reach or absf(offset.y) > depth:
		state = State.APPROACH
		var spot: Vector2 = _target.position - Vector2(facing * minf(absf(offset.x), reach * 0.65), 0)
		_walk_to(_clamp_to_bounds(spot), 1.0)
		return
	_closing = 0.0
	_pattern_index = (_pattern_index + 1) % pattern.size()
	_striking = false
	velocity = Vector2.ZERO
	state = State.ATTACK
	start_attack(move)
	print("Приём командира: ", move.name)


func _reach(move: AttackData) -> float:
	if move.ground_radius.x > 0.0:
		return move.ground_radius.x * 0.77
	return move.hitbox_rect.end.x + (move.get_active_end() - move.get_active_start()) * move.lunge_speed


func _attack_step() -> void:
	velocity = Vector2.ZERO
	match get_attack_phase():
		AttackPhase.ACTIVE:
			if not _striking and current_attack.ground_radius.x > 0:
				Sound.effect(&"quake")
			_striking = true
			velocity.x = current_attack.lunge_speed * facing
		AttackPhase.RECOVERY, AttackPhase.FINISHED:
			var end: float = current_attack.get_active_end()
			var rest: float = current_attack.get_total_time() - end
			if get_attack_time() >= end + rest * _rules.recovery_scale[stage - 1]:
				stop_attack()
				state = State.WAIT


func _on_hit_taken() -> void:
	state = State.WAIT
	_closing = 0.0


func _get_hit_response(_attack: AttackData, _attacker: Actor) -> HitResult:
	return HitResult.ARMORED if _resists_knockdown() else HitResult.HIT


func _resists_knockdown() -> bool:
	return get_attack_phase() in [AttackPhase.STARTUP, AttackPhase.ACTIVE]


func counter_hint() -> String:
	if reaction != Reaction.NONE or current_attack == null:
		return ""
	if get_attack_phase() == AttackPhase.RECOVERY:
		return "OPEN   /   ATTACK"
	match current_attack.name:
		"quake":
			return "SHOCKWAVE   /   JUMP"
		"rush":
			return "CHARGE   /   STEP ASIDE"
	return "PUNCH   /   BACK OFF"


func _draw() -> void:
	if current_attack == null:
		return
	var phase: AttackPhase = get_attack_phase()
	var quake: bool = current_attack.ground_radius.x > 0
	var t: float = clampf(get_attack_time() / current_attack.get_active_start(), 0, 1)
	if quake:
		_draw_quake(phase, t)
	elif phase == AttackPhase.STARTUP:
		var length: float = minf(_reach(current_attack),
				walk_bounds.end.x - position.x if facing > 0 else position.x - walk_bounds.position.x)
		draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
		var half_width: float = hitbox.depth_tolerance
		draw_rect(Rect2(0, -half_width, length, 2 * half_width), Color(TELEGRAPH, 0.24 + 0.46 * t))
		for y: float in [-half_width, half_width]:
			draw_line(Vector2(0, y), Vector2(length * t, y), EDGE, 3)
		for i in range(40, int(length) - 15, 41):
			draw_polyline(PackedVector2Array([Vector2(i, -14), Vector2(i + 14, 0), Vector2(i, 14)]),
					Color(EDGE, 0.82), 5.0, true)


func _draw_quake(phase: AttackPhase, t: float) -> void:
	var size: Vector2 = current_attack.ground_radius
	draw_set_transform(Vector2.ZERO, 0, Vector2(1.0, size.y / size.x))
	if phase == AttackPhase.STARTUP:
		draw_circle(Vector2.ZERO, size.x, Color(TELEGRAPH, 0.3))
		draw_circle(Vector2.ZERO, size.x, TELEGRAPH, false, 6.0, true)
		draw_circle(Vector2.ZERO, maxf(1, size.x * t), EDGE, false, 6.0, true)
		return
	var age: float = (get_attack_time() - current_attack.get_active_start()) / 0.42
	if age < 0 or age >= 1:
		return
	for i in 3:
		draw_circle(Vector2.ZERO, size.x * (0.74 + age * 0.42 - i * 0.18),
				Color(EDGE, 1.0 - age), false, 12.0 - i * 3, true)
	for i in 20:
		var spoke := Vector2.from_angle(i * TAU / 20)
		draw_line(spoke * size.x * age, spoke * size.x * 0.96, Color(EDGE, 1 - age), 3, true)
