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
	super._physics_process(delta)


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
	if _display != null:
		# Пустая рама остаётся на улице, стекло осыпается отдельно.
		reaction = Reaction.DEAD
		visual.position = Vector2.ZERO
		_flash_material.set_shader_parameter("flash_amount", 0.0)
		hurtbox.collision_layer = 0
		set_physics_process(false)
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
