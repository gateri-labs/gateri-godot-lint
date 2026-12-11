extends "../rule.gd"
## GL003: the global random stream in a gameplay directory.
##
## Engine fact: the global `randi()`, `randf()`, `randf_range()`, `randi_range()`, `randfn()`, `randomize()`
## and `seed()` all use one process-wide generator, `default_rand` in `core/math/math_funcs.cpp`. Every caller
## in the process draws from the same stream, so one added or reordered call shifts every later draw, and
## `randomize()` reseeds it from the wall clock and tick counter (`core/math/random_pcg.cpp`). Own a
## `RandomNumberGenerator` per domain, seed it from recorded state, and pass it where it is drawn.
##
## Flagged: a call to one of those functions with no receiver (or on `@GlobalScope`) in the code of a `.gd`
## file under `gameplay_dirs`. A method with the same name on another object (`rng.randi()`) is fine, and so
## is declaring one (`func seed(...)`).

var _call := RegEx.create_from_string(
	r"(?<![\w.$&\"'])(randi|randf|randf_range|randi_range|randfn|randomize|seed)\s*\(|@GlobalScope\s*\.\s*(randi|randf|randf_range|randi_range|randfn|randomize|seed)\s*\(")
var _declaration := RegEx.create_from_string(r"\bfunc\s+$")


func _init() -> void:
	id = "GL003"
	summary = "global RNG in gameplay code"


func applies_to(path: String, config: Config) -> bool:
	return is_script(path) and config.is_under_any(path, config.gameplay_dirs)


func check(source: Source, _config: Config) -> Array[Finding]:
	var found: Array[Finding] = []
	for index in source.code_lines.size():
		var line := source.code_lines[index]
		for call: RegExMatch in _call.search_all(line):
			if _declaration.search(line.substr(0, call.get_start())) != null:
				continue
			var function_name := call.get_string(1) if not call.get_string(1).is_empty() else call.get_string(2)
			found.append(finding(source, index,
				"%s() draws from the global random stream. Use an owned RandomNumberGenerator seeded from recorded state" % function_name,
				function_name))
	return found
