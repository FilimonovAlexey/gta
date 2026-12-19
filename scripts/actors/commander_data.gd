class_name CommanderData
extends EnemyData
## Порядок атак в каждой фазе хранит индексы массива attacks.

@export_range(0.0, 1.0) var phase_two: float
@export_range(0.0, 1.0) var phase_three: float
@export var opening_time: float
@export var change_time: float
@export var patterns: Array[PackedInt32Array]
@export var recovery_scale: PackedFloat32Array
@export var approach_limit: float
