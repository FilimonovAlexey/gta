class_name LevelHud
extends CanvasLayer
## Полосы состояния, рисованные титры и направление движения.
## CanvasLayer отделяет интерфейс от камеры и сортировки по глубине.

const FONT := FightPanel.TITLE
const INK := FightPanel.INK
const GOLD := FightPanel.GOLD
const PINK := FightPanel.PINK

var _banner := Node2D.new()
var _go := Node2D.new()
var _title: String
var _subtitle: String
var _banner_tween: Tween
var _go_tween: Tween
var _tips: Node2D


func _ready() -> void:
	_banner.position = Vector2(640, 191)
	_banner.rotation = deg_to_rad(-4.0)
	_banner.draw.connect(_draw_banner)
	add_child(_banner)
	_go.draw.connect(_draw_go)
	add_child(_go)
	hide_go()
	hide_banner()


func setup(data: LevelData, player: Player) -> void:
	Game.profile.earned.connect(_on_earned)
	var panel := FightPanel.new()
	add_child(panel)
	panel.setup(data, player)
	if not data.display_name.is_empty():
		flash_banner(data.display_name, LevelDirector.TITLE_TIME, "STAGE  %02d" % (Game.level_index + 1))
	if Game.level_index == 0 and not OS.get_cmdline_user_args().has("--autoplay"):
		_tips = Node2D.new()
		_tips.position = Vector2(750, 678)
		_tips.draw.connect(_draw_tips)
		add_child(_tips)
		set_process_unhandled_input(true)
	else:
		set_process_unhandled_input(false)


func _on_earned(index: int) -> void:
	var toast := Node2D.new()
	toast.position = Vector2(1500, 625)
	add_child(toast)
	toast.draw.connect(_draw_award.bind(toast, index))
	var tween := create_tween()
	tween.tween_property(toast, "position:x", 962.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.8)
	tween.tween_property(toast, "modulate:a", 0.0, 0.25)
	tween.tween_callback(toast.queue_free)


func _draw_award(n: Node2D, index: int) -> void:
	n.draw_rect(Rect2(4, 5, 288, 68), PINK)
	n.draw_rect(Rect2(0, 0, 288, 68), INK)
	n.draw_rect(Rect2(0, 0, 6, 68), GOLD)
	var suit: int = BrawlProfile.REQUIREMENTS.find(index)
	var sub: String = "OUTFIT   /   " + BrawlProfile.SUITS[suit] if suit > 0 else "ACHIEVEMENT UNLOCKED"
	n.draw_string(FightPanel.LABEL, Vector2(20, 25), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, FightPanel.MINT)
	n.draw_string(FONT, Vector2(19, 55), BrawlProfile.ACHIEVEMENTS[index][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 29, GOLD)


func show_go() -> void:
	hide_go()
	_go.position = Vector2(1154, 139)
	_go.show()
	_go_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_go_tween.tween_property(_go, "position:x", 1178.0, 0.32)
	_go_tween.tween_property(_go, "position:x", 1154.0, 0.32)


func hide_go() -> void:
	if _go_tween != null:
		_go_tween.kill()
	_go.hide()


func is_go_visible() -> bool:
	return _go.visible


func show_banner(text: String, subtitle: String = "") -> void:
	hide_banner()
	_title = text
	_subtitle = subtitle
	_banner.modulate.a = 1.0
	_banner.position.x = 480
	_banner.scale = Vector2(0.62, 0.62)
	_banner.show()
	_banner.queue_redraw()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "position:x", 640.0, 0.19).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_banner_tween.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func flash_banner(text: String, time: float, subtitle: String = "") -> void:
	show_banner(text, subtitle)
	_banner_tween.tween_interval(maxf(0.0, time - 0.44))
	_banner_tween.tween_property(_banner, "position:x", 890.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_banner_tween.parallel().tween_property(_banner, "modulate:a", 0.0, 0.22)
	_banner_tween.tween_callback(_banner.hide)


func hide_banner() -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	_banner.hide()


func _draw_banner() -> void:
	var half: float = ceilf(FONT.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 82).x * 0.5)
	var edge: float = half + 30.0
	# Мазок и смещённая тень, как в печатном комиксе.
	_banner.draw_colored_polygon(PackedVector2Array([Vector2(-edge - 40, 40), Vector2(edge + 46, -25),
			Vector2(edge - 6, 3), Vector2(edge + 11, 32), Vector2(-edge, 52)]), PINK)
	_banner.draw_colored_polygon(PackedVector2Array([Vector2(-edge - 60, -29), Vector2(edge + 43, -41),
			Vector2(edge, -12), Vector2(edge + 21, -13), Vector2(edge - 21, 33),
			Vector2(-edge - 54, 37), Vector2(-edge, 15), Vector2(-edge - 39, 13),
			Vector2(-edge - 6, -21)]), INK)
	var pos := Vector2(-half, 26)
	_banner.draw_string(FONT, pos + Vector2(3, 4), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 82, PINK)
	_banner.draw_string(FONT, pos, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 82, FightPanel.PAPER)
	if not _subtitle.is_empty():
		_banner.draw_colored_polygon(PackedVector2Array([Vector2(-56, -63), Vector2(65, -63),
				Vector2(55, -30), Vector2(-66, -30)]), GOLD)
		_banner.draw_string(FONT, Vector2(-60, -38), _subtitle, HORIZONTAL_ALIGNMENT_CENTER, 120, 26, INK)


func _draw_go() -> void:
	_go.draw_colored_polygon(PackedVector2Array([Vector2(-73, -25), Vector2(19, -25),
			Vector2(22, -42), Vector2(78, 0), Vector2(8, 42), Vector2(11, 25), Vector2(-85, 25)]), INK)
	_go.draw_colored_polygon(PackedVector2Array([Vector2(26, -27), Vector2(63, 0),
			Vector2(17, 28), Vector2(30, 0)]), GOLD)
	_go.draw_string(FONT, Vector2(-57, 18), "GO!", HORIZONTAL_ALIGNMENT_LEFT, -1, 53, GOLD)


func _draw_tips() -> void:
	var pad: bool = not Input.get_connected_joypads().is_empty()
	var actions: Array[String] = ["STICK" if pad else "WASD", "X" if pad else "J", "A" if pad else "K",
			"Y" if pad else "L", "B" if pad else "U", "LB" if pad else "I"]
	var verbs: Array[String] = ["MOVE", "ATTACK / PICK UP", "JUMP", "DODGE", "THROW / LUNGE", "PARRY"]
	_tips.draw_colored_polygon(PackedVector2Array([Vector2(-430, -21), Vector2(444, -21),
			Vector2(430, 21), Vector2(-444, 21)]), Color(INK, 0.93))
	for i in actions.size():
		var x: float = [-416.0, -277.0, -88.0, 17.0, 126.0, 310.0][i]
		var width: float = 60.0 if i == 0 else 28.0
		_tips.draw_rect(Rect2(x, -13, width, 26), GOLD)
		_tips.draw_string(FightPanel.LABEL, Vector2(x, 7), actions[i], HORIZONTAL_ALIGNMENT_CENTER, width, 19, INK)
		_tips.draw_string(FightPanel.LABEL, Vector2(x + width + 9, 7), verbs[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, FightPanel.PAPER)


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_tips):
		return
	if not (event.is_action_pressed("move_right") or event.is_action_pressed("move_down")
			or event.is_action_pressed("move_left") or event.is_action_pressed("move_up")
			or event.is_action_pressed("attack") or event.is_action_pressed("power")
			or event.is_action_pressed("parry") or event.is_action_pressed("super_move")
			or event.is_action_pressed("jump") or event.is_action_pressed("special")):
		return
	set_process_unhandled_input(false)
	var fade := create_tween()
	fade.tween_interval(0.45)
	fade.tween_property(_tips, "modulate:a", 0.0, 0.2)
	fade.tween_callback(_tips.queue_free)
