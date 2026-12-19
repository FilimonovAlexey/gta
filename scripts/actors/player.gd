class_name Player
extends Actor
## Героиня. Автомат поведения IDLE / WALK / JUMP / JUMP_ATTACK / LAND / ATTACK / PICKUP / VICTORY / DODGE;
## реакции на урон (HURT, KNOCKDOWN, …) ведёт базовый Actor.
##
## - Ходьба в 8 направлений; Input.get_vector нормирует диагональ.
## - Прыжок: скорость по земле фиксируется в момент отталкивания,
##   в воздухе управлять нельзя. attack в прыжке — удар ногой, один раз за прыжок.
## - Серия combo: джеб → кросс → нога → апперкот. Следующий удар идёт,
##   только если предыдущий попал; промах сбрасывает серию к первому удару,
##   как и combo_reset_time без нажатий.
## - Буфер: нажатие attack помнится stats.attack_buffer_time; следующий удар
##   серии начинается в конце активного окна предыдущего.
## - Во время атаки свободно ходить нельзя. Разворот — только в момент начала удара.
## - В зоне удара боец важнее подбора. Между попаданиями возможен небольшой шаг по x.
## - special — уклонение по направлению ввода или в глубину, в том числе из лёгкого оглушения.
## - Снят замок сегмента (Events.segment_cleared) — VICTORY: анимация victory на stats.victory_time;
##   если героиня в этот момент бьёт или в воздухе — как только освободится. Движение,
##   удар или прыжок прерывают празднование после VICTORY_MIN_TIME.
## - Анимации: idle, walk (скорость по движению), jump (кадр 0 — отталкивание, 1 — весь полёт,
##   2 — приземление LAND), удары — по своим AttackData, pickup (нет — запасной кадр), victory.
## - С пользовательским аргументом --autoplay вместо игрока управляет бот.
## - После смерти уровень тратит жизнь и возвращает героиню на место. Бессмертие — Debug.god_mode,
##   R в режиме отладки воскрешает.

signal dodge_changed(fraction: float)
signal weapon_changed(item: PickupData, uses: int)
signal technique_changed

const DRIVE: AttackData = preload("res://data/attacks/player/drive.tres")
const SWEEP: AttackData = preload("res://data/attacks/player/sweep.tres")
const BREAKER: AttackData = preload("res://data/attacks/player/breaker.tres")
const THROW: AttackData = preload("res://data/attacks/player/throw.tres")
const COLLISION: AttackData = preload("res://data/attacks/player/collision.tres")
const CLUB: AttackData = preload("res://data/attacks/player/club.tres")
const TOSS: AttackData = preload("res://data/attacks/player/toss.tres")
const BOTTLE: AttackData = preload("res://data/attacks/player/bottle.tres")

const RIPOSTE: AttackData = preload("res://data/attacks/player/riposte.tres")
const KNEE: AttackData = preload("res://data/attacks/player/knee.tres")
const RISING: AttackData = preload("res://data/attacks/player/rising.tres")
const DROP: AttackData = preload("res://data/attacks/player/drop.tres")
const NOVA: AttackData = preload("res://data/attacks/player/nova.tres")

const TECHNIQUES: SpriteFrames = preload("res://assets/sprites/heroine/techniques/techniques.tres")

enum State { IDLE, WALK, JUMP, JUMP_ATTACK, LAND, ATTACK, PICKUP, VICTORY, DODGE, PARRY, GRIP, DIVE, FINISH }

## Прыжок: сколько секунд от отталкивания показывается кадр 0 анимации jump.
const JUMP_TAKEOFF_TIME: float = 0.1
## Празднование нельзя прервать раньше, с.
const VICTORY_MIN_TIME: float = 0.3
## Сколько ждать, пока героиня освободится для празднования (иначе — не праздновать), с.
const VICTORY_WAIT_TIME: float = 1.5

## Бот без цели: как часто меняет направление, с.
const BOT_MOVE_PERIOD: float = 1.2
## Маршрут бота без цели: в целом вправо по улице, с заходами вглубь и назад.
const BOT_MOVES: Array[Vector2] = [
	Vector2(1, 0), Vector2(1, 1), Vector2(1, 0), Vector2(1, -1),
	Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1),
]
## Бот: как часто прыгает рядом с целью (удар ногой в прыжке), с.
const BOT_JUMP_PERIOD: float = 3.0
## Бот: как часто жмёт attack рядом с целью, с.
const BOT_ATTACK_PERIOD: float = 0.1
## Бот: на каком расстоянии по x от цели встаёт, px.
const BOT_STAND_DISTANCE: float = 70.0
## Бот: на каком расстоянии по x начинает бить, px.
const BOT_ATTACK_RANGE_X: float = 110.0
## Бот: допуск по глубине, при котором считает, что стоит на линии цели, px.
const BOT_DEPTH_TOLERANCE: float = 10.0
## Бот: с какой высоты прыжка бьёт ногой, px.
const BOT_AIR_ATTACK_HEIGHT: float = 30.0
## Бот: цели дальше этого за краем экрана не замечает, px.
const BOT_VIEW_MARGIN: float = 40.0
## Подбор: насколько приседает плейсхолдер (доля роста).
const PICKUP_SQUASH: float = 0.3

## Удары серии по порядку.
@export var combo: Array[AttackData] = []
## Удар в прыжке.
@export var jump_attack: AttackData

var state: State = State.IDLE

## Сколько времени прошло в текущем состоянии, с.
var _state_time: float = 0.0
## Ввод: направление (длина <= 1) и нажатие прыжка (живёт до конца ближайшего
## _update_behavior, чтобы не терялось в хитстопе).
var _input_move: Vector2 = Vector2.ZERO
var _jump_pressed: bool = false
## Сколько ещё помнится нажатие attack, с.
var _attack_buffer: float = 0.0
var _power: bool
var _released: bool
var weapon: PickupData
var uses: int
var _hand := Node2D.new()
## Индекс текущего удара серии и того, с которого начнётся следующая атака.
var _combo_index: int = 0
var _next_combo_index: int = 0
## Сколько прошло после конца последнего удара серии, с.
var _combo_idle_time: float = 0.0
var _combo_target: Enemy
var _step_speed: float = 0.0
var _dodge_pressed: bool = false
var _dodge_direction: Vector2
var _dodge_left: float = 0.0
var _dodge_start: Vector2
var _dodge_motion: Vector2
## Был ли уже удар в текущем прыжке.
var _air_attack_used: bool = false
var _parry_pressed: bool
var _nova_pressed: bool
var _held: Enemy
var counter_left: float
## Сколько ещё ждать возможности отпраздновать снятый замок, с (0 — не ждём).
var _victory_wait: float = 0.0

var _autoplay: bool = OS.get_cmdline_user_args().has("--autoplay")
var _bot_time: float = 0.0
var _bot_jump_timer: float = BOT_JUMP_PERIOD
var _bot_attack_timer: float = 0.0


func _ready() -> void:
	super._ready()
	sprite.add_clips(TECHNIQUES)
	_flash_material.set_shader_parameter("suit", Game.profile.suit)
	immortal = Debug.god_mode
	Debug.god_mode_changed.connect(_on_god_mode_changed)
	Debug.revive_requested.connect(_on_revive_requested)
	health_changed.connect(_on_health_changed)
	died.connect(_on_died)
	Events.segment_cleared.connect(_on_segment_cleared)
	Events.hit_landed.connect(_remember_target)
	visual.add_child(_hand)
	add_to_flash_material(_hand)
	_hand.draw.connect(_draw_weapon)


func get_state_name() -> String:
	var text: String = State.keys()[state]
	if current_attack != null:
		text += " %s:%s" % [current_attack.name, AttackPhase.keys()[get_attack_phase()]]
	return text


func _read_controls(delta: float) -> void:
	if counter_left > 0:
		counter_left = maxf(0, counter_left - delta)
		if counter_left == 0:
			technique_changed.emit()
			queue_redraw()
	if _dodge_left > 0.0:
		_dodge_left = maxf(0, _dodge_left - delta)
		dodge_changed.emit(1.0 - _dodge_left / stats.dodge_cooldown)
	var attack_pressed: bool = false
	var power_pressed: bool = false
	if _autoplay:
		attack_pressed = _read_bot_input(delta)
	else:
		_input_move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if Engine.get_physics_frames() > Game.menu_closed_frame + 1:
			if Input.is_action_just_pressed("jump"):
				_jump_pressed = true
			if Input.is_action_just_pressed("special") and _dodge_left <= 0:
				_dodge_pressed = true
				# За время хитстопа игрок может уже отпустить стик или клавишу.
				_dodge_direction = _input_move.normalized()
			attack_pressed = Input.is_action_just_pressed("attack")
			power_pressed = Input.is_action_just_pressed("power")
			if reaction == Reaction.NONE and state in [State.IDLE, State.WALK]:
				_parry_pressed = _parry_pressed or Input.is_action_just_pressed("parry")
				_nova_pressed = _nova_pressed or Input.is_action_just_pressed("super_move")
	if attack_pressed or power_pressed:
		_power = power_pressed
		_attack_buffer = stats.attack_buffer_time
	elif _hitstop_time <= 0:
		_attack_buffer = maxf(_attack_buffer - delta, 0.0)


func _update_behavior(delta: float) -> void:
	_state_time += delta
	if _dodge_pressed:
		_dodge_pressed = false
		var after_hit: bool = state == State.ATTACK and attack_connected and get_attack_phase() >= AttackPhase.RECOVERY
		if state in [State.IDLE, State.WALK] or after_hit:
			_begin_dodge()
	_victory_wait = maxf(_victory_wait - delta, 0.0)
	if _victory_wait > 0.0 and (state == State.IDLE or state == State.WALK):
		_victory_wait = 0.0
		velocity = Vector2.ZERO
		_set_state(State.VICTORY)
	match state:
		State.PARRY:
			queue_redraw()
			if _state_time >= stats.parry_window + stats.parry_recovery:
				_set_state(State.IDLE)
		State.GRIP:
			_update_grip()
		State.DODGE:
			_move_dodge(delta)
		State.VICTORY:
			velocity = Vector2.ZERO
			var wants_out: bool = _input_move != Vector2.ZERO or _jump_pressed or _attack_buffer > 0.0
			if _state_time >= stats.victory_time or (wants_out and _state_time >= VICTORY_MIN_TIME):
				_set_state(State.IDLE)
		State.IDLE, State.WALK:
			_combo_idle_time += delta
			if _combo_idle_time > stats.combo_reset_time:
				_next_combo_index = 0
			if _nova_pressed and Game.energy >= stats.max_energy:
				Game.energy = 0
				_special_attack(NOVA)
			elif counter_left > 0 and not _power and _consume_attack_press():
				_special_attack(RIPOSTE)
			elif _parry_pressed:
				if _input_move.x != 0:
					facing = int(signf(_input_move.x))
				velocity = Vector2.ZERO
				_attack_buffer = 0.0
				_next_combo_index = 0
				_set_state(State.PARRY)
				Sound.effect(&"swing", -5)
			elif _jump_pressed:
				# Скорость, набранная в этот кадр, остаётся на весь прыжок.
				_walk_from_input()
				start_jump()
				_air_attack_used = false
				_next_combo_index = 0
				_set_state(State.JUMP)
			elif _attack_buffer > 0.0 and not _power and _try_pickup():
				_attack_buffer = 0.0
			elif not combo.is_empty() and _consume_attack_press():
				_start_combo_attack(_next_combo_index)
			else:
				_walk_from_input()
				_set_state(State.IDLE if _input_move == Vector2.ZERO else State.WALK)
		State.JUMP:
			# В воздухе управления нет: velocity не меняется до приземления.
			if not _air_attack_used and jump_attack != null and _consume_attack_press():
				_air_attack_used = true
				start_attack(RISING if _power else jump_attack)
				_set_state(State.JUMP_ATTACK)
		State.JUMP_ATTACK:
			if current_attack == RISING and attack_connected and get_attack_phase() >= AttackPhase.RECOVERY and _consume_attack_press():
				if _power:
					stop_attack()
					velocity = Vector2.ZERO
					vertical_velocity = -stats.jump_velocity
					_set_state(State.DIVE)
				else:
					start_attack(jump_attack)
			elif get_attack_phase() == AttackPhase.FINISHED:
				stop_attack()
				_set_state(State.JUMP)
		State.LAND:
			velocity = Vector2.ZERO
			if _state_time >= stats.land_time:
				_set_state(State.IDLE)
		State.ATTACK:
			_update_ground_attack()
		State.PICKUP:
			velocity = Vector2.ZERO
			if _state_time >= stats.pickup_time:
				_set_state(State.IDLE)
	_jump_pressed = false
	_parry_pressed = false
	_nova_pressed = false


func _special_attack(move: AttackData) -> void:
	counter_left = 0
	_attack_buffer = 0
	_next_combo_index = 0
	_combo_index = combo.size() - 1
	_step_speed = 0
	_combo_target = null
	velocity = Vector2.ZERO
	start_attack(move)
	_set_state(State.ATTACK)
	technique_changed.emit()
	queue_redraw()


func _get_hit_response(attack: AttackData, attacker: Actor) -> HitResult:
	if state == State.PARRY and _state_time < stats.parry_window and attack.ground_radius == Vector2.ZERO and is_facing_towards(attacker):
		return HitResult.BLOCKED
	return HitResult.HIT


func _block_hit(attack: AttackData, attacker: Actor) -> void:
	super._block_hit(attack, attacker)
	attacker.freeze(stats.counter_window + attack.hitstop)
	counter_left = stats.counter_window + attack.hitstop
	_set_state(State.IDLE)
	_charge(stats.parry_energy)


func _charge(amount: int) -> void:
	var before: int = Game.energy
	Game.energy = mini(stats.max_energy, before + amount)
	if before < stats.max_energy and Game.energy == stats.max_energy:
		Sound.effect(&"revive", -7)
	technique_changed.emit()


func _release_grip() -> void:
	if is_instance_valid(_held):
		_held.set_held(false)
	_held = null
	technique_changed.emit()


func _update_grip() -> void:
	if not is_instance_valid(_held) or not _held.is_alive():
		_set_state(State.IDLE)
		_release_grip()
		return
	if absf(_input_move.x) > 0.3:
		facing = int(signf(_input_move.x))
	_held.facing = -facing
	_held.position = _held._clamp_to_bounds(position + Vector2(stats.grip_spacing * facing, 0))
	if _state_time >= stats.grip_duration:
		_set_state(State.IDLE)
		_release_grip()
	elif not _power and _consume_attack_press():
		_special_attack(KNEE)
	elif not Input.is_action_pressed("power"):
		_special_attack(THROW)


func begin_closeup() -> void:
	super.begin_closeup()
	_on_hit_taken()
	_set_state(State.FINISH)
	_hand.hide()
	velocity = Vector2.ZERO
	vertical_velocity = 0.0
	_push_speed = 0.0


func end_closeup() -> void:
	height = 0.0
	_set_state(State.IDLE)
	super.end_closeup()


func can_be_hit() -> bool:
	if state == State.FINISH:
		return false
	if current_attack == NOVA and get_attack_phase() in [AttackPhase.STARTUP, AttackPhase.ACTIVE]:
		return false
	if reaction == Reaction.HURT and _reaction_time < stats.hit_protection:
		return false
	if state == State.DODGE and _state_time < stats.dodge_protection:
		return false
	return super.can_be_hit()


func _update_reaction() -> void:
	# Уход из лёгкого оглушения разрешён только после хитстопа. Сбивание с ног не отменить.
	if _dodge_pressed and reaction == Reaction.HURT:
		_set_reaction(Reaction.NONE)
		_begin_dodge()
		_move_dodge(get_physics_process_delta_time())
		return
	_dodge_pressed = false
	super._update_reaction()


func _begin_dodge() -> void:
	stop_attack()
	_set_state(State.DODGE)
	_dodge_pressed = false
	_jump_pressed = false
	_attack_buffer = 0.0
	_next_combo_index = 0
	_victory_wait = 0.0
	_push_speed = 0.0
	_combo_target = null
	_dodge_left = stats.dodge_cooldown
	_dodge_start = position
	var direction: Vector2 = _dodge_direction
	if direction == Vector2.ZERO:
		direction = Vector2.UP if position.y > walk_bounds.get_center().y else Vector2.DOWN
	_dodge_motion = direction * stats.dodge_distance
	dodge_changed.emit(0.0)
	Sound.effect(&"swing", -1)


func _move_dodge(delta: float) -> void:
	queue_redraw()
	if _state_time >= stats.dodge_time:
		velocity = Vector2.ZERO
		_set_state(State.IDLE)
		return
	# Сначала быстрый уход, затем торможение. Обычное движение учитывает грязь и границы.
	var start: float = 1.0 - _state_time / stats.dodge_time
	var end: float = maxf(0, start - delta / stats.dodge_time)
	velocity = _dodge_motion * (start * start - end * end) / delta


func _draw() -> void:
	if current_attack in [NOVA, DROP]:
		_draw_wave(current_attack)
		return
	if (state == State.PARRY and _state_time < stats.parry_window) or counter_left > 0:
		draw_set_transform(Vector2(22 * facing, -110), 0, Vector2(facing, 1))
		draw_arc(Vector2.ZERO, 79, -1.25, 1.25, 24, FightPanel.MINT, 6, true)
		draw_arc(Vector2.ZERO, 90, -1.0, 1.0, 24, FightPanel.GOLD if counter_left > 0 else Color.WHITE, 3, true)
		draw_set_transform(Vector2.ZERO)
	if current_attack in [SWEEP, BREAKER, DRIVE, THROW, KNEE, RIPOSTE] and get_attack_phase() == AttackPhase.ACTIVE:
		_draw_arc()
		return
	if state != State.DODGE or not sprite.visible:
		return
	var trail: Vector2 = _dodge_start - position
	var fade: float = 1.0 - _state_time / stats.dodge_time
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	for i in range(3, 0, -1):
		draw_set_transform(trail * i * 0.28, 0, sprite.scale * Vector2(facing, 1))
		draw_texture(texture, sprite.offset - texture.get_size() * 0.5, Color(0.23, 1, 0.91, fade * (4 - i) * 0.24))
	draw_set_transform(Vector2.ZERO)
	for i in 4:
		var at := Vector2((i % 2) * 27 - 14, -17 - i * 23)
		draw_line(at + trail * (0.51 + i * 0.14), at, Color(0.4, 1.0, 0.96, fade), 4, true)


func _draw_wave(move: AttackData) -> void:
	var t: float = get_attack_time() / move.get_active_start()
	var age: float = clampf((get_attack_time() - move.get_active_start()) / (move.get_total_time() - move.get_active_start()), 0, 1)
	var r: float = 124 * (1.15 - t) if t < 1 else move.ground_radius.x * (0.46 + 0.76 * ease(age, 0.31))
	draw_set_transform(Vector2(0, -8), 0, Vector2(1, move.ground_radius.y / move.ground_radius.x))
	if move == DROP:
		draw_circle(Vector2.ZERO, r, Color(FightPanel.GOLD, 1.0 - age), false, 9, true)
		return
	for i in 4:
		draw_arc(Vector2.ZERO, r + i * 10, t + i * 1.6, t + i * 1.6 + 4.7, 52,
				Color(FightPanel.MINT if i % 2 == 0 else FightPanel.GOLD, 1.0 - age), 11 - i * 2, true)
	draw_set_transform(Vector2.ZERO)
	for i in 18:
		var direction := Vector2.from_angle(i * TAU / 18.0) * Vector2(1, 0.58)
		draw_line(Vector2(0, -89) + direction * r * 0.69, Vector2(0, -89) + direction * r,
				Color(FightPanel.GOLD, 1.0 - age), 4, true)


func _draw_arc() -> void:
	var t: float = (get_attack_time() - current_attack.get_active_start()) / (
			current_attack.get_active_end() - current_attack.get_active_start())
	var sweep: bool = current_attack == SWEEP
	var center := Vector2(0, -95 if sweep else -102)
	var span := Vector2(1, 0.25) if sweep else Vector2(1, 0.92)
	var angle: float = t * TAU if sweep else lerpf(-1.2, 0.85, t)
	draw_set_transform(center, 0, span * Vector2(facing, 1))
	for i in 3:
		var radius: float = (136 if sweep else 105) - 9 * i
		draw_arc(Vector2.ZERO, radius, angle - (PI if sweep else 1.2), angle, 24,
				FightPanel.GOLD if i == 0 else FightPanel.MINT, (10 if sweep else 5) - i * 2, true)


func _update_ground_attack() -> void:
	if current_attack in [SWEEP, BREAKER, DRIVE, THROW, KNEE, RIPOSTE, NOVA, DROP]:
		queue_redraw()
		if current_attack == NOVA and get_attack_phase() == AttackPhase.ACTIVE and get_attack_time() - NOVA.get_active_start() < get_physics_process_delta_time():
			Sound.effect(&"quake")
	var phase: AttackPhase = get_attack_phase()
	velocity = Vector2.ZERO
	if phase == AttackPhase.STARTUP:
		_apply_step()
	elif phase == AttackPhase.ACTIVE:
		velocity.x = current_attack.lunge_speed * facing
		if current_attack == TOSS and not _released:
			_released = true
			FlyingStrike.new().launch(self, BOTTLE)
			equip(null)
	var can_chain: bool = attack_connected and _combo_index < combo.size() - 1
	if phase >= AttackPhase.RECOVERY and can_chain and _consume_attack_press():
		# Конец активного окна (или recovery) попавшего удара: сразу следующий.
		_start_combo_attack(_combo_index + 1)
	elif phase == AttackPhase.FINISHED:
		_next_combo_index = (_combo_index + 1) % combo.size() if attack_connected else 0
		stop_attack()
		_combo_idle_time = 0.0
		_set_state(State.IDLE)


func _start_combo_attack(index: int) -> void:
	_combo_index = index
	_released = false
	velocity = Vector2.ZERO
	# Развернуться можно только между ударами — в момент начала очередного.
	if not is_zero_approx(_input_move.x):
		facing = 1 if _input_move.x > 0.0 else -1
	var move: AttackData = combo[index]
	if _power:
		if index == 0:
			move = THROW if _has_grab_target() else DRIVE
		else:
			move = SWEEP if index == 1 else BREAKER
	elif weapon != null:
		move = CLUB if weapon.kind == PickupData.Kind.BATON else TOSS
	if move != combo[index]:
		# Альтернативные приёмы завершают серию.
		_combo_index = combo.size() - 1
	_step_speed = _follow_up_speed(move) if index > 0 else 0.0
	_combo_target = null
	start_attack(move)
	_apply_step()
	_set_state(State.ATTACK)


func _can_grab(foe: Actor) -> bool:
	if not foe is Enemy or foe is Commander or not foe.can_be_hit() or foe.is_airborne():
		return false
	var enemy := foe as Enemy
	return not enemy.data.has_shield or not enemy.is_facing_towards(self)


func _has_grab_target() -> bool:
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var foe := node as Enemy
		if not _can_grab(foe):
			continue
		var offset: Vector2 = foe.position - position
		if absf(offset.y) <= hitbox.depth_tolerance and offset.x * facing >= 0:
			if offset.x * facing < THROW.hitbox_rect.end.x + foe.stats.hurtbox_rect.size.x * 0.5:
				return true
	return false


func _attack_targets() -> Array[Actor]:
	var result: Array[Actor] = []
	if current_attack in [THROW, KNEE] and is_instance_valid(_held):
		result.append(_held)
		_release_grip()
		return result
	if current_attack in [TOSS, KNEE] or (current_attack == THROW and attack_connected):
		return result
	var hits := super._attack_targets()
	if current_attack != THROW:
		return hits
	var nearest: Actor
	for foe in hits:
		if not _can_grab(foe) or (foe.position.x - position.x) * facing < 0:
			continue
		if nearest == null or absf(foe.position.x - position.x) < absf(nearest.position.x - position.x):
			nearest = foe
	if nearest != null and Input.is_action_pressed("power") and not _autoplay:
		stop_attack()
		_held = nearest as Enemy
		_held.set_held(true)
		_set_state(State.GRIP)
		technique_changed.emit()
	elif nearest != null:
		result.append(nearest)
	return result


func _remember_target(attacker: Actor, target: Actor, move: AttackData, _blocked: bool) -> void:
	if attacker != self:
		return
	if not _blocked and target is Enemy and move != NOVA:
		_charge(stats.hit_energy)
	if move != current_attack:
		return
	if move == THROW and target.is_airborne():
		FlyingStrike.new().launch(self, COLLISION, target)
	elif move == CLUB and not _released:
		_released = true
		uses -= 1
		if uses <= 0:
			equip(null)
		else:
			weapon_changed.emit(weapon, uses)
	if state != State.ATTACK or not target is Enemy or not target.is_alive():
		return
	if not is_instance_valid(_combo_target) or absf(target.position.x - position.x) < absf(_combo_target.position.x - position.x):
		_combo_target = target as Enemy


func _follow_up_speed(attack: AttackData) -> float:
	if not is_instance_valid(_combo_target) or not _combo_target.is_alive():
		return 0.0
	var offset: Vector2 = _combo_target.position - position
	if absf(offset.y) > hitbox.depth_tolerance or attack.get_active_start() <= 0:
		return 0.0
	var step: float = clampf(offset.x * facing - stats.combo_spacing, 0, attack.combo_step)
	return facing * step / attack.get_active_start()


func _apply_step() -> void:
	# Последний физический такт замаха может быть неполным. Не превышаем длину шага.
	var remaining: float = current_attack.get_active_start() - get_attack_time()
	velocity.x = _step_speed * clampf(remaining / get_physics_process_delta_time(), 0.0, 1.0)


## Не даём лежащему бонусу перехватывать удар, если на линии есть доступная цель.
func _enemy_in_reach() -> bool:
	if combo.is_empty():
		return false
	var direction: int = facing if is_zero_approx(_input_move.x) else int(signf(_input_move.x))
	var attack: AttackData = CLUB if weapon != null and weapon.kind == PickupData.Kind.BATON else combo[_next_combo_index]
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var foe := node as Enemy
		if foe == null or not foe.can_be_hit():
			continue
		var offset: Vector2 = foe.position - position
		var gap: float = offset.x * direction
		var reach: float = attack.hitbox_rect.end.x + foe.stats.hurtbox_rect.size.x * 0.5
		if absf(offset.y) <= hitbox.depth_tolerance and gap >= 0.0 and gap <= reach:
			return true
	return false


## Подобрать бонус рядом (|dx| <= pickup_range_x, |dy| <= pickup_depth_tolerance).
## Возвращает true, если подобрала.
func _try_pickup() -> bool:
	var pickup: Pickup = _find_pickup_in_reach()
	if pickup == null or _enemy_in_reach():
		return false
	velocity = Vector2.ZERO
	_next_combo_index = 0
	pickup.collect(self)
	_set_state(State.PICKUP)
	return true


func _find_pickup_in_reach() -> Pickup:
	for node in get_tree().get_nodes_in_group(Pickup.GROUP):
		var pickup := node as Pickup
		if pickup == null or not pickup.is_available():
			continue
		var offset: Vector2 = pickup.global_position - global_position
		if absf(offset.x) <= stats.pickup_range_x and absf(offset.y) <= stats.pickup_depth_tolerance:
			return pickup
	return null


func _update_animation() -> ActorSprite.Shown:
	# Хитбокс у быстрого броска и броска из захвата общий, а замахи разные.
	if current_attack == THROW and reaction == Reaction.NONE:
		if is_instance_valid(_held):
			return show_animation_frame(&"heave", _attack_frame)
		if Input.is_action_pressed("power") and get_attack_phase() == AttackPhase.ACTIVE and not attack_connected:
			return show_animation_frame(&"grab", 0)
	return super._update_animation()


func _animate_behavior() -> ActorSprite.Shown:
	match state:
		State.GRIP:
			return play_animation(&"grab")
		State.DIVE:
			return show_animation_once(&"dive", _state_time)
		State.PARRY:
			if _state_time < stats.parry_window:
				return show_animation_progress(&"parry", _state_time / stats.parry_window)
			return show_animation_progress(&"deflect", (_state_time - stats.parry_window) / stats.parry_recovery)
		State.IDLE:
			if counter_left > 0:
				return show_animation_once(&"deflect", _state_time)
		State.DODGE:
			return show_animation_frame(&"pickup", 0)
		State.WALK:
			return play_walk_animation()
		State.JUMP, State.JUMP_ATTACK:
			var takeoff: bool = state == State.JUMP and not _air_attack_used and vertical_velocity > 0.0 and _state_time < JUMP_TAKEOFF_TIME
			return show_animation_frame(&"jump", 0 if takeoff else 1)
		State.LAND:
			return show_animation_frame(&"jump", 2)
		State.PICKUP:
			return show_animation_frame(&"pickup", 0)
		State.VICTORY:
			return show_animation_once(&"victory", _state_time)
	return play_animation(&"idle")


func _update_visual() -> void:
	super._update_visual()
	# Подбор: плейсхолдер приседает (у спрайта — свой кадр).
	var squash: float = 0.0
	if state == State.PICKUP and reaction == Reaction.NONE and not is_sprite_shown():
		squash = PICKUP_SQUASH * sin(PI * clampf(_state_time / maxf(stats.pickup_time, 0.001), 0.0, 1.0))
	visual.scale.y = 1.0 - squash
	_position_weapon()


func equip(item: PickupData) -> void:
	weapon = item
	uses = item.amount if item != null else 0
	_hand.queue_redraw()
	weapon_changed.emit(weapon, uses)


func _position_weapon() -> void:
	_hand.visible = (weapon != null or current_attack == CLUB) and reaction == Reaction.NONE and counter_left <= 0 and (
			state in [State.IDLE, State.WALK] or current_attack in [TOSS, CLUB])
	if not _hand.visible:
		return
	_hand.position = Vector2(33, -131)
	_hand.rotation = -1.18
	if state == State.WALK:
		_hand.position = Vector2(35 if sprite.frame in [0, 3] else 32, -130)
		_hand.rotation += sin(sprite.frame * TAU / 6.0) * 0.09
	elif current_attack != null:
		match get_attack_phase():
			AttackPhase.STARTUP:
				_hand.position = Vector2(19, -153)
				_hand.rotation = -1.29
			AttackPhase.ACTIVE:
				_hand.position = Vector2(78, -144)
				_hand.rotation = lerpf(-0.58, 0.38, (get_attack_time() - current_attack.get_active_start()) /
						(current_attack.get_active_end() - current_attack.get_active_start()))
			_:
				_hand.position = Vector2(41, -130) if sprite.frame == 2 else Vector2(38, -145)


func _draw_weapon() -> void:
	if weapon != null or current_attack == CLUB:
		StreetArt.weapon(_hand, PickupData.Kind.BATON if current_attack == CLUB else weapon.kind)


func _consume_attack_press() -> bool:
	if _attack_buffer <= 0.0:
		return false
	_attack_buffer = 0.0
	return true


func _on_landed() -> void:
	velocity = Vector2.ZERO
	if state == State.DIVE:
		_special_attack(DROP)
		Sound.effect(&"smash", -4)
		return
	if state == State.JUMP_ATTACK:
		stop_attack()
	if state == State.JUMP or state == State.JUMP_ATTACK:
		_set_state(State.LAND)


func _on_hit_taken() -> void:
	_set_state(State.IDLE)
	_parry_pressed = false
	_nova_pressed = false
	counter_left = 0
	_release_grip()
	_combo_target = null
	_dodge_pressed = false
	_jump_pressed = false
	queue_redraw()
	_victory_wait = 0.0
	_next_combo_index = 0
	_attack_buffer = 0.0


func _on_death_finished() -> void:
	# Героиня не исчезает: остаётся лежать, игра узнаёт о смерти через шину.
	Events.player_died.emit()


func _on_segment_cleared(_index: int) -> void:
	if is_alive():
		_victory_wait = VICTORY_WAIT_TIME


func _on_health_changed(current: int, maximum: int) -> void:
	print("Героиня: HP %d/%d" % [current, maximum])


func _on_died() -> void:
	equip(null)
	print("Героиня погибла")


func _on_god_mode_changed(is_on: bool) -> void:
	immortal = is_on


func _on_revive_requested() -> void:
	if not is_alive():
		respawn()


func respawn() -> void:
	_set_state(State.IDLE)
	_dodge_pressed = false
	_dodge_left = 0.0
	dodge_changed.emit(1.0)
	_state_time = 0.0
	_attack_buffer = 0.0
	_jump_pressed = false
	_next_combo_index = 0
	_air_attack_used = false
	_victory_wait = 0.0
	revive(position, Game.RULES.respawn_protection)
	Sound.effect(&"revive", -3)


func _walk_from_input() -> void:
	velocity = Vector2(_input_move.x * stats.walk_speed_x, _input_move.y * stats.walk_speed_y)
	if not is_zero_approx(_input_move.x):
		facing = 1 if _input_move.x > 0.0 else -1


func _set_state(new_state: State) -> void:
	if new_state == state:
		return
	if state in [State.ATTACK, State.DODGE, State.PARRY]:
		queue_redraw()
	state = new_state
	_state_time = 0.0


# --- Бот (--autoplay) --------------------------------------------------------

## Задаёт _input_move и _jump_pressed; возвращает, нажат ли attack в этот кадр.
func _read_bot_input(delta: float) -> bool:
	_bot_time += delta
	_bot_jump_timer -= delta
	_bot_attack_timer -= delta
	for node in get_tree().get_nodes_in_group("blast_zones"):
		var blast := node as BlastZone
		if blast.threatens(global_position):
			_input_move = Vector2.DOWN if position.y < walk_bounds.get_center().y else Vector2.UP
			if _dodge_left <= 0 and state in [State.IDLE, State.WALK, State.ATTACK]:
				_dodge_pressed = true
				_dodge_direction = _input_move
			_attack_buffer = 0
			return false
	var target: Actor = _find_bot_target()
	if target == null:
		var pickup: Pickup = _find_bot_pickup()
		if pickup != null:
			return _bot_go_to_pickup(pickup)
		var index: int = int(_bot_time / BOT_MOVE_PERIOD) % BOT_MOVES.size()
		_input_move = BOT_MOVES[index].normalized()
		return false
	if state == State.JUMP:
		return height >= BOT_AIR_ATTACK_HEIGHT
	var offset: Vector2 = target.global_position - global_position
	if target is Enemy and target.can_be_hit() and Game.energy >= stats.max_energy and state in [State.IDLE, State.WALK]:
		if (offset / NOVA.ground_radius).length_squared() < 0.7 and not target.is_airborne():
			_nova_pressed = true
			return false
	var side: float = 1.0 if offset.x >= 0.0 else -1.0
	var in_range: bool = absf(offset.x) <= BOT_ATTACK_RANGE_X and absf(offset.y) <= BOT_DEPTH_TOLERANCE
	if not in_range:
		var to_spot := Vector2(offset.x - side * BOT_STAND_DISTANCE, offset.y)
		_input_move = Vector2(clampf(to_spot.x / 40.0, -1.0, 1.0), clampf(to_spot.y / 20.0, -1.0, 1.0)).limit_length(1.0)
		return false
	# Рядом с целью: почти стоим, но смотрим на неё.
	_input_move = Vector2(side * 0.05, 0.0)
	if _bot_jump_timer <= 0.0 and state != State.ATTACK:
		_bot_jump_timer = BOT_JUMP_PERIOD
		_jump_pressed = true
		return false
	if _bot_attack_timer <= 0.0:
		_bot_attack_timer = BOT_ATTACK_PERIOD
		return true
	return false


## Бот: подойти к бонусу и нажать attack, когда он в досягаемости.
func _bot_go_to_pickup(pickup: Pickup) -> bool:
	var offset: Vector2 = pickup.global_position - global_position
	var in_reach: bool = absf(offset.x) <= stats.pickup_range_x * 0.6 and absf(offset.y) <= BOT_DEPTH_TOLERANCE
	if in_reach:
		_input_move = Vector2.ZERO
		if _bot_attack_timer <= 0.0:
			_bot_attack_timer = BOT_ATTACK_PERIOD
			return true
		return false
	_input_move = Vector2(clampf(offset.x / 40.0, -1.0, 1.0), clampf(offset.y / 20.0, -1.0, 1.0)).limit_length(1.0)
	return false


## Ближайший бонус на экране.
func _find_bot_pickup() -> Pickup:
	var view: Rect2 = StreetCamera.get_visible_world_rect(get_viewport()).grow(-BOT_VIEW_MARGIN)
	var best: Pickup = null
	var best_distance: float = INF
	for node in get_tree().get_nodes_in_group(Pickup.GROUP):
		var pickup := node as Pickup
		if pickup == null or not pickup.is_available() or not view.has_point(pickup.global_position):
			continue
		var distance: float = global_position.distance_squared_to(pickup.global_position)
		if distance < best_distance:
			best_distance = distance
			best = pickup
	return best


## Ближайший живой боец другой команды (враг или предмет) на экране.
## Цели за кадром бот не замечает — без них идёт вправо по маршруту.
func _find_bot_target() -> Actor:
	var view: Rect2 = StreetCamera.get_visible_world_rect(get_viewport()).grow(BOT_VIEW_MARGIN)
	var best: Actor = null
	var best_distance: float = INF
	for node in get_tree().get_nodes_in_group("actors"):
		var actor := node as Actor
		if actor == null or actor == self or actor.team == team:
			continue
		if actor is Specialist and (actor as Specialist).data.perch_height > 0 and actor.is_airborne():
			continue
		if not actor.is_alive() or not actor.visible or not view.has_point(actor.global_position):
			continue
		var distance: float = global_position.distance_squared_to(actor.global_position)
		if distance < best_distance:
			best_distance = distance
			best = actor
	return best
