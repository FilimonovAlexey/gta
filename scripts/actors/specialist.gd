class_name Specialist
extends Enemy
## Все бойцы, включая стрелка на крыше, делят очередь атак.
## После залпа стрелок спускается и переходит к ближнему бою.

var _committed: bool
var _rounds: int
var _aim: Vector2
var _cue := Node2D.new()


func _ready() -> void:
	super._ready()
	add_child(_cue)
	_cue.z_index = 2
	_cue.draw.connect(_draw_cue)


func enter_from(at: Vector2) -> void:
	if data.perch_attack == null:
		super.enter_from(at)
		return
	_rounds = data.perch_shots
	position = Vector2(_enter_point.x, walk_bounds.position.y)
	facing = 1 if at.x < position.x else -1
	height = data.perch_height
	shadow.hide()
	_set_state(State.WAIT)
	var roof := SniperRoof.new()
	roof.size_y = height
	roof.position = position - Vector2(0, height)
	get_parent().add_child(roof)
	_update_visual()


func start_attack(attack: AttackData) -> void:
	_committed = false
	if attack.name == "pounce":
		Sound.effect(&"bark", -6)
	super.start_attack(attack)


func _update_behavior(delta: float) -> void:
	if _rounds == 0:
		if not is_airborne() or state == State.ATTACK:
			super._update_behavior(delta)
		return
	if not _is_target_valid():
		_target = _find_target()
		if _target == null:
			stop_attack()
			_release_token()
			return
	if current_attack == null:
		_time_without_attack += delta
		if _director != null:
			if not has_attack_token():
				_director.request_token(self)
				return
			if not _director.try_start_strike():
				return
		_time_without_attack = 0.0
		facing = 1 if _target.position.x >= position.x else -1
		_aim = _target.position
		start_attack(data.perch_attack)
		Sound.effect(&"scope", -11)
	elif get_attack_phase() == AttackPhase.FINISHED:
		stop_attack()
		_release_token()
		_rounds -= 1
		if _rounds == 0:
			shadow.show()
			_set_state(State.APPROACH)
	elif get_attack_phase() == AttackPhase.ACTIVE and not _committed:
		_committed = true
		Sound.effect(&"shot", -3)
		var offset := (_target.position - _aim) / current_attack.ground_radius
		if offset.length_squared() <= 1 and not _target.is_airborne():
			_target.take_stage_hit(current_attack, global_position.x)


func _apply_gravity(delta: float) -> void:
	if _rounds == 0 or not is_alive():
		super._apply_gravity(delta)


func can_be_hit() -> bool:
	return _rounds == 0 and super.can_be_hit()


func _update_attack() -> void:
	if get_attack_phase() == AttackPhase.ACTIVE and not _committed:
		_committed = true
		match current_attack.name:
			"pounce":
				start_jump()
			"grenade":
				if _is_target_valid():
					BlastZone.new().arm(self, current_attack, _target.position)
	super._update_attack()


func _attack_targets() -> Array[Actor]:
	if current_attack.name in ["snipe", "grenade"]:
		return []
	return super._attack_targets()


func _update_visual() -> void:
	super._update_visual()
	# Полоска следует за бойцом и не перекрывает интерфейс на крыше.
	if _rounds > 0:
		$HealthBar.hide()
	elif is_alive():
		$HealthBar.show()
		$HealthBar.position.y = data.hurtbox_rect.position.y - HEALTH_BAR_GAP - height
	_cue.queue_redraw()


func _draw_cue() -> void:
	var phase := get_attack_phase()
	if current_attack == null or phase not in [AttackPhase.STARTUP, AttackPhase.ACTIVE]:
		return
	var t: float = minf(1.0, get_attack_time() / current_attack.get_active_start())
	match current_attack.name:
		"snipe":
			var muzzle := Vector2(facing * 118, -height - 131)
			var at := _aim - position
			var color := FightPanel.GOLD if _committed else FightPanel.PINK
			_cue.draw_line(muzzle, at, Color(color, 0.72), 6.0 if _committed else 2.0, true)
			_cue.draw_set_transform(at, 0, Vector2(1, 1.0 / current_attack.ground_radius.aspect()))
			var r: float = current_attack.ground_radius.x
			_cue.draw_circle(Vector2.ZERO, r, Color(color, 0.23))
			_cue.draw_circle(Vector2.ZERO, r, color, false, 5, true)
			_cue.draw_circle(Vector2.ZERO, r * (1.9 - t), FightPanel.PAPER, false, 2, true)
			_cue.draw_line(Vector2(-r - 13, 0), Vector2(r + 13, 0), color, 3)
			_cue.draw_line(Vector2(0, -r - 13), Vector2(0, r + 13), color, 3)
		"shock":
			var hand := Vector2(104, -120) if _committed else Vector2(34, -113)
			_cue.draw_set_transform(Vector2(hand.x * facing, hand.y), 0, Vector2(facing, 1))
			for i in 3:
				var arc := PackedVector2Array()
				for j in 7:
					arc.append(Vector2(j * 8 * t, 8 * (i - 1) + 11 * sin(j * 7 + 43 * t + i)))
				_cue.draw_polyline(arc, Color("#53dfff"), 5, true)
				_cue.draw_polyline(arc, Color.WHITE, 2, true)
		"pounce":
			var end: float = current_attack.hitbox_rect.end.x + current_attack.lunge_speed * (current_attack.get_active_end() - current_attack.get_active_start())
			_cue.draw_line(Vector2.ZERO, Vector2(end * facing * t, 0), Color(FightPanel.GOLD, 0.8), 4)
