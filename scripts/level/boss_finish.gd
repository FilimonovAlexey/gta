class_name BossFinish
extends CanvasLayer
## Нокаут уже засчитан боевой системой. Здесь только постановка последнего удара.
## Время локальное, Esc останавливает и камеру, и анимации.

const STYLE: ImpactStyle = preload("res://data/impacts.tres")
const INK := FightPanel.INK
const GOLD := FightPanel.GOLD
const MINT := FightPanel.MINT
const PINK := FightPanel.PINK
const PAPER := FightPanel.PAPER
const WORDS := {"warden": "KRAK!", "bolt": "BAM!", "marsh": "POW!", "vega": "WHAM!", "boss": "K.O.!"}

var _camera: BeatCamera
var _hud: LevelHud
var _hero: Player
var _boss: Commander
var _overlay := Node2D.new()
var _hero_start: Vector2
var _boss_start: Vector2
var _hero_lift: float
var _boss_lift: float
var _id: String
var _move: StringName
var _side: int
var _hero_layer: int
var _range: float
var _distance: float
var _opening: float
var _impact: float
var _duration: float
var _elapsed: float
var _intensity: float
var _burst: float
var _focus: Vector2
var _first_hit: bool
var _connected: bool
var _released: bool
var _done: bool


func play(hero: Player, opponent: Commander, camera: BeatCamera, hud: LevelHud, attack: AttackData) -> void:
	layer = 4
	_hero = hero
	_boss = opponent
	_camera = camera
	_hud = hud
	_hero_start = hero.global_position
	_boss_start = opponent.global_position
	_hero_lift = hero.height
	_boss_lift = opponent.height
	_id = opponent.data.enemy_type
	_side = 1 if _boss_start.x >= _hero_start.x else -1
	_range = absf(_boss_start.x - _hero_start.x)
	_move = &"last_kick" if _id in ["bolt", "vega"] else &"last_fist"
	if _range > STYLE.approach_limit or attack.name in ["nova", "bottle", "collision"]:
		_move = &"nova"
	_distance = STYLE.kick_distance if _move == &"last_kick" else STYLE.fist_distance
	_opening = STYLE.rook_opener_time if _id == "boss" and _move != &"nova" else 0.0
	_impact = _opening + STYLE.windup_time
	_duration = _impact + STYLE.contact_hold + STYLE.pullback_time
	hero.begin_closeup()
	opponent.begin_closeup()
	_hero_layer = hero.visual.z_index
	hero.visual.z_index = _hero_layer + 1
	hero.facing = _side
	opponent.facing = -_side
	if hud != null:
		hud.cinematic = true
		hud.hide_banner()
		hud.hide()
	add_child(_overlay)
	_overlay.draw.connect(_draw_panel)
	Sound.effect(&"swing", -2)
	_step()


func _physics_process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	var skip: bool = _elapsed >= STYLE.contact_hold and Input.is_action_just_pressed("jump") and (
			Engine.get_physics_frames() > Game.menu_closed_frame + 1 and not OS.get_cmdline_user_args().has("--autoplay"))
	if skip or _elapsed >= _duration or not is_instance_valid(_boss) or not is_instance_valid(_hero):
		_finish()
		return
	_step()


func _step() -> void:
	var at: float = _elapsed - _impact
	var recover: float = clampf((at - STYLE.contact_hold) / STYLE.pullback_time, 0, 1)
	var opening: bool = _elapsed < _opening
	var clip: StringName = &"last_kick" if opening else _move
	var first_contact: float = _opening * 0.58
	var charge: float = _elapsed / first_contact if opening else (_elapsed - _opening) / STYLE.windup_time
	var recoil: float = maxf(0, (_elapsed - first_contact) / (_opening - first_contact)) if opening else recover
	var approach: float = smoothstep(0.0, 0.9, charge)
	var reach: float = STYLE.kick_distance if opening else _distance
	var previous: float = STYLE.kick_distance if not opening and _opening > 0 else _range
	if _move != &"nova" and not _released:
		# Подшагиваем к месту контакта, не выводя опорные точки за границы арены.
		var gap: float = lerpf(previous, reach, approach)
		var aim := Vector2(_boss_start.x - _side * gap, _boss_start.y)
		aim.y = lerpf(_hero_start.y, aim.y, smoothstep(0.0, STYLE.windup_time, _elapsed))
		_hero.global_position = aim.clamp(_hero.walk_bounds.position, _hero.walk_bounds.end)
		_boss.global_position.x = clampf(_hero.global_position.x + _side * gap, _boss.walk_bounds.position.x, _boss.walk_bounds.end.x)
	var lift: float = _hero_lift * (1 - smoothstep(0, STYLE.windup_time, _elapsed))
	var frame: int = _pose(clip, charge, recoil)
	if clip == &"last_fist" and frame in [5, 6]:
		lift += 16 if frame == 5 else 7
	_hero.pose_closeup(clip, frame, lift)
	var last: float = at if at >= 0 else (_elapsed - first_contact if _opening > 0 else -1.0)
	_burst = 1 - smoothstep(0.0, STYLE.contact_hold * 1.65, last) if last >= 0 else 0.0
	if _opening > 0 and not _first_hit and _elapsed >= first_contact:
		_first_hit = true
		_strike("BAM!", false)
	if not _connected and at >= 0:
		_connected = true
		_strike(WORDS.get(_id, "K.O.!"), true)
	if not _released:
		var hanging: float = _boss_lift * (1 - smoothstep(0.0, STYLE.windup_time, _elapsed))
		if opening and _first_hit:
			hanging += 13 * sin(PI * recoil)
		if clip == &"last_fist" and _connected:
			hanging += (_boss.data as CommanderData).finish_lift
			_boss.visual.rotation = -_side * 0.13
		_boss.pose_closeup(&"hurt" if _first_hit or _connected else &"idle", 0, hanging, 0.42 * pow(_burst, 8))
		if at >= STYLE.contact_hold:
			_release_boss()
	var zoom_in: float = smoothstep(0.0, STYLE.windup_time * 0.91, _elapsed)
	_intensity = zoom_in * (1.0 - smoothstep(0.21, 1, recover))
	_focus_camera(clip)
	_overlay.queue_redraw()


func _pose(clip: StringName, charge: float, recoil: float) -> int:
	if clip == &"nova":
		return int(charge * 7) if charge < 1 else mini(11, 7 + int(recoil * 6))
	if charge < 1:
		return mini(3, int(charge * 4))
	return mini(7, 4 + int(recoil * 4.8))


func _focus_camera(clip: StringName) -> void:
	var a: Vector2 = _hero.global_position
	var b: Vector2 = _boss.global_position
	var center: Vector2 = a.lerp(b, 0.5) - Vector2(0, 105)
	var peak: float = STYLE.close_zoom
	if _id == "boss":
		peak = lerpf(peak, STYLE.rook_zoom, smoothstep(_opening, _impact, _elapsed))
	# Дальний бросок бутылки тоже попадает в кадр.
	peak = minf(peak, _camera.get_half_size().x * 2.0 / (absf(a.x - b.x) + 252.0))
	_camera.frame_action(center, lerpf(1.0, maxf(1.0, peak), _intensity))
	_camera.force_update_scroll()
	var contact := Vector2(-8 * _side, -132)
	if clip == &"last_fist":
		contact = Vector2(-6 * _side, -181)
	elif clip == &"last_kick":
		contact = Vector2(1 * _side, -147)
	_focus = (_boss.get_global_transform_with_canvas() * contact).clamp(Vector2(60, 91), Vector2(1220, 619))


func _strike(word: String, last: bool) -> void:
	_camera.shake(STYLE.knockout if last else STYLE.impact, STYLE.shake_duration)
	Sound.effect(&"finish" if last else &"smash")
	_burst = 1.0
	var bubble := ComicImpact.new()
	add_child(bubble)
	# Надпись со свободного края кадра, за пределами обеих лицевых зон.
	var a := _hero.get_global_transform_with_canvas().origin.x
	var b := _boss.get_global_transform_with_canvas().origin.x
	var left: float = minf(a, b)
	var right: float = maxf(a, b)
	var screen_side: int = _side
	if (screen_side > 0 and right > 810) or (screen_side < 0 and left < 470):
		screen_side = -1 if left > 1280 - right else 1
	var x: float = (right + 321) if screen_side > 0 else (left - 321)
	var anchor := Vector2(clampf(x, 205, 1075), clampf(_focus.y - 38, 202, 420))
	# На дальнем плане надпись помещается в просвет между бойцами.
	if left < 470 and right > 810:
		anchor = Vector2((left + right) * 0.5, clampf(_focus.y + 183, 414, 532))
	bubble.pop(word, anchor, GOLD if last else MINT, STYLE.word_duration if last else STYLE.contact_hold * 2, 1.22 if last else 0.86, screen_side)


func _release_boss() -> void:
	if _released or not is_instance_valid(_boss):
		return
	_released = true
	_boss.height = maxf(0, -_boss.visual.position.y)
	_boss.visual.rotation = 0.0
	_boss.velocity = Vector2(STYLE.finish_launch.x * _side, 0)
	_boss.vertical_velocity = STYLE.finish_launch.y
	_boss.end_closeup()


func _finish() -> void:
	_done = true
	_release_boss()
	if is_instance_valid(_hero):
		_hero.visual.z_index = _hero_layer
		_hero.end_closeup()
	if is_instance_valid(_camera):
		_camera.reset_lens()
		_camera.force_update_scroll()
	if is_instance_valid(_hud):
		_hud.cinematic = false
		_hud.show()
	queue_free()


func _draw_panel() -> void:
	var k: float = _intensity
	if k < 0.002:
		return
	# Лучи тянутся от краёв кадра. В середине остаются силуэты бойцов.
	for i in 53:
		var direction := Vector2.from_angle(TAU * i / 53)
		var normal := direction.orthogonal()
		var end := _focus + direction * 1470
		var inner: float = 295 + (i * 79) % 360 - _burst * 147
		var size: float = 7.0 + (i * 11) % 36
		var tint := PAPER if i % 4 == 1 else INK
		_overlay.draw_colored_polygon(PackedVector2Array([end + size * normal, _focus + direction * inner,
				end - size * normal]), Color(tint, k * (0.37 + _burst * 0.4)))
	if _move == &"nova":
		_draw_wave()
	if _burst > 0.01:
		_draw_flash(_burst)
	var border: float = 51 * k
	_overlay.draw_rect(Rect2(0, 0, 1280, border), INK)
	_overlay.draw_rect(Rect2(0, 720 - border, 1280, border), INK)
	for j in 2:
		var edge: float = border - 3 if j == 0 else 720 - border
		_overlay.draw_rect(Rect2(0, edge, 1280, 3), Color(PINK, k))
	if k > 0.76:
		var tint := Color(PAPER, smoothstep(0.76, 1.0, k))
		_overlay.draw_string(FightPanel.TITLE, Vector2(33, 33), tr("FINAL BLOW"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(GOLD, tint.a))
		_overlay.draw_string(FightPanel.TITLE, Vector2(797, 33), tr((_boss.data as CommanderData).display_name), HORIZONTAL_ALIGNMENT_RIGHT, 450, 26, tint)
		var key: String = "K" if Input.get_connected_joypads().is_empty() else "A"
		_overlay.draw_string(FightPanel.LABEL, Vector2(1032, 702), key + "   " + tr("SKIP"), HORIZONTAL_ALIGNMENT_RIGHT, 215, 19, tint)


## Дуга связывает движение рук и вспышку на расстоянии. Она доходит
## до цели ровно на ударном кадре, не создавая второго хитбокса.
func _draw_wave() -> void:
	var t: float = (_elapsed - _impact) / STYLE.contact_hold
	if t < -1.0 or t > 1.5:
		return
	var origin: Vector2 = _hero.get_global_transform_with_canvas() * Vector2(0, -110)
	var travel := _focus - origin
	var angle := travel.angle()
	var reach := travel.length()
	var radius := lerpf(minf(78, reach), reach, clampf(1 + t, 0, 1)) + 175 * maxf(t, 0)
	var alpha := smoothstep(-1, -0.62, t) * (1 - smoothstep(0, 1.5, t))
	var span: float = minf(1.38, 280 / maxf(1, radius))
	for i in 3:
		var r := radius - 18 * i
		if r < 5:
			continue
		var tint := MINT if i != 1 else GOLD
		_draw_wave_arc(origin, r, angle, span * (1 - i * 0.16), Color(tint, alpha))
	for i in 13:
		var direction := Vector2.from_angle(angle + span * (i - 6) / 6)
		var tail := maxf(32, radius - 36 - (i * 41) % 83)
		if radius > tail:
			_overlay.draw_line(origin + direction * tail, origin + direction * radius, Color(PAPER, alpha), 3.0, true)


func _draw_wave_arc(origin: Vector2, radius: float, angle: float, span: float, tint: Color) -> void:
	_overlay.draw_arc(origin, radius, angle - span, angle + span, 48, Color(INK, tint.a * 0.6), 13.0, true)
	_overlay.draw_arc(origin, radius, angle - span, angle + span, 48, tint, 7.0, true)


func _draw_flash(k: float) -> void:
	for i in 19:
		var d := Vector2.from_angle(TAU * i / 19)
		var p: Vector2 = _focus + d * (25 + 87 * (1 - k))
		var tip: Vector2 = p + d * (54 + (i * 39) % 95) * k
		var side: Vector2 = d.orthogonal() * (6 + (i * 19) % 12) * k
		_overlay.draw_colored_polygon(PackedVector2Array([p - side, p + side, tip]), Color(PINK if i % 2 else GOLD, k))
	_overlay.draw_circle(_focus, 37 * k, Color(PAPER, k))
	_overlay.draw_circle(_focus, 129 - 74 * k, Color(PAPER, k), false, 6, true)
