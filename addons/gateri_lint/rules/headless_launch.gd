extends "../rule.gd"
## GL005: a headless launch with no `--fixed-fps`.
##
## Engine fact: without `--fixed-fps` the main loop advances by measured wall-clock time
## (`main/main_timer_sync.cpp`, `advance_checked`), so how many physics steps run per rendered frame depends
## on the machine's speed. `--fixed-fps` pins the process step to `1 / fps` (`main/main.cpp`, option parsing).
## `--write-movie` also forces a fixed rate (it sets 60 when none is given), so it counts.
##
## Flagged: in each file matching `launch_globs`, a command that runs something (`--script`, a `.tscn` or a
## `res://` path) headless (`--headless`, `--display-driver headless`, or a shell array defined with
## `--headless` and expanded as `${name[@]}`) and holds neither `--fixed-fps`, `--write-movie` nor a token
## listed in `fixed_fps_aliases` (a shell array that carries the flag). Imports, editor runs, exports,
## conversions, syntax checks and doc dumps step no gameplay and are skipped. A command is its line plus
## backslash continuations and option-only lines (`  --flag`). It is reported at its first line. Comment
## lines are skipped.
## Can miss: a command built from a variable that the lint cannot see into (a variable not listed in
## `fixed_fps_aliases` is read as missing the flag), and a command split over lines in any other way.

var _headless := RegEx.create_from_string(r"(?:^|\s)(?:--headless\b|--display-driver[ =]headless\b)")
var _fixed := RegEx.create_from_string(r"(?:^|\s)(?:--fixed-fps\b|--write-movie\b)")
var _not_stepping := RegEx.create_from_string(r"--(?:editor|import|export\S*|convert-3d|check-only|doctool|gdextension-docs|dump\S*)\b")
var _subject := RegEx.create_from_string(r"--script\b|\.tscn\b|\bres://\S+")
var _headless_array := RegEx.create_from_string(r"^\s*([A-Za-z_]\w*)=\([^)]*--headless[^)]*\)")
var _option_line := RegEx.create_from_string(r"^\s+--[A-Za-z]")


func _init() -> void:
	id = "GL005"
	summary = "headless launch without --fixed-fps"


func applies_to(path: String, config: Config) -> bool:
	for glob: String in config.launch_globs:
		if path.match(glob):
			return true
	return false


func check(source: Source, config: Config) -> Array[Finding]:
	var found: Array[Finding] = []
	var arrays := PackedStringArray()
	var pinned := PackedStringArray()
	for line in source.lines:
		var defined := _headless_array.search(_without_comment(line))
		if defined != null:
			arrays.append(defined.get_string(1))
			if _fixed.search(defined.get_string()) != null:
				pinned.append(defined.get_string(1))
	var first := 0
	while first < source.lines.size():
		var last := first
		while last + 1 < source.lines.size() and _continues(source.lines, last + 1):
			last += 1
		var logical := PackedStringArray()
		for i in range(first, last + 1):
			logical.append(_without_comment(source.lines[i]))
		var command := " ".join(logical)
		if _is_unpinned_launch(command, arrays, pinned, config):
			found.append(finding(source, first,
				"headless launch has no --fixed-fps, so physics steps per frame follow the machine's speed. Add --fixed-fps 60 (or --write-movie)"))
		first = last + 1
	return found


func _is_unpinned_launch(command: String, arrays: PackedStringArray, pinned: PackedStringArray, config: Config) -> bool:
	var headless := _headless.search(command) != null
	for name in arrays:
		headless = headless or command.contains("${%s[@]}" % name)
	if not headless or _not_stepping.search(command) != null or _subject.search(command) == null:
		return false
	if _fixed.search(command) != null:
		return false
	for name in pinned:
		if command.contains("${%s[@]}" % name):
			return false
	for alias in config.fixed_fps_aliases:
		if command.contains(alias):
			return false
	return true


## True when line `index` continues the command on the line before it.
func _continues(lines: PackedStringArray, index: int) -> bool:
	return _without_comment(lines[index - 1]).rstrip(" \t").ends_with("\\") or _option_line.search(lines[index]) != null


func _without_comment(line: String) -> String:
	var stripped := line.strip_edges(true, false)
	if stripped.begins_with("#") or stripped.begins_with(";"):
		return ""
	var hash_at := line.find(" #")
	return line if hash_at < 0 else line.substr(0, hash_at)
