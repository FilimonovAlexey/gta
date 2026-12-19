class_name LevelDirector
extends Node
## Ведёт уровень по сегментам LevelData: ставит камере замок следующего сегмента,
## в замке выпускает волны, по последней волне снимает замок и показывает «GO →».
##
## Волна: каждый WaveSpawn появляется через свой delay после начала волны
## (EnemySpawner.spawn с заданными стороной и глубиной). Следующая волна выходит,
## когда все враги текущей уже появились и живых на улице осталось
## не больше next_wave_threshold. Сегмент пройден — все волны вышли, живых 0.
## Арена босса (is_boss_arena): одиночный поединок, затем концовка.
## Последний сегмент без босса — арена с усиленной финальной волной: после неё «STAGE CLEAR»,
## Events.level_cleared и через LEVEL_CLEAR_DELAY — следующий уровень (Game.next_level()).
## Debug: N (Debug.kill_all_requested) — убить всех живых врагов на экране и у его краёв.

enum Phase { MOVING, WAVES, BOSS, CLEARED }

const COMMANDER: PackedScene = preload("res://scenes/boss/commander.tscn")

## Стрелка «GO →» гаснет, когда камера проехала столько после снятия замка, px.
const GO_HIDE_DISTANCE: float = 300.0
## Клавиша N задевает врагов на столько за краями экрана (те, кто выходит), px.
const KILL_ALL_MARGIN: float = 200.0
## Пауза между «STAGE CLEAR» и загрузкой следующего уровня, с.
const LEVEL_CLEAR_DELAY: float = 2.5
## Сколько висит название уровня в начале, с.
const TITLE_TIME: float = 2.0

@export var level_data: LevelData
@export var camera: BeatCamera
@export var spawner: EnemySpawner
@export var hud: LevelHud
## Следующая волна выходит, когда живых врагов не больше этого.
@export var next_wave_threshold: int = 1

var phase: Phase = Phase.MOVING
var boss: Commander
var _duel_pending: bool
var _closeup: BossFinish
## Индекс текущего (или следующего, если камера едет) сегмента.
var segment_index: int = 0
## Индекс текущей волны сегмента.
var wave_index: int = -1

## Время с начала текущей волны, с.
var _wave_time: float = 0.0
## Индексы ещё не появившихся спавнов текущей волны.
var _pending: Array[int] = []
## Где камера сняла замок — для гашения «GO →».
var _release_x: float = 0.0


func _ready() -> void:
	Debug.kill_all_requested.connect(_on_kill_all_requested)
	if level_data == null or camera == null or spawner == null:
		push_error("LevelDirector: не заданы level_data, camera или spawner")
		return
	camera.stop_reached.connect(_on_stop_reached)
	Events.hit_landed.connect(_on_contact)
	_aim_camera()
	_release_x = camera.global_position.x
	if hud != null:
		get_tree().create_timer(TITLE_TIME, false).timeout.connect(_prompt_start)


## В начале улица пуста. Если за время титра игрок ещё не пошёл, показываем направление.
func _prompt_start() -> void:
	if phase == Phase.MOVING and segment_index == 0 and camera.global_position.x - _release_x < GO_HIDE_DISTANCE:
		hud.show_go()


func _physics_process(delta: float) -> void:
	if hud != null and hud.is_go_visible():
		if camera.global_position.x - _release_x >= GO_HIDE_DISTANCE or camera.locked:
			hud.hide_go()
	# Ловушка или уже выпущенная бутылка могут закончить бой во время нокаута.
	# На последней жизни решение остаётся за экраном поражения.
	if camera.target != null and not camera.target.is_alive():
		return
	if _duel_pending:
		if not is_instance_valid(_closeup):
			_finish_duel()
		return
	if phase != Phase.WAVES:
		return
	_wave_time += delta
	_spawn_due()
	if not _pending.is_empty():
		return
	var alive: int = count_alive_enemies()
	var segment: LevelSegment = level_data.segments[segment_index]
	if wave_index + 1 < segment.waves.size():
		# Одиночный противник даёт познакомиться с приёмом без немедленной второй волны.
		var threshold: int = mini(next_wave_threshold, segment.waves[wave_index].spawns.size() - 1)
		if alive <= threshold:
			_start_wave(wave_index + 1)
	elif alive == 0:
		if segment_index == level_data.segments.size() - 1 and level_data.miniboss != null:
			_start_duel(segment, level_data.miniboss)
		else:
			_clear_segment()


func count_alive_enemies() -> int:
	var count: int = 0
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var enemy := node as Enemy
		if enemy != null and enemy.is_alive():
			count += 1
	return count


## Камере — замок текущего сегмента (или до конца улицы, если сегментов больше нет).
func _aim_camera() -> void:
	if segment_index < level_data.segments.size():
		camera.release(level_data.segments[segment_index].lock_x)
	else:
		camera.release(INF)


func _on_stop_reached() -> void:
	if segment_index >= level_data.segments.size():
		return
	var segment: LevelSegment = level_data.segments[segment_index]
	if segment.is_boss_arena:
		_start_duel(segment, level_data.challenge.boss)
		return
	if not segment.banner_text.is_empty() and hud != null:
		hud.flash_banner(segment.banner_text, TITLE_TIME)
	print("Сегмент %d: замок (x = %d), волн: %d" % [segment_index + 1, segment.lock_x, segment.waves.size()])
	Events.segment_started.emit(segment_index)
	phase = Phase.WAVES
	if segment.waves.is_empty():
		_clear_segment()
	else:
		_start_wave(0)


func _start_duel(segment: LevelSegment, rules: CommanderData) -> void:
	phase = Phase.BOSS
	Events.duel_started.emit(segment_index)
	print("Арена босса (x = %d)" % segment.lock_x)
	boss = COMMANDER.instantiate() as Commander
	boss.data = rules
	var side: int = -1 if camera.target.position.x > segment.lock_x else 1
	spawner.street.spawn_actor(boss, Vector2(segment.lock_x + 448 * side, level_data.depth_to_y(0.5)))
	boss.facing = -side
	boss.set_walk_bounds(camera.get_view_rect().grow(-camera.screen_margin).intersection(spawner.street.get_walk_bounds()))
	boss.died.connect(_boss_down, CONNECT_ONE_SHOT)
	if hud != null:
		var bar := CommanderBar.new()
		bar.boss = boss
		bar.position = Vector2(640, 18)
		hud.add_child(bar)
		hud.flash_banner(rules.display_name, TITLE_TIME, "FINAL FIGHT" if segment.is_boss_arena else "DUEL")
		boss.phase_changed.connect(_announce_phase)
	Sound.showdown()
	if segment.is_boss_arena:
		Events.boss_arena_reached.emit()


func _announce_phase(number: int) -> void:
	hud.flash_banner("PHASE %d", 0.96, "", number)


func _boss_down() -> void:
	# Выжидаем hit_landed только для ударов. Отладочная победа и окружение
	# сразу закрывают дуэль и начисляют награды, как и прежде.
	if boss.resolving_hit:
		_duel_pending = true
	else:
		_finish_duel()


func _on_contact(source: Actor, target: Actor, move: AttackData, blocked: bool) -> void:
	if blocked or not _duel_pending or is_instance_valid(_closeup) or target != boss:
		return
	if source != camera.target or not source is Player or source.reaction != Actor.Reaction.NONE:
		return
	_closeup = BossFinish.new()
	_closeup.name = "BossFinish"
	add_child(_closeup)
	_closeup.play(source as Player, boss, camera, hud, move)


func _finish_duel() -> void:
	_duel_pending = not camera.target.is_alive()
	if _duel_pending:
		return
	if not level_data.segments[segment_index].is_boss_arena:
		_clear_segment()
		return
	phase = Phase.CLEARED
	Events.segment_cleared.emit(segment_index)
	Events.level_cleared.emit()
	if hud != null:
		hud.show_banner("K.O.!", "ROOK DOWN")
	print("Командир повержен")
	print("Уровень пройден: ", level_data.level_id)
	get_tree().create_timer(LEVEL_CLEAR_DELAY, false).timeout.connect(_finish_campaign)


func _finish_campaign() -> void:
	Events.campaign_cleared.emit()


func _start_wave(index: int) -> void:
	wave_index = index
	_wave_time = 0.0
	_pending.clear()
	var wave: WaveData = level_data.segments[segment_index].waves[index]
	for i in wave.spawns.size():
		_pending.append(i)
	print("Сегмент %d, волна %d: врагов %d" % [segment_index + 1, index + 1, wave.spawns.size()])
	Events.wave_started.emit(segment_index, index)
	_spawn_due()


func _spawn_due() -> void:
	var wave: WaveData = level_data.segments[segment_index].waves[wave_index]
	for i in range(_pending.size() - 1, -1, -1):
		var spawn: WaveSpawn = wave.spawns[_pending[i]]
		if spawn.delay <= _wave_time:
			_pending.remove_at(i)
			var side: int = 1 if spawn.side == WaveSpawn.ScreenSide.RIGHT else -1
			spawner.spawn(spawn.enemy, side, spawn.depth)


func _clear_segment() -> void:
	print("Сегмент %d пройден" % [segment_index + 1])
	Events.segment_cleared.emit(segment_index)
	phase = Phase.MOVING
	wave_index = -1
	segment_index += 1
	if segment_index >= level_data.segments.size():
		_finish_level()
		return
	_release_x = camera.global_position.x
	_aim_camera()
	if hud != null:
		hud.hide_banner()
		hud.show_go()


## Арена зачищена: баннер, сигнал и через паузу — следующий уровень.
func _finish_level() -> void:
	phase = Phase.CLEARED
	print("Уровень пройден: %s" % level_data.level_id)
	Events.level_cleared.emit()
	var recovered: int = 0
	if level_data.miniboss != null and Game.level_index == Game.LEVELS.size() - 2:
		recovered = mini(Game.difficulty.comeback, maxi(0, Game.difficulty.lives - Game.lives))
		if recovered > 0:
			Game.lives += recovered
			print("Перед портом возвращено жизней: ", recovered)
	if hud != null:
		hud.show_banner("STAGE CLEAR", "+%d LIFE" if recovered > 0 else "", recovered)
	# Через подключение, а не await: если уровень сменят раньше (F2–F6), связь пропадёт вместе с узлом.
	get_tree().create_timer(LEVEL_CLEAR_DELAY, false).timeout.connect(_on_level_clear_timeout)


func _on_level_clear_timeout() -> void:
	if not Game.next_level() and hud != null:
		hud.show_banner("THE END")


func _on_kill_all_requested() -> void:
	var view: Rect2 = camera.get_view_rect().grow(KILL_ALL_MARGIN) if camera != null else Rect2()
	var killed: int = 0
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var enemy := node as Enemy
		if enemy != null and enemy.is_alive() and view.has_point(enemy.global_position):
			enemy.kill()
			killed += 1
	print("Debug N: убито врагов: %d" % killed)
