class_name Breakable
extends Actor
## Разрушаемый предмет улицы (газетный автомат, мусорный бак). Тип целиком
## задаётся PropData (data/props/*.tres); сцена общая — scenes/props/breakable.tscn.
##
## Наследует Actor, чтобы стоять в World с y-сортировкой, иметь тень, хёртбокс
## на слое врагов (бьёт только героиня), хитстоп, вспышку и подпись отладки.
## Каждый удар снимает одну единицу прочности (урон атаки не важен) и считается
## попаданием — серия героини продолжается. На последнем ударе на месте предмета
## появляется случайный бонус из data.drops, а сам предмет отлетает (реакция DEAD),
## мигает и исчезает.
## Если у PropData есть картинка (texture_path) — вместо прямоугольника спрайт; при разрушении
## он меняется на broken_texture_path. Вспышка удара — общий шейдер бойцов (Actor).

const GROUP: StringName = &"breakables"
## Тряска при ударе: длительность, с, и размах, px.
const SHAKE_TIME: float = 0.18
const SHAKE_AMPLITUDE: float = 5.0

## Тип предмета. Задаётся до добавления в дерево.
@export var data: PropData
## Сцена бонуса (scenes/props/pickup.tscn).
@export var pickup_scene: PackedScene

## Оставшаяся прочность (ударов до разрушения).
var durability: int = 0

var _shake_time: float = 0.0
## Спрайт предмета (null — плейсхолдер-прямоугольник).
var _sprite: Sprite2D
var _display: Node2D
var _wire: Node2D
var _cycle: float
var _shocked: Array[Actor] = []


func _ready() -> void:
	if data == null:
		push_error("%s: не задан data (PropData)" % name)
		data = PropData.new()
	stats = data
	placeholder_color = data.placeholder_color
	team = Team.ENEMY
	shadow_radius = Vector2(data.body_size.x * 0.6, 10.0)
	super._ready()
	add_to_group(GROUP)
	durability = data.hits_to_break
	health = durability
	_apply_size()
	_setup_sprite()
	if data.prop_type == "fence":
		_wire = Node2D.new()
		add_child(_wire)
		_wire.draw.connect(_draw_wire)
		Events.duel_started.connect(_power_off)
	if data.prop_type == "window":
		_display = Node2D.new()
		visual.add_child(_display)
		add_to_flash_material(_display)
		_display.draw.connect(_draw_display)
		body.hide()
	elif data.prop_type in ["locker", "cooler"]:
		var badge := Node2D.new()
		visual.add_child(badge)
		badge.position = Vector2(0, -data.body_size.y * 0.45)
		badge.draw.connect(_draw_badge.bind(badge))
		died.connect(badge.hide)
	if data.prop_type == "supplies":
		var mark := Node2D.new()
		visual.add_child(mark)
		mark.position = Vector2(-3, -data.body_size.y * 0.48)
		mark.draw.connect(_draw_aid.bind(mark))
		died.connect(mark.hide)


func _draw_badge(mark: Node2D) -> void:
	mark.draw_circle(Vector2.ZERO, 23, FightPanel.INK)
	mark.draw_arc(Vector2.ZERO, 22, 0, TAU, 32, FightPanel.GOLD, 2, true)
	mark.draw_set_transform(Vector2(-12, 8), -0.63, Vector2.ONE * 0.48)
	StreetArt.weapon(mark, data.drops[0].kind)


func _draw_display() -> void:
	StreetArt.display_case(_display, durability)


func _draw_aid(mark: Node2D) -> void:
	mark.draw_rect(Rect2(-16, -16, 32, 32), Color("#11202a"))
	mark.draw_rect(Rect2(-14, -14, 28, 28), FightPanel.MINT)
	mark.draw_rect(Rect2(-9, -3, 18, 6), FightPanel.INK)
	mark.draw_rect(Rect2(-3, -9, 6, 18), FightPanel.INK)


func get_state_name() -> String:
	return "%s %d/%d" % [data.prop_type, durability, data.hits_to_break]


## Удар по предмету: минус единица прочности, на последнем — разрушение.
func take_hit(attack: AttackData, attacker: Actor) -> HitResult:
	if not can_be_hit():
		return HitResult.IGNORED
	if attack.name in ["blast", "collision"] and data.hazard != null:
		durability = 0
	else:
		durability -= 1
	if _display != null:
		_display.queue_redraw()
	health = maxi(durability, 0)
	health_changed.emit(health, data.hits_to_break)
	freeze(attack.hitstop)
	_start_flash(FLASH_COLOR, attack.hitstop)
	_shake_time = SHAKE_TIME
	if durability <= 0:
		_break_apart(attacker)
	return HitResult.HIT


func _physics_process(delta: float) -> void:
	_shake_time = maxf(_shake_time - delta, 0.0)
	if _wire != null and _wire.visible and is_alive():
		_electrify(delta)
	super._physics_process(delta)


func _power_off(_segment: int) -> void:
	_wire.hide()


func _electrify(delta: float) -> void:
	var move: AttackData = data.hazard
	if not StreetCamera.get_visible_world_rect(get_viewport()).grow(move.ground_radius.x).has_point(global_position):
		_cycle = 0.0
		_shocked.clear()
		return
	_cycle += delta
	if _cycle >= move.get_total_time():
		_cycle = 0.0
		_shocked.clear()
	_wire.queue_redraw()
	if _cycle < move.get_active_start() or _cycle >= move.get_active_end():
		return
	for node in get_tree().get_nodes_in_group("actors"):
		var target := node as Actor
		if target == null or target is Breakable or target in _shocked:
			continue
		if target.is_airborne() or not target.can_be_hit():
			continue
		var offset := (target.global_position - global_position).abs()
		if offset.x <= move.ground_radius.x and offset.y <= move.ground_radius.y:
			_shocked.append(target)
			target.take_stage_hit(move, global_position.x)
			Sound.effect(&"zap", -4)


func _draw_wire() -> void:
	var move := data.hazard
	if _cycle >= move.get_active_end():
		return
	var live: bool = _cycle >= move.get_active_start()
	var size := move.ground_radius
	var color := Color("#54f2ff") if live else FightPanel.GOLD
	_wire.draw_rect(Rect2(-size, size * 2), Color(color, 0.26))
	_wire.draw_rect(Rect2(-size, size * 2), color, false, 2)
	var k: float = minf(1, _cycle / move.get_active_start())
	_wire.draw_line(Vector2(-size.x, -118), Vector2(lerpf(-size.x, size.x, k), -118), color, 5)
	if live:
		for i in 4:
			var path := PackedVector2Array()
			for j in 25:
				path.append(Vector2((j - 12) * 9, -23 - i * 25 + sin(_cycle * 84 + j * 37 + i) * 12))
			_wire.draw_polyline(path, color, 6)
			_wire.draw_polyline(path, Color.WHITE, 2)


func _update_visual() -> void:
	super._update_visual()
	var k: float = _shake_time / SHAKE_TIME
	visual.position.x = sin(_shake_time * 90.0) * SHAKE_AMPLITUDE * k
	facing_mark.visible = false
	if _sprite != null or _display != null:
		# Картинка предмета вместо прямоугольника (Actor включает Body, когда нет SpriteFrames).
		body.visible = false


func _break_apart(attacker: Actor) -> void:
	_spawn_drop()
	if _display != null or data.prop_type in ["car", "barrel", "fence"]:
		reaction = Reaction.DEAD
		visual.position = Vector2.ZERO
		_flash_material.set_shader_parameter("flash_amount", 0.0)
		hurtbox.collision_layer = 0
		set_physics_process(false)
		match data.prop_type:
			"barrel":
				BlastZone.new().arm(self, data.hazard, position)
			"fence":
				_wire.hide()
				visual.hide()
				shadow.hide()
				Sound.effect(&"shield")
				queue_free()
			"car":
				_set_sprite_texture(load(data.broken_texture_path) as Texture2D)
				Events.glass_broken.emit(global_position - Vector2(0, 80), data.body_size.x)
			_:
				Events.glass_broken.emit(global_position - Vector2(0, 110), data.body_size.x)
		died.emit()
		return
	if _sprite != null and ResourceLoader.exists(data.broken_texture_path):
		_set_sprite_texture(load(data.broken_texture_path) as Texture2D)
	var away: float = 1.0 if global_position.x >= attacker.global_position.x else -1.0
	facing = -int(away)
	_start_fall(away * 120.0, Reaction.DEAD)
	died.emit()
	print("Разбит предмет: %s" % data.prop_type)


func _spawn_drop() -> void:
	if data.drops.is_empty() or pickup_scene == null:
		return
	var pickup := pickup_scene.instantiate() as Pickup
	pickup.data = data.drops.pick_random()
	pickup.position = position
	get_parent().add_child(pickup)


## Плейсхолдер и хёртбокс под размер предмета (хёртбокс — в рост бойца, см. hurtbox_height).
func _apply_size() -> void:
	var size: Vector2 = data.body_size
	body.position = Vector2(-size.x * 0.5, -size.y)
	body.size = size
	var hurt_height: float = maxf(data.hurtbox_height, size.y)
	_apply_hurtbox_rect(Rect2(-size.x * 0.5, -hurt_height, size.x, hurt_height))


## Спрайт вместо прямоугольника, если картинка предмета есть.
func _setup_sprite() -> void:
	if data.texture_path.is_empty() or not ResourceLoader.exists(data.texture_path):
		return
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.centered = false
	visual.add_child(_sprite)
	add_to_flash_material(_sprite)
	_set_sprite_texture(load(data.texture_path) as Texture2D)
	body.visible = false


## Картинка по высоте body_size.y, опора — низ по центру.
func _set_sprite_texture(texture: Texture2D) -> void:
	if texture == null:
		return
	_sprite.texture = texture
	var k: float = data.body_size.y / float(texture.get_height())
	_sprite.scale = Vector2(k, k)
	_sprite.offset = Vector2(-texture.get_width() * 0.5, -texture.get_height())
