class_name Commander
extends Enemy
## Дуэли на аренах. Каждый соперник выбирает атаку по рисунку своей фазы.
## С начала замаха направление фиксируется. При получении урона на восстановлении
## его можно прервать, сбить с ног и провести серию.

signal phase_changed(number: int)

const TELEGRAPH := Color("#ff3754")
const EDGE := Color("#ffcf45")

var stage: int = 1
## Пока идёт обработка попадания, после died ещё придёт hit_landed.
var resolving_hit: bool
var _rules: CommanderData
var _pattern_index: int = 0
var _wait: float = 0.0
var _closing: float = 0.0
var _striking: bool = false
var _finisher_used: bool
var _step_left: float
var _step_speed: float


func _ready() -> void:
	_rules = data as CommanderData
	_wait = _rules.opening_time
	super._ready()
	state = State.WAIT
	facing = -1
	print("Дуэль: ", _rules.display_name)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	queue_redraw()


func get_state_name() -> String:
	return "%s %d  %s" % [_rules.display_name, stage, super.get_state_name()]


func _update_behavior(delta: float) -> void:
	if not _is_target_valid():
		_target = _find_target()
	if _target == null:
		stop_attack()
		_step_left = 0.0
		velocity = Vector2.ZERO
		state = State.WAIT
		return
	if current_attack != null:
		_attack_step()
		return
	if _step_left > 0.0:
		_step_left = maxf(0, _step_left - delta)
		velocity = Vector2(-facing * _rules.walk_speed_x, _step_speed) if _step_left > 0 else Vector2.ZERO
		return
	var ratio: float = float(health) / data.max_health
	var phase: int = 2 if ratio <= _rules.phase_two else 1
	if _rules.patterns.size() > 2 and ratio <= _rules.phase_three:
		phase = 3
	if phase > stage:
		stage = phase
		_pattern_index = 0
		_closing = 0.0
		_wait = _rules.change_time
		Sound.effect(&"alert", -6)
		phase_changed.emit(stage)
		print(_rules.display_name, " / фаза ", stage)
	var offset: Vector2 = _target.position - position
	facing = 1 if offset.x >= 0.0 else -1
	_wait = maxf(0.0, _wait - delta)
	if _wait > 0.0 or not _target.can_be_hit():
		state = State.WAIT
		velocity = Vector2.ZERO
		return
	var pattern: PackedInt32Array = _rules.patterns[stage - 1]
	var move: AttackData = data.attacks[pattern[_pattern_index]]
	# Один раз за дуэль пытается закончить бой своим коронным приёмом.
	if not _finisher_used:
		for candidate in data.attacks:
			if candidate.animation == &"finish" and _target.health <= roundi(candidate.damage * Game.difficulty.damage_scale):
				move = candidate
				break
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
	if move.animation == &"finish" and _target.health <= roundi(move.damage * Game.difficulty.damage_scale):
		_finisher_used = true
	start_attack(move)
	print(_rules.display_name, " / ", move.name)


func _update_animation() -> ActorSprite.Shown:
	if reaction == Reaction.DEAD and sprite.has_own(&"defeat"):
		return show_animation_frame(&"defeat", 2 if _dead_on_ground else (0 if vertical_velocity > 0 else 1))
	return super._update_animation()


func _reach(move: AttackData) -> float:
	if move.ground_radius.x > 0.0:
		return move.ground_radius.x * 0.77
	return move.hitbox_rect.end.x + (move.get_active_end() - move.get_active_start()) * move.lunge_speed


func _attack_step() -> void:
	velocity = Vector2.ZERO
	match get_attack_phase():
		AttackPhase.STARTUP:
			# Прыжок перед ударом по земле. Тень и предупреждение остаются на месте.
			if current_attack.ground_radius.x > 0 and _rules.vault_height > 0:
				var duration: float = current_attack.get_active_start()
				var flight: float = sqrt(8.0 * _rules.vault_height / stats.gravity)
				if not _striking and get_attack_time() >= duration - flight:
					vertical_velocity = flight * stats.gravity * 0.5
					_striking = true
		AttackPhase.ACTIVE:
			if current_attack.ground_radius.x > 0 and get_attack_time() - current_attack.get_active_start() < get_physics_process_delta_time():
				Sound.effect(&"quake")
			_striking = true
			velocity.x = current_attack.lunge_speed * facing
		AttackPhase.RECOVERY, AttackPhase.FINISHED:
			var end: float = current_attack.get_active_end()
			var rest: float = current_attack.get_total_time() - end
			if get_attack_time() >= end + rest * _rules.recovery_scale[stage - 1]:
				if current_attack.knockdown and _rules.sidestep_time > 0:
					_step_left = _rules.sidestep_time
					var side: float = 1.0 if position.y < walk_bounds.get_center().y else -1.0
					_step_speed = side * _rules.sidestep_distance / _step_left
				stop_attack()
				state = State.WAIT


func _on_hit_taken() -> void:
	_step_left = 0.0
	state = State.WAIT
	_closing = 0.0


func take_hit(attack: AttackData, attacker: Actor) -> HitResult:
	resolving_hit = true
	var result: HitResult = super.take_hit(attack, attacker)
	resolving_hit = false
	return result


func _get_hit_response(attack: AttackData, attacker: Actor) -> HitResult:
	if _rules.guard_windup and get_attack_phase() == AttackPhase.STARTUP and is_facing_towards(attacker):
		if not attack.guard_break:
			return HitResult.BLOCKED
		return HitResult.HIT
	return HitResult.ARMORED if _resists_knockdown() else HitResult.HIT


func _resists_knockdown() -> bool:
	return get_attack_phase() in [AttackPhase.STARTUP, AttackPhase.ACTIVE]


func counter_hint() -> String:
	if reaction != Reaction.NONE or current_attack == null:
		return ""
	if get_attack_phase() == AttackPhase.RECOVERY:
		return "OPEN   /   ATTACK"
	match current_attack.name:
		"quake", "lockdown", "sinkhole":
			return "SHOCKWAVE   /   JUMP"
		"rush", "blitz", "ram", "flashstep":
			return "CHARGE   /   STEP ASIDE"
		"harpoon":
			return "THRUST   /   STEP ASIDE"
		"snap", "crescent":
			return "KICK   /   BACK OFF"
		"haymaker":
			return "GUARD   /   JUMP KICK"
		"shield_bash":
			return "BASH   /   DODGE"
	return "PUNCH   /   BACK OFF"


func _draw() -> void:
	if _rules.accent.a > 0 and is_alive():
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.24))
		draw_arc(Vector2.ZERO, 64, 0, TAU, 44, Color(_rules.accent, 0.78), 5, true)
		draw_set_transform(Vector2.ZERO)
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
