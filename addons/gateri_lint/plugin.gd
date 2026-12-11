@tool
extends EditorPlugin
## Adds a "Lint" dock that runs the rules against a config and lists the findings.

const Dock := preload("dock.gd")

var _dock: Dock = null


func _enter_tree() -> void:
	_dock = Dock.new()
	_dock.name = "Lint"
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
