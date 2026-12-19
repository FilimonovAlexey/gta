class_name FlyingStrike
extends Node2D
## Отдельный хитбокс летящего тела или бутылки. Урон записывается бросившему.
## Высота меняется отдельно от глубины, как у Actor.

var _source: Actor
var _body: Actor
var _box := Hitbox.new()
var _attack: AttackData
var _time: float
var _side: int
var _height: float
var _bottle: bool


func launch(source: Actor, attack: AttackData, body: Actor = null) -> void:
	_source = source
	_attack = attack
	_side = source.facing
	_body = body
	_bottle = body == null
	position = source.position + Vector2(50 * _side, 0) if _bottle else body.position
	_height = 132 if _bottle else body.height
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	_box.add_child(shape)
	_box.collision_mask = Actor.LAYER_ENEMY_HURTBOX
	add_child(_box)
	source.get_parent().add_child(self)
	_box.actor = source
	_box.position.y = -_height
	_box.activate(attack, _side)


func _physics_process(delta: float) -> void:
	_time += delta
	if _bottle:
		position.x += _attack.lunge_speed * _side * delta
		# Высота точно равна нулю в конце полёта.
		var t: float = _time / _attack.flight_time
		_height = (1.0 - t) * (132.0 + _attack.launch_speed * _time)
		if t >= 1.0:
			_shatter()
			return
	else:
		if not is_instance_valid(_body) or not _body.is_airborne():
			queue_free()
			return
		position = _body.position
		_height = _body.height
	_box.position.y = -_height
	queue_redraw()
	var hits := _box.collect_hits()
	if _bottle and hits.size() > 1:
		hits.sort_custom(_nearer)
	for target in hits:
		if target == _body:
			continue
		var result := target.take_hit(_attack, _source)
		if result != Actor.HitResult.IGNORED:
			Events.hit_landed.emit(_source, target, _attack, result == Actor.HitResult.BLOCKED)
			if _bottle:
				_shatter()
				return


func _nearer(a: Actor, b: Actor) -> bool:
	return a.position.x * _side < b.position.x * _side


func _shatter() -> void:
	Events.glass_broken.emit(global_position - Vector2(0, _height), 36.0)
	queue_free()


func _draw() -> void:
	if not _bottle:
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.25))
	draw_circle(Vector2.ZERO, 20, Color(0, 0, 0, 0.36))
	draw_set_transform(Vector2(0, -_height))
	draw_line(Vector2(-_side * 62, 0), Vector2.ZERO, Color(StreetArt.MINT, 0.5), 6, true)
	var angle: float = _side * _time * TAU * 2.5
	draw_set_transform(Vector2(0, -_height) - Vector2.from_angle(angle) * 22.0, angle)
	StreetArt.weapon(self, PickupData.Kind.BOTTLE)
