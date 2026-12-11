class_name GateriLintRatchet
extends RefCounted
## GL100, the code-shape ratchet: per script, the line count, the private reaches and the untyped declarations,
## each held to a baseline that only ever goes down.
##
## A script's line count may reach the larger of its baseline and the line cap, so a short script can grow
## to the cap and a longer one never grows; the other two counts may never rise.
##
## `private_reaches` counts `receiver._member` on any receiver but `self` and `super` (outside comments and
## strings), excluding engine virtuals. `untyped` counts a `var` or `const` with neither `: type` nor `:=`,
## a named-function parameter with no type, and a named function with no `->`; lambdas are not counted.
## It can miss: a reach through `get("_x")`, and a declaration split over several lines before its colon.

const Finding := preload("finding.gd")
const Lexer := preload("lexer.gd")

const COUNTS: PackedStringArray = ["lines", "private_reaches", "untyped"]
const FORMAT_VERSION := 1

## Engine virtuals and Object methods that are legitimately invoked on another object.
const ENGINE_VIRTUALS: PackedStringArray = [
	"_ready", "_process", "_physics_process", "_input", "_unhandled_input", "_unhandled_key_input",
	"_shortcut_input", "_gui_input", "_enter_tree", "_exit_tree", "_draw", "_init", "_notification",
	"_to_string", "_get", "_set", "_get_property_list", "_property_can_revert", "_property_get_revert",
	"_validate_property", "_can_drop_data", "_drop_data", "_get_drag_data", "_get_configuration_warnings",
	"_get_minimum_size", "_has_point", "_make_custom_tooltip", "_structured_text_parser",
	"_get_tooltip", "_get_cursor_shape", "_edit_get_state", "_run", "_iter_init", "_iter_next", "_iter_get",
]

static var _reach: RegEx = null
static var _decl: RegEx = null
static var _func: RegEx = null
static var _arrow: RegEx = null


static func _compile() -> void:
	if _reach != null:
		return
	var annot := r"(?:@\w+(?:\([^)\n]*\))?[ \t]+)*"
	_reach = RegEx.create_from_string(r"([A-Za-z_]\w*|\)|\])\._([A-Za-z0-9]\w*)")
	_decl = RegEx.create_from_string(r"(?m)^[ \t]*" + annot + r"(?:static[ \t]+)?(var|const)[ \t]+\w+[ \t]*(\S?)")
	_func = RegEx.create_from_string(r"(?m)^[ \t]*" + annot + r"(?:static[ \t]+)?func[ \t]+\w+[ \t]*\(")
	_arrow = RegEx.create_from_string(r"^[\s\\]*->")


## The three counts for one script's text.
static func count_text(text: String) -> Dictionary:
	_compile()
	var normal := text.replace("\r\n", "\n")
	var line_count := normal.count("\n") + (0 if normal.ends_with("\n") or normal.is_empty() else 1)
	var code := Lexer.blank(normal)
	var reaches := 0
	for found: RegExMatch in _reach.search_all(code):
		var receiver := found.get_string(1)
		if receiver == "self" or receiver == "super":
			continue
		if ENGINE_VIRTUALS.has("_" + found.get_string(2)):
			continue
		reaches += 1
	var untyped := 0
	for found: RegExMatch in _decl.search_all(code):
		if found.get_string(2) != ":":
			untyped += 1
	for found: RegExMatch in _func.search_all(code):
		var open_at := found.get_end() - 1
		var close := _matching_paren(code, open_at)
		if close < 0:
			untyped += 1
			continue
		for param in _split_params(code.substr(open_at + 1, close - open_at - 1)):
			if not _param_typed(param):
				untyped += 1
		if _arrow.search(code.substr(close + 1, 40)) == null:
			untyped += 1
	return {"lines": line_count, "private_reaches": reaches, "untyped": untyped}


static func _matching_paren(code: String, open_at: int) -> int:
	var depth := 0
	for i in range(open_at, code.length()):
		var ch := code[i]
		if ch in "([{":
			depth += 1
		elif ch in ")]}":
			depth -= 1
			if depth == 0:
				return i
	return -1


static func _split_params(body: String) -> PackedStringArray:
	var parts := PackedStringArray()
	var depth := 0
	var start := 0
	for i in body.length():
		var ch := body[i]
		if ch in "([{":
			depth += 1
		elif ch in ")]}":
			depth -= 1
		elif ch == "," and depth == 0:
			parts.append(body.substr(start, i - start).strip_edges())
			start = i + 1
	parts.append(body.substr(start).strip_edges())
	var kept := PackedStringArray()
	for part in parts:
		if not part.is_empty():
			kept.append(part)
	return kept


static func _param_typed(param: String) -> bool:
	if param.begins_with("..."):
		return true
	var depth := 0
	for ch in param:
		if ch in "([{":
			depth += 1
		elif ch in ")]}":
			depth -= 1
		elif depth == 0 and ch == ":":
			return true
		elif depth == 0 and ch == "=":
			return false
	return false


## Findings for every count that is above the baseline. `files` maps a path to its counts and `baseline` is the
## loaded baseline document (`{"version": 1, "files": {...}}`). A file the baseline does not list starts at zero,
## and its line count may not pass the larger of its baseline and `line_cap`. `skip` returns true for an allow-listed file.
static func compare(files: Dictionary, baseline: Dictionary, line_cap: int, skip: Callable) -> Array[Finding]:
	var found: Array[Finding] = []
	var listed: Dictionary = baseline.get("files", {})
	var paths := PackedStringArray(files.keys())
	paths.sort()
	for path in paths:
		if skip.is_valid() and skip.call(path):
			continue
		var current: Dictionary = files[path]
		var known := listed.has(path)
		var base: Dictionary = listed[path] if known else {}
		for key in COUNTS:
			var limit: int = int(base.get(key, 0))
			if key == "lines":
				limit = maxi(limit, line_cap)
			if int(current[key]) > limit:
				found.append(Finding.make(path, 1, "GL100", _message(key, int(current[key]), limit), key))
	return found


static func _message(key: String, now: int, limit: int) -> String:
	var where := "limit" if key == "lines" else "baseline"
	match key:
		"lines":
			return "%d lines, %s %d. Move the new code into a smaller script instead of growing this one" % [now, where, limit]
		"private_reaches":
			return "%d private reaches (other._member), %s %d. Call a public method or read a published value" % [now, where, limit]
		_:
			return "%d untyped declarations, %s %d. Add a type, `:=`, parameter types or a `->` return type" % [now, where, limit]


## The baseline a refresh would write: `{"baseline": Dictionary, "problems": PackedStringArray}`.
## With no baseline the tree is seeded as it stands. Otherwise each count is the smaller of the tree and the
## baseline, deleted files are dropped, and a refresh that would raise any number reports it as a problem
## (a line count may still reach the cap without one) and leaves the old baseline in place (the caller writes nothing when `problems` is not empty).
static func refresh(files: Dictionary, baseline: Dictionary, line_cap: int) -> Dictionary:
	var problems := PackedStringArray()
	var out := {}
	var listed: Dictionary = baseline.get("files", {})
	var seeding := baseline.is_empty()
	var paths := PackedStringArray(files.keys())
	paths.sort()
	for path in paths:
		var current: Dictionary = files[path]
		if seeding:
			out[path] = current.duplicate()
			continue
		if not listed.has(path):
			for key in COUNTS:
				var limit := line_cap if key == "lines" else 0
				if int(current[key]) > limit:
					problems.append("%s: new script has %s %d, above %d. A refresh never adds debt" % [path, key, int(current[key]), limit])
			out[path] = current.duplicate()
			continue
		var base: Dictionary = listed[path]
		var lowered := {}
		for key in COUNTS:
			var before := int(base.get(key, 0))
			var allowed := maxi(before, line_cap) if key == "lines" else before
			if int(current[key]) > allowed:
				problems.append("%s: %s %d is above baseline %d. A refresh never raises a number; reduce it first" % [path, key, int(current[key]), before])
			lowered[key] = mini(int(current[key]), before)
		out[path] = lowered
	return {"baseline": {"version": FORMAT_VERSION, "files": out}, "problems": problems}


static func serialize(baseline: Dictionary) -> String:
	return JSON.stringify(baseline, "\t", true) + "\n"
