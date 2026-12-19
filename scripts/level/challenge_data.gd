class_name ChallengeData
extends Resource
## Дополнительные правила боя и награды на закрытом участке.

enum Kind { ALARM, SEARCHLIGHT, MUD, TRAFFIC, CRANE }

@export var kind: Kind
@export var hint: String
@export var first_segment: int = 0
@export var bonus: int = 0
@export var backup: EnemyData
@export var device: PropData
@export var attack: AttackData
@export var interval: float
@export var warning: float
## Время до первого удара крана или появления машины в секундах.
@export var first_hit_delay: float
## Скорость убывания шкалы обнаружения за пределами луча.
@export var exposure_decay: float
## Минимальная высота прыжка над движущейся машиной.
@export var jump_clearance: float
@export var speed: float
@export var radius: Vector2
@export var pace: float = 1.0
@export var boss: CommanderData
