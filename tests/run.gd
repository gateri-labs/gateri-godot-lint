extends SceneTree
## Headless test suite: `godot --headless --script res://tests/run.gd`. Exit 0 when every check passes.
## Each rule gets mutants (must fire), clean twins (must not) and an allow-listed case.

const Config := preload("res://addons/gateri_lint/config.gd")
const Lexer := preload("res://addons/gateri_lint/lexer.gd")
const Ratchet := preload("res://addons/gateri_lint/ratchet.gd")
const Runner := preload("res://addons/gateri_lint/runner.gd")

const SCRATCH := "res://tmp/lint-tests"

var _runner := Runner.new()
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_test_lexer()
	_test_gl001()
	_test_gl002()
	_test_gl003()
	_test_gl004()
	_test_gl005()
	_test_ratchet_pure()
	_test_ratchet_files()
	_test_cli()
	_test_demo()
	_test_self_lint()
	printerr("gateri-godot-lint tests: %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _config() -> Config:
	var config := Config.new()
	config.gameplay_dirs = PackedStringArray(["game"])
	config.launch_globs = PackedStringArray(["*.sh", "*.yml", "Taskfile.yml", "*.cfg"])
	return config


## The rule ids that fire for one file, in order, as one text so a failure message shows the lot.
func _fired(path: String, text: String, config: Config = null) -> String:
	var found := _runner.lint_text(path, text, config if config != null else _config())
	var ids := PackedStringArray()
	for item in found:
		ids.append(item.rule)
	return ",".join(ids)


func _expect(label: String, actual: Variant, expected: Variant) -> void:
	_checks += 1
	if actual != expected:
		_failures += 1
		printerr("FAIL %s: expected %s, got %s" % [label, str(expected), str(actual)])


func _fires(label: String, rule: String, path: String, text: String, config: Config = null) -> void:
	_expect(label, _fired(path, text, config), rule)


func _clean(label: String, path: String, text: String, config: Config = null) -> void:
	_expect(label, _fired(path, text, config), "")


func _allowed(label: String, rule: String, entries: Array, path: String, text: String, config: Config = null) -> void:
	var allowing := config if config != null else _config()
	allowing.allow = {rule: entries}
	_expect(label, _fired(path, text, allowing), "")


func _test_lexer() -> void:
	var text := "var a := 1 # tail\nvar s := \"x # y\"\nvar t := \"\"\"\nline # two\n\"\"\"\nvar r := r\"a\\b\"\n"
	var blanked := Lexer.blank(text)
	_expect("lexer keeps the line count", blanked.count("\n"), text.count("\n"))
	_expect("lexer drops a comment", blanked.contains("tail"), false)
	_expect("lexer blanks a string", blanked.contains("x # y"), false)
	_expect("lexer blanks a triple-quoted string", blanked.contains("two"), false)
	_expect("lexer keeps code", blanked.contains("var a := 1"), true)
	_expect("lexer blanks a raw string", blanked.contains("a\\b"), false)


func _test_gl001() -> void:
	var path := "game/a.gd"
	var function_body := "func f(d: Dictionary) -> void:\n\t%s\n"
	_fires("GL001 typed local", "GL001", path, "func f() -> void:\n\tvar ids: Array[StringName] = []\n\tids.sort()\n")
	_fires("GL001 typed parameter", "GL001", path, "func f(ids: Array[StringName]) -> void:\n\tids.sort()\n")
	_fires("GL001 appended literal", "GL001", path, "func f() -> void:\n\tvar ids := []\n\tids.append(&\"a\")\n\tids.sort()\n")
	_fires("GL001 appended StringName()", "GL001", path, "func f(x: String) -> void:\n\tvar ids := []\n\tids.push_back(StringName(x))\n\tids.sort()\n")
	_fires("GL001 dictionary keys", "GL001", path, function_body % "var ks := d.keys()\n\tks.sort()")
	_fires("GL001 array literal", "GL001", path, "func f() -> void:\n\tvar ids := [&\"b\", &\"a\"]\n\tids.sort()\n")
	_fires("GL001 member array", "GL001", path, "var ids: Array[StringName] = []\n\nfunc f() -> void:\n\tids.sort()\n")
	_fires("GL001 self receiver", "GL001", path, "var ids: Array[StringName] = []\n\nfunc f() -> void:\n\tself.ids.sort()\n")
	_fires("GL001 typed lambda without a text key", "GL001", path,
		"func f(x: Array) -> void:\n\tx.sort_custom(func(a: StringName, b: StringName) -> bool: return a < b)\n")
	_fires("GL001 untyped lambda on a known array", "GL001", path,
		"func f(ids: Array[StringName]) -> void:\n\tids.sort_custom(func(a, b): return a < b)\n")
	_fires("GL001 lambda split over lines", "GL001", path,
		"func f(x: Array) -> void:\n\tx.sort_custom(func(a: StringName, b: StringName) -> bool:\n\t\treturn a < b)\n")
	_fires("GL001 named comparator", "GL001", path,
		"func _cmp(a: StringName, b: StringName) -> bool:\n\treturn a < b\n\nfunc f(x: Array) -> void:\n\tx.sort_custom(_cmp)\n")
	_clean("GL001 text-key lambda", path,
		"func f(ids: Array[StringName]) -> void:\n\tids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))\n")
	_clean("GL001 named comparator with a text key", path,
		"func _cmp(a: StringName, b: StringName) -> bool:\n\treturn String(a) < String(b)\n\nfunc f(x: Array) -> void:\n\tx.sort_custom(_cmp)\n")
	_clean("GL001 casecmp key", path,
		"func f(ids: Array[StringName]) -> void:\n\tids.sort_custom(func(a: StringName, b: StringName) -> bool: return a.casecmp_to(b) < 0)\n")
	_clean("GL001 string array", path, "func f() -> void:\n\tvar ids: Array[String] = []\n\tids.sort()\n")
	_clean("GL001 int array", path, "func f() -> void:\n\tvar ids: Array[int] = []\n\tids.sort()\n")
	_clean("GL001 keys converted to strings", path, function_body % "var ks := PackedStringArray(d.keys())\n\tks.sort()")
	_clean("GL001 local shadows a member", path,
		"var ids: Array[StringName] = []\n\nfunc f() -> void:\n\tvar ids: Array[int] = []\n\tids.sort()\n")
	_clean("GL001 other object's member", path, "var ids: Array[StringName] = []\n\nfunc f(o: Object) -> void:\n\to.ids.sort()\n")
	_clean("GL001 comment and string", path,
		"func f(ids: Array[StringName]) -> void:\n\t# ids.sort()\n\tvar s := \"ids.sort()\"\n")
	_clean("GL001 comparator orders values, not names", path,
		"func f(ids: Array[StringName], t: Dictionary) -> void:\n\tids.sort_custom(func(a: StringName, b: StringName) -> bool: return t[a] < t[b])\n")
	_clean("GL001 unresolved comparator is not guessed", path, "func f(ids: Array[StringName], c: Callable) -> void:\n\tids.sort_custom(c)\n")
	_clean("GL001 outside source_dirs", "other/a.gd", "func f(ids: Array[StringName]) -> void:\n\tids.sort()\n", _scoped(PackedStringArray(["game"])))
	var mutant := "func f() -> void:\n\tvar ids: Array[StringName] = []\n\tids.sort()\n"
	_allowed("GL001 allow by name", "GL001", ["game/a.gd:ids"], path, mutant)
	_allowed("GL001 allow by file", "GL001", ["game/a.gd"], path, mutant)
	_allowed("GL001 allow by directory", "GL001", ["game/"], path, mutant)
	_allowed("GL001 allow by line", "GL001", ["game/a.gd:3"], path, mutant)
	var disabled := _config()
	disabled.disabled_rules = PackedStringArray(["GL001"])
	_clean("GL001 disabled", path, mutant, disabled)


func _scoped(dirs: PackedStringArray) -> Config:
	var config := _config()
	config.source_dirs = dirs
	return config


func _test_gl002() -> void:
	var path := "game/p.gd"
	for counter in ["get_physics_frames", "get_process_frames", "get_frames_drawn"]:
		_fires("GL002 " + counter, "GL002", path, "func f() -> int:\n\treturn Engine.%s()\n" % counter)
	_fires("GL002 bare reference", "GL002", path, "var c := Engine.get_physics_frames\n")
	_fires("GL002 spaced", "GL002", path, "var c := Engine . get_physics_frames ()\n")
	_clean("GL002 outside the gameplay dir", "tools/p.gd", "var c := Engine.get_physics_frames()\n")
	_clean("GL002 comment", path, "var c := 0 # Engine.get_physics_frames()\n")
	_clean("GL002 doc comment", path, "## Engine.get_frames_drawn() is not read here.\nvar c := 0\n")
	_clean("GL002 string", path, "var s := \"Engine.get_process_frames()\"\n")
	_clean("GL002 owned tick", path, "var tick := 0\nfunc step() -> void:\n\ttick += 1\n")
	_clean("GL002 longer name", path, "var c := Engine.get_physics_frames_x()\n")
	_clean("GL002 other engine call", path, "var c := Engine.get_frames_per_second()\n")
	_allowed("GL002 allow by file", "GL002", ["game/p.gd"], path, "var c := Engine.get_physics_frames()\n")
	_allowed("GL002 allow by counter name", "GL002", ["game/p.gd:get_physics_frames"], path, "var c := Engine.get_physics_frames()\n")


func _test_gl003() -> void:
	var path := "game/r.gd"
	for call in ["randi()", "randf()", "randf_range(0.0, 1.0)", "randi_range(1, 6)", "randfn(0.0, 1.0)", "randomize()", "seed(7)"]:
		_fires("GL003 " + call, "GL003", path, "func f() -> void:\n\t%s\n" % call)
	_fires("GL003 in an expression", "GL003", path, "var x := 3 + randi() % 4\n")
	_fires("GL003 GlobalScope", "GL003", path, "var x := @GlobalScope.randf()\n")
	_clean("GL003 owned generator", path, "var rng := RandomNumberGenerator.new()\nfunc f() -> int:\n\treturn rng.randi()\n")
	_clean("GL003 owned seed", path, "func f(rng: RandomNumberGenerator) -> void:\n\trng.seed = 3\n\trng.randomize()\n")
	_clean("GL003 declaring a method", path, "func seed(value: int) -> void:\n\tpass\n")
	_clean("GL003 longer name", path, "var x := my_randi()\n")
	_clean("GL003 comment", path, "var x := 1 # randi()\n")
	_clean("GL003 string", path, "var s := \"randf()\"\n")
	_clean("GL003 outside the gameplay dir", "tools/r.gd", "var x := randi()\n")
	_allowed("GL003 allow by file", "GL003", ["game/r.gd"], path, "var x := randi()\n")
	_allowed("GL003 allow by function", "GL003", ["game/r.gd:randi"], path, "var x := randi()\n")
	var no_gameplay := Config.new()
	_clean("GL003 no gameplay_dirs means off", path, "var x := randi()\n", no_gameplay)


func _test_gl004() -> void:
	var path := "game/s.gd"
	var marker := "## State: saved and compared.\nextends Resource\n\n"
	_fires("GL004 unexported member", "GL004", path, marker + "var health := 3\n")
	_fires("GL004 static var", "GL004", path, marker + "static var cache := {}\n")
	_fires("GL004 two members", "GL004,GL004", path, marker + "@export var ok := 1\nvar a := 1\nvar b := 2\n")
	_fires("GL004 export_group is not an export", "GL004", path, marker + "@export_group(\"g\")\nvar a := 1\n")
	_fires("GL004 declared by config", "GL004", path, "extends Resource\nvar a := 1\n", _declared(path))
	_clean("GL004 exported", path, marker + "@export var health := 3\n")
	_clean("GL004 export with arguments", path, marker + "@export_range(0, 1) var ratio := 0.5\n")
	_clean("GL004 annotation on its own line", path, marker + "@export\nvar health := 3\n")
	_clean("GL004 const and signal", path, marker + "const LIMIT := 3\nsignal changed\n@export var a := 1\n")
	_clean("GL004 marker on a script that is not a Resource", path, "## State machine notes.\nextends Node\nvar a := 1\n")
	_fires("GL004 marker with a project Resource base", "GL004", path, "## State: saved.\nextends WorldStateResource\nvar a := 1\n")
	_clean("GL004 not a state script", path, "extends Resource\nvar a := 1\nstatic var b := 2\n")
	_clean("GL004 marker in a comment mid-line", path, "extends Resource\n# see ## State above\nvar a := 1\n")
	_allowed("GL004 allow by member", "GL004", ["game/s.gd:cache"], path, marker + "static var cache := {}\n")
	_allowed("GL004 allow by file", "GL004", ["game/s.gd"], path, marker + "var a := 1\n")


func _declared(path: String) -> Config:
	var config := _config()
	config.state_resource_paths = PackedStringArray([path])
	return config


func _aliased() -> Config:
	var config := _config()
	config.fixed_fps_aliases = PackedStringArray(["CADENCE"])
	return config


func _test_gl005() -> void:
	var path := "run.sh"
	_fires("GL005 shell", "GL005", path, "#!/bin/sh\ngodot --headless --script res://t.gd\n")
	_fires("GL005 display driver", "GL005", path, "godot --display-driver headless --script res://t.gd\n")
	_fires("GL005 continued without the flag", "GL005", path, "godot \\\n  --headless \\\n  --script res://t.gd\n")
	_fires("GL005 Taskfile", "GL005", "Taskfile.yml", "tasks:\n  t:\n    cmds:\n      - godot --headless --script res://t.gd\n")
	_fires("GL005 CI YAML folded", "GL005", ".github/ci.yml", "run: >\n  godot --headless\n  --script res://t.gd\n")
	_fires("GL005 cfg", "GL005", "tools/x.cfg", "launch = godot --headless --script res://t.gd\n")
	_clean("GL005 with the flag", path, "godot --headless --fixed-fps 60 --script res://t.gd\n")
	_clean("GL005 flag on another continued line", path, "godot \\\n  --headless \\\n  --fixed-fps 60 \\\n  --script res://t.gd\n")
	_clean("GL005 flag in folded YAML", path, "run: >\n  godot --headless\n  --fixed-fps 60\n  --script res://t.gd\n")
	_clean("GL005 flag with equals", path, "godot --headless --fixed-fps=60 --script res://t.gd\n")
	_clean("GL005 write-movie", path, "godot --headless --write-movie out.avi\n")
	_clean("GL005 comment line", path, "# godot --headless --script res://t.gd\n")
	_clean("GL005 trailing comment", path, "echo ok # godot --headless\n")
	_clean("GL005 import is not a stepping launch", path, "godot --headless --import\n")
	_clean("GL005 export is not a stepping launch", path, "godot --headless --export-release x res://t.gd\n")
	_clean("GL005 no subject", path, "godot --headless --version\n")
	_fires("GL005 array launch", "GL005", path, "args=(--headless)\ngodot \"${args[@]}\" --script res://t.gd\n")
	_clean("GL005 array launch with the flag", path, "args=(--headless --fixed-fps 60)\ngodot \"${args[@]}\" --script res://t.gd\n")
	_clean("GL005 alias", path, "godot --headless \"${CADENCE[@]}\" --script res://t.gd\n", _aliased())
	_fires("GL005 alias absent", "GL005", path, "godot --headless --script res://t.gd\n", _aliased())
	_fires("GL005 reported at the first line of the command", "GL005", path, "echo hi\ngodot \\\n  --headless \\\n  --script res://t.gd\n")
	_clean("GL005 not headless", path, "godot --script res://t.gd\n")
	_clean("GL005 file not in the globs", "notes.txt", "godot --headless --script res://t.gd\n")
	_clean("GL005 neighbouring command is not merged", path, "godot --fixed-fps 60 --script res://a.gd\ngodot --headless --fixed-fps 60 --script res://b.gd\n")
	_fires("GL005 second command lacks the flag", "GL005", path, "godot --headless --fixed-fps 60 --script res://a.gd\ngodot --headless --script res://b.gd\n")
	_allowed("GL005 allow by file", "GL005", ["run.sh"], path, "godot --headless --script res://t.gd\n")
	_allowed("GL005 allow by line", "GL005", ["run.sh:2"], path, "#!/bin/sh\ngodot --headless --script res://t.gd\n")


func _count(text: String) -> Dictionary:
	return Ratchet.count_text(text)


func _test_ratchet_pure() -> void:
	var counts := _count("var a = 1\nvar b := 2\nvar c: int = 3\nconst D = 4\n")
	_expect("ratchet counts untyped declarations", counts["untyped"], 2)
	_expect("ratchet counts lines", counts["lines"], 4)
	_expect("ratchet counts untyped function", _count("func f(x, y: int):\n\tpass\n")["untyped"], 2)
	_expect("ratchet typed function", _count("func f(x: int, y := 2) -> void:\n\tpass\n")["untyped"], 0)
	_expect("ratchet lambda is not counted", _count("var g := func(x): return x\n")["untyped"], 0)
	_expect("ratchet counts a private reach", _count("func f(o: Node) -> void:\n\to._secret = 1\n")["private_reaches"], 1)
	_expect("ratchet ignores self and super", _count("func f() -> void:\n\tself._a = 1\n\tsuper._b()\n")["private_reaches"], 0)
	_expect("ratchet ignores engine virtuals on another object", _count("func f(o: Node) -> void:\n\to._ready()\n")["private_reaches"], 0)
	_expect("ratchet ignores a comment and a string", _count("# o._x\nvar s := \"o._x\"\n")["private_reaches"], 0)
	var baseline := {"version": 1, "files": {"a.gd": {"lines": 10, "private_reaches": 2, "untyped": 3}}}
	var same := {"a.gd": {"lines": 10, "private_reaches": 2, "untyped": 3}}
	var lower := {"a.gd": {"lines": 9, "private_reaches": 0, "untyped": 3}}
	var higher := {"a.gd": {"lines": 10, "private_reaches": 3, "untyped": 3}}
	var no_skip := Callable()
	_expect("ratchet equal passes", Ratchet.compare(same, baseline, 600, no_skip).size(), 0)
	_expect("ratchet lower passes", Ratchet.compare(lower, baseline, 600, no_skip).size(), 0)
	var rise := Ratchet.compare(higher, baseline, 600, no_skip)
	_expect("ratchet rise fails", rise.size(), 1)
	_expect("ratchet rise names the count", rise[0].subject, "private_reaches")
	_expect("ratchet rise is GL100", rise[0].rule, "GL100")
	var fresh := {"b.gd": {"lines": 601, "private_reaches": 0, "untyped": 1}}
	_expect("ratchet new script over the cap or untyped fails", Ratchet.compare(fresh, baseline, 600, no_skip).size(), 2)
	_expect("ratchet new script within limits passes", Ratchet.compare({"b.gd": {"lines": 600, "private_reaches": 0, "untyped": 0}}, baseline, 600, no_skip).size(), 0)
	_expect("ratchet skip allows a file", Ratchet.compare(higher, baseline, 600, func(path: String) -> bool: return path == "a.gd").size(), 0)
	var seeded := Ratchet.refresh(higher, {}, 600)
	_expect("refresh seeds an empty baseline", seeded["baseline"]["files"]["a.gd"]["private_reaches"], 3)
	var lowered := Ratchet.refresh(lower, baseline, 600)
	_expect("refresh lowers", lowered["baseline"]["files"]["a.gd"]["private_reaches"], 0)
	_expect("refresh lowering reports no problem", lowered["problems"].size(), 0)
	var refused := Ratchet.refresh(higher, baseline, 600)
	_expect("refresh refuses a rise", refused["problems"].size(), 1)
	_expect("refresh drops deleted files", Ratchet.refresh({}, baseline, 600)["baseline"]["files"].size(), 0)
	_expect("refresh refuses a new script with debt", Ratchet.refresh(fresh, baseline, 600)["problems"].size() > 0, true)


func _fixture_root() -> String:
	return ProjectSettings.globalize_path(SCRATCH + "/project")


func _write(relative: String, text: String) -> void:
	var path := _fixture_root().path_join(relative)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _reset_fixture() -> void:
	_remove_dir(ProjectSettings.globalize_path(SCRATCH))
	DirAccess.make_dir_recursive_absolute(_fixture_root())


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file_name in dir.get_files():
		dir.remove(file_name)
	for dir_name in dir.get_directories():
		_remove_dir(path.path_join(dir_name))
	DirAccess.remove_absolute(path)


func _fixture_config() -> Config:
	var config := Config.new()
	config.project_root = _fixture_root()
	config.gameplay_dirs = PackedStringArray(["game"])
	config.ratchet_dirs = PackedStringArray(["game"])
	config.ratchet_baseline_path = ProjectSettings.globalize_path(SCRATCH + "/baseline.json")
	config.launch_globs = PackedStringArray(["scripts/*.sh"])
	return config


func _read_baseline(config: Config) -> String:
	return FileAccess.get_file_as_string(config.ratchet_baseline_path)


func _test_ratchet_files() -> void:
	_reset_fixture()
	_write("game/a.gd", "var a := 1\nfunc f(o: Node) -> void:\n\to._x = 1\n")
	var config := _fixture_config()
	var missing := _runner.run(config)
	_expect("ratchet without a baseline is an error", missing.errors.size(), 1)
	var seeded := _runner.refresh_ratchet(config)
	_expect("refresh seeds the baseline file", seeded.errors.size() + seeded.findings.size(), 0)
	_expect("seeded baseline is clean", _runner.run(config).findings.size(), 0)
	var before := _read_baseline(config)
	_write("game/a.gd", "var a := 1\nvar loose = 2\nfunc f(o: Node) -> void:\n\to._x = 1\n")
	var raised := _runner.run(config)
	_expect("a rise fails the ratchet", raised.findings.size(), 1)
	_expect("the rise is the untyped count", raised.findings[0].subject, "untyped")
	var refused := _runner.refresh_ratchet(config)
	_expect("refresh refuses the rise", refused.findings.size(), 1)
	_expect("refusal leaves the baseline unchanged", _read_baseline(config), before)
	_write("game/a.gd", "var a := 1\n")
	_expect("a reduction passes", _runner.run(config).findings.size(), 0)
	_expect("refresh accepts the reduction", _runner.refresh_ratchet(config).findings.size(), 0)
	_expect("the baseline went down", _read_baseline(config) != before, true)
	_write("game/b.gd", "var loose = 1\n")
	_expect("a new script with debt fails", _runner.run(config).findings.size(), 1)
	_write("game/b.gd", "var tidy := 1\n")
	_expect("a clean new script passes", _runner.run(config).findings.size(), 0)
	var allowing := _fixture_config()
	_write("game/b.gd", "var loose = 1\n")
	allowing.allow = {"GL100": ["game/b.gd"]}
	_expect("GL100 allow-list skips a file", _runner.run(allowing).findings.size(), 0)


func _run_cli(config_path: String, extra: PackedStringArray, output: Array) -> int:
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
		"--script", "res://addons/gateri_lint/cli.gd", "--", "--config=" + config_path])
	args.append_array(extra)
	return OS.execute(OS.get_executable_path(), args, output, true)


func _test_cli() -> void:
	_reset_fixture()
	_write("game/a.gd", "var a := 1\n")
	_write("scripts/run.sh", "godot --headless --fixed-fps 60 --script res://t.gd\n")
	var config := _fixture_config()
	config.ratchet_dirs = PackedStringArray()
	config.ratchet_baseline_path = ""
	var config_path := ProjectSettings.globalize_path(SCRATCH + "/lint.tres")
	_expect("config saves", ResourceSaver.save(config, config_path), OK)
	var output := []
	_expect("CLI exits 0 when clean", _run_cli(config_path, PackedStringArray(), output), 0)
	_write("game/a.gd", "func f() -> int:\n\treturn randi()\n")
	var report_path := ProjectSettings.globalize_path(SCRATCH + "/report.json")
	output = []
	_expect("CLI exits 1 on a finding", _run_cli(config_path, PackedStringArray(["--report=" + report_path]), output), 1)
	_expect("CLI prints path:line rule message", String(output[0]).contains("game/a.gd:2 GL003 randi() draws from the global random stream"), true)
	var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	_expect("report counts the finding", report is Dictionary and int(report["counts"]["GL003"]) == 1, true)
	output = []
	_expect("--only filters the rules", _run_cli(config_path, PackedStringArray(["--only=GL001"]), output), 0)
	output = []
	_expect("CLI exits 2 for a missing config", _run_cli(SCRATCH + "/none.tres", PackedStringArray(), output), 2)
	output = []
	_expect("CLI exits 2 for a bad root", _run_cli(config_path, PackedStringArray(["--root=" + _fixture_root() + "/missing"]), output), 2)
	output = []
	_expect("CLI exits 2 for an unknown argument", _run_cli(config_path, PackedStringArray(["--bogus"]), output), 2)
	var bad := Config.new()
	bad.project_root = _fixture_root()
	bad.allow = {"GL999": ["x"]}
	var bad_path := ProjectSettings.globalize_path(SCRATCH + "/bad.tres")
	ResourceSaver.save(bad, bad_path)
	output = []
	_expect("CLI exits 2 for a bad allow-list", _run_cli(bad_path, PackedStringArray(), output), 2)
	_expect("validate names a bad path", Config.new().validate().size(), 0)
	var absolute := Config.new()
	absolute.gameplay_dirs = PackedStringArray(["/etc"])
	_expect("validate refuses an absolute directory", absolute.validate().size(), 1)


func _test_self_lint() -> void:
	var config := Config.load_from("res://lint.tres")
	_expect("lint.tres loads", config != null, true)
	if config == null:
		return
	var result := _runner.run(config)
	for item in result.findings:
		printerr("  self-lint: %s" % item.to_line())
	_expect("the addon lints itself clean", result.findings.size(), 0)
	_expect("the self-lint has no errors", result.errors.size(), 0)
	_expect("the self-lint scanned the addon", result.files_scanned >= 15, true)


func _test_demo() -> void:
	var result := _runner.run(Config.load_from("res://demo/lint.tres"))
	var by_file := {}
	for item in result.findings:
		by_file[item.path] = String(by_file.get(item.path, "")) + item.rule + " "
	_expect("demo: bad_order.gd trips GL001, GL002 and GL003", by_file.get("game/bad_order.gd"), "GL001 GL003 GL002 ")
	_expect("demo: bad_state.gd trips GL004 twice", by_file.get("game/bad_state.gd"), "GL004 GL004 ")
	_expect("demo: good.gd is clean", by_file.has("game/good.gd"), false)
	_expect("demo: only the unpinned launch is refused", by_file.get("scripts/run.sh"), "GL005 ")
