class_name RunRules
extends Resource
## Одна жизнь уже включает текущую попытку.

@export var modes: Array[DifficultyProfile]
@export var default_mode: int
@export var respawn_delay: float = 1.0
@export var respawn_protection: float = 2.0
