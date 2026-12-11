@tool
class_name GateriLintConfig
extends Resource
## What to lint and where. Save it as a `.tres` and pass it to the CLI with `--config=`.
##
## Every directory and path below is relative to `project_root`, written with forward slashes and no
## `res://` prefix. A rule id (`GL001` and so on) keys `allow` and `disabled_rules`.
## State Resource: it is saved and loaded, so every member is exported.

const RULE_IDS: PackedStringArray = ["GL001", "GL002", "GL003", "GL004", "GL005", "GL100"]

## The tree to scan: `res://` for this project, or an absolute directory to lint another one.
@export var project_root: String = "res://"
## Directories whose `.gd` files GL001 and GL004 scan. Empty means the whole root.
@export var source_dirs: PackedStringArray = PackedStringArray()
## Directories skipped by every rule. A path prefix, matched on whole path segments.
@export var exclude_dirs: PackedStringArray = PackedStringArray(["tmp"])
## Gameplay directories: GL002 and GL003 fire only here. Empty turns both rules off.
@export var gameplay_dirs: PackedStringArray = PackedStringArray()
## Scripts GL004 treats as state Resources, besides any script carrying a `## State` doc line.
@export var state_resource_paths: PackedStringArray = PackedStringArray()
## Files GL005 reads, as globs (`*` matches any run of characters): shell, Taskfile, CI YAML, `.cfg`.
@export var launch_globs: PackedStringArray = PackedStringArray()
## Names that stand for `--fixed-fps` in a launch, such as a shell array the scripts expand (`GODOT_CADENCE`).
@export var fixed_fps_aliases: PackedStringArray = PackedStringArray()
## Directories the GL100 ratchet counts. Empty turns the ratchet off.
@export var ratchet_dirs: PackedStringArray = PackedStringArray()
## The ratchet baseline JSON, relative to the root (or an absolute or `res://` path).
@export var ratchet_baseline_path: String = ""
## A script may have up to the larger of its baseline line count and this cap: short scripts may grow to it,
## longer ones never grow, and a script the baseline does not list starts at this cap.
@export var line_cap: int = 600
## Rule ids that do not run.
@export var disabled_rules: PackedStringArray = PackedStringArray()
## Reviewed exceptions: rule id to an Array of entries. An entry is a relative path, a directory ending in
## `/`, or `path:name` where name is the finding's variable or member, or a line number.
@export var allow: Dictionary = {}


## Problems that make the config unusable. The CLI exits 2 when this is not empty.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if project_root.is_empty():
		problems.append("project_root is empty")
	elif not DirAccess.dir_exists_absolute(project_root):
		problems.append("project_root '%s' is not a directory" % project_root)
	for key: Variant in allow.keys():
		if not RULE_IDS.has(String(key)):
			problems.append("allow names unknown rule '%s'" % String(key))
		elif not allow[key] is Array and not allow[key] is PackedStringArray:
			problems.append("allow['%s'] must be an Array of entries" % String(key))
	for rule_id: String in disabled_rules:
		if not RULE_IDS.has(rule_id):
			problems.append("disabled_rules names unknown rule '%s'" % rule_id)
	for group: PackedStringArray in [source_dirs, exclude_dirs, gameplay_dirs, ratchet_dirs, state_resource_paths]:
		for entry: String in group:
			if entry.begins_with("res://") or entry.begins_with("/") or entry.contains(".."):
				problems.append("'%s' must be relative to project_root, with no res:// prefix or '..'" % entry)
	if line_cap < 1:
		problems.append("line_cap must be at least 1")
	return problems


func is_rule_enabled(rule_id: String) -> bool:
	return not disabled_rules.has(rule_id)


## True when `path` is `dir` or lies under it. An empty `dir` is the whole root.
static func is_under(path: String, dir: String) -> bool:
	if dir.is_empty() or dir == ".":
		return true
	var clean := dir.trim_suffix("/")
	return path == clean or path.begins_with(clean + "/")


func is_under_any(path: String, dirs: PackedStringArray) -> bool:
	for dir: String in dirs:
		if is_under(path, dir):
			return true
	return false


func is_excluded(path: String) -> bool:
	return is_under_any(path, exclude_dirs)


func is_allowed(rule_id: String, path: String, subject: String, line: int) -> bool:
	if not allow.has(rule_id):
		return false
	for entry: Variant in allow[rule_id]:
		var text := String(entry)
		if text.ends_with("/"):
			if path.begins_with(text):
				return true
			continue
		if text == path:
			return true
		if text == "%s:%s" % [path, subject] and not subject.is_empty():
			return true
		if text == "%s:%d" % [path, line]:
			return true
	return false


## Loads a config saved as a `.tres`, or null when the file is missing or is not a GateriLintConfig.
static func load_from(path: String) -> GateriLintConfig:
	if not FileAccess.file_exists(path):
		return null
	var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	return loaded as GateriLintConfig
