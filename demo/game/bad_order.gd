extends Node
## Demo: every line below is something the lint refuses. See demo/lint.tres.


func ordered_ids(ids: Array[StringName]) -> Array[StringName]:
	ids.sort()
	return ids


func roll() -> int:
	return randi() % 6


func stamp() -> int:
	return Engine.get_physics_frames()
