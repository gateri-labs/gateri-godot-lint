extends "../rule.gd"
## GL002: the engine frame counter read in a gameplay directory.
##
## Engine fact: `Engine.get_physics_frames()` is the process counter `_physics_frames`, incremented at the top
## of each physics step in `main/main.cpp` and never reset or settable (`core/config/engine.h`). A gameplay
## clock that reads it cannot be restored, re-stepped, paused or replayed from a saved tick, and it differs
## between a run that began at process start and one that began mid-process. `get_process_frames()` and
## `get_frames_drawn()` count render frames, which also depend on the machine. Own a tick and advance it on
## the physics step.
##
## Flagged: the three calls, or a bare reference to one (`Engine.get_physics_frames` as a Callable), in the
## code of a `.gd` file under `gameplay_dirs`. Comments and strings are not code.
## Can miss: the singleton read through an alias (`var e := Engine`) and a call made by `call("name")`.

var _read := RegEx.create_from_string(r"\bEngine\s*\.\s*(get_physics_frames|get_process_frames|get_frames_drawn)\b")


func _init() -> void:
	id = "GL002"
	summary = "engine frame counter read in gameplay code"


func applies_to(path: String, config: Config) -> bool:
	return is_script(path) and config.is_under_any(path, config.gameplay_dirs)


func check(source: Source, _config: Config) -> Array[Finding]:
	var found: Array[Finding] = []
	for index in source.code_lines.size():
		for read: RegExMatch in _read.search_all(source.code_lines[index]):
			var counter := read.get_string(1)
			found.append(finding(source, index,
				"Engine.%s() is a process counter nobody owns. Read an owned tick advanced on the physics step instead" % counter,
				counter))
	return found
