class_name ImpactStyle
extends Resource
## Длительности в реальных секундах. В паузе отсчёт замораживается.

@export var shake_duration: float
@export var impact: float
@export var knockout: float
@export var time_scale: float
@export var slow_duration: float
@export var slow_interval: float
@export var shard_duration: float

@export_group("Комикс")
@export var word_duration: float
@export var word_interval: float

@export_group("Добивание")
@export var windup_time: float
@export var rook_opener_time: float
@export var contact_hold: float
@export var pullback_time: float
@export var close_zoom: float
@export var rook_zoom: float
@export var fist_distance: float
@export var kick_distance: float
@export var approach_limit: float
@export var finish_launch: Vector2
