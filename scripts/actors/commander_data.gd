class_name CommanderData
extends EnemyData

@export var display_name: String = "COMMANDER ROOK"
@export var accent: Color = Color.TRANSPARENT
@export var guard_windup: bool
@export var vault_height: float
## Смещение позы при контакте с апперкотом героини.
@export var finish_lift: float
@export var sidestep_time: float
## Порядок атак в каждой фазе хранит индексы массива attacks.

@export_range(0.0, 1.0) var phase_two: float
@export_range(0.0, 1.0) var phase_three: float
@export var opening_time: float
@export var change_time: float
@export var patterns: Array[PackedInt32Array]
@export var recovery_scale: PackedFloat32Array
@export var approach_limit: float
