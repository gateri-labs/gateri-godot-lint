class_name GateriLintRunner
extends RefCounted
## Walks a tree, applies the rules and the ratchet, and returns a GateriLintResult.

const Config := preload("config.gd")
const Finding := preload("finding.gd")
const Ratchet := preload("ratchet.gd")
const Result := preload("result.gd")
const Rule := preload("rule.gd")
const Source := preload("source.gd")
const StringNameSort := preload("rules/stringname_sort.gd")
const EngineFrameCounter := preload("rules/engine_frame_counter.gd")
const GlobalRandom := preload("rules/global_random.gd")
const StateResource := preload("rules/state_resource.gd")
const HeadlessLaunch := preload("rules/headless_launch.gd")

const SKIPPED_DIRS: PackedStringArray = [".git", ".godot", ".import"]

var _rules: Array[Rule] = [
	StringNameSort.new(),
	EngineFrameCounter.new(),
	GlobalRandom.new(),
	StateResource.new(),
	HeadlessLaunch.new(),
]


## Findings of the per-file rules for one file's text, with allow-lists and disabled rules applied.
func lint_text(path: String, text: String, config: Config) -> Array[Finding]:
	var found: Array[Finding] = []
	var source: Source = null
	for rule in _rules:
		if not config.is_rule_enabled(rule.id) or not rule.applies_to(path, config):
			continue
		if source == null:
			source = Source.create(path, text, path.ends_with(".gd"))
		for item in rule.check(source, config):
			if not config.is_allowed(item.rule, item.path, item.subject, item.line):
				found.append(item)
	return found


## Every rule, then the ratchet when the config names a baseline and directories.
func run(config: Config, only: PackedStringArray = PackedStringArray()) -> Result:
	var result := Result.new()
	var active: Config = config.duplicate()
	active.disabled_rules = _disabled_for(config, only)
	_note_skipped(active, result)
	var scanned := 0
	for path in list_files(config):
		if not _any_rule_applies(path, active):
			continue
		scanned += 1
		result.findings.append_array(lint_text(path, _read(config, path), active))
	result.files_scanned = scanned
	if active.is_rule_enabled("GL100"):
		_run_ratchet(config, result)
	result.findings.sort_custom(Finding.is_before)
	return result


## Rewrites the baseline. Nothing is written when any number would rise. The result carries the reasons.
func refresh_ratchet(config: Config) -> Result:
	var result := Result.new()
	if config.ratchet_dirs.is_empty() or config.ratchet_baseline_path.is_empty():
		result.errors.append("the config needs ratchet_dirs and ratchet_baseline_path to refresh a baseline")
		return result
	var baseline_path := resolve(config, config.ratchet_baseline_path)
	var baseline := {}
	if FileAccess.file_exists(baseline_path):
		baseline = _load_baseline(baseline_path, result)
		if not result.errors.is_empty():
			return result
	var counts := scan_counts(config)
	result.files_scanned = counts.size()
	var plan := Ratchet.refresh(counts, baseline, config.line_cap)
	for problem in plan["problems"]:
		result.findings.append(Finding.make(String(problem).get_slice(":", 0), 1, "GL100", String(problem).get_slice(": ", 1)))
	if not result.findings.is_empty():
		return result
	var file := FileAccess.open(baseline_path, FileAccess.WRITE)
	if file == null:
		result.errors.append("cannot write baseline '%s' (error %d)" % [baseline_path, FileAccess.get_open_error()])
		return result
	file.store_string(Ratchet.serialize(plan["baseline"]))
	file.close()
	return result


## Counts per ratchet script: `{relative path: {lines, private_reaches, untyped}}`.
func scan_counts(config: Config) -> Dictionary:
	var counts := {}
	for path in list_files(config):
		if path.ends_with(".gd") and config.is_under_any(path, config.ratchet_dirs):
			counts[path] = Ratchet.count_text(_read(config, path))
	return counts


## Relative paths of every file under the root, sorted, skipping VCS and engine cache directories and `exclude_dirs`.
func list_files(config: Config) -> PackedStringArray:
	var out := PackedStringArray()
	_walk(config, "", out)
	out.sort()
	return out


func _walk(config: Config, relative: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(join(config.project_root, relative) if not relative.is_empty() else config.project_root)
	if dir == null:
		return
	for file_name in dir.get_files():
		var path := file_name if relative.is_empty() else relative + "/" + file_name
		if not config.is_excluded(path):
			out.append(path)
	for dir_name in dir.get_directories():
		var path := dir_name if relative.is_empty() else relative + "/" + dir_name
		if SKIPPED_DIRS.has(dir_name) or config.is_excluded(path):
			continue
		_walk(config, path, out)


static func join(root: String, relative: String) -> String:
	return root + relative if root.ends_with("/") else root + "/" + relative


## A config path as the file system sees it: absolute and `res://` paths as written, others under the root.
static func resolve(config: Config, path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://") or path.begins_with("/") or path.contains(":/"):
		return path
	return join(config.project_root, path)


func _any_rule_applies(path: String, config: Config) -> bool:
	for rule in _rules:
		if config.is_rule_enabled(rule.id) and rule.applies_to(path, config):
			return true
	return false


func _read(config: Config, path: String) -> String:
	return FileAccess.get_file_as_string(join(config.project_root, path))


func _disabled_for(config: Config, only: PackedStringArray) -> PackedStringArray:
	var disabled := config.disabled_rules.duplicate()
	if only.is_empty():
		return disabled
	for rule_id in Config.RULE_IDS:
		if not only.has(rule_id) and not disabled.has(rule_id):
			disabled.append(rule_id)
	return disabled


func _note_skipped(active: Config, result: Result) -> void:
	if active.gameplay_dirs.is_empty():
		for rule_id in ["GL002", "GL003"]:
			if active.is_rule_enabled(rule_id):
				result.notes.append("%s skipped: gameplay_dirs is empty" % rule_id)
	if active.launch_globs.is_empty() and active.is_rule_enabled("GL005"):
		result.notes.append("GL005 skipped: launch_globs is empty")


func _run_ratchet(config: Config, result: Result) -> void:
	if config.ratchet_dirs.is_empty() or config.ratchet_baseline_path.is_empty():
		return
	var baseline_path := resolve(config, config.ratchet_baseline_path)
	if not FileAccess.file_exists(baseline_path):
		result.errors.append("ratchet baseline '%s' is missing. Run with --refresh to seed it" % config.ratchet_baseline_path)
		return
	var baseline := _load_baseline(baseline_path, result)
	if not result.errors.is_empty():
		return
	var skip := func(path: String) -> bool: return config.is_allowed("GL100", path, "", 1)
	result.findings.append_array(Ratchet.compare(scan_counts(config), baseline, config.line_cap, skip))


func _load_baseline(path: String, result: Result) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or int(parsed.get("version", 0)) != Ratchet.FORMAT_VERSION or not parsed.get("files") is Dictionary:
		result.errors.append("ratchet baseline '%s' is not a version %d baseline document" % [path, Ratchet.FORMAT_VERSION])
		return {}
	return parsed
