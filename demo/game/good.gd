extends Node
## Demo: the same jobs done the way the lint asks.

var _rng := RandomNumberGenerator.new()
var tick: int = 0


func ordered_ids(ids: Array[StringName]) -> Array[StringName]:
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids


func roll() -> int:
	return _rng.randi() % 6


func _physics_process(_delta: float) -> void:
	tick += 1
