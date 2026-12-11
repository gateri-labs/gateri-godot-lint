extends SceneTree
## Command line entry. Run it headless:
##
##   godot --headless --script res://addons/gateri_lint/cli.gd -- --config=res://lint.tres [options]
##
## Options: `--root=DIR` overrides the config's project_root, `--baseline=PATH` its ratchet baseline,
## `--only=GL001,GL002` runs just those rules, `--report=PATH` writes the JSON report,
## `--refresh` rewrites the ratchet baseline (and refuses if a number would rise).
## Exit codes: 0 clean, 1 findings (or a refused refresh), 2 a bad config, bad arguments or an unusable baseline.
## Findings print one per line to stdout as `path:line rule message`; the summary goes to stderr.

const Config := preload("config.gd")
const Runner := preload("runner.gd")
const Result := preload("result.gd")


func _initialize() -> void:
	quit(_main(OS.get_cmdline_user_args()))


func _main(args: PackedStringArray) -> int:
	var options := {}
	for arg in args:
		if arg == "--refresh" or arg == "--help":
			options[arg.trim_prefix("--")] = "true"
		elif arg.begins_with("--") and arg.contains("="):
			options[arg.get_slice("=", 0).trim_prefix("--")] = arg.substr(arg.find("=") + 1)
		else:
			printerr("gateri-godot-lint: unknown argument '%s'" % arg)
			return 2
	if options.has("help") or not options.has("config"):
		printerr("usage: godot --headless --script res://addons/gateri_lint/cli.gd -- --config=res://lint.tres [--root=DIR] [--baseline=PATH] [--only=GL001,...] [--report=PATH] [--refresh]")
		return 0 if options.has("help") else 2
	var config := Config.load_from(String(options["config"]))
	if config == null:
		printerr("gateri-godot-lint: cannot load a GateriLintConfig from '%s'" % options["config"])
		return 2
	if options.has("root"):
		config.project_root = String(options["root"])
	if options.has("baseline"):
		config.ratchet_baseline_path = String(options["baseline"])
	var problems := config.validate()
	if not problems.is_empty():
		for problem in problems:
			printerr("gateri-godot-lint: bad config: %s" % problem)
		return 2
	var runner := Runner.new()
	if options.has("refresh"):
		var refreshed := runner.refresh_ratchet(config)
		return _finish(refreshed, options, "baseline refreshed" if refreshed.findings.is_empty() and refreshed.errors.is_empty() else "baseline not written")
	var only := PackedStringArray(String(options.get("only", "")).split(",", false))
	return _finish(runner.run(config, only), options, "")


func _finish(result: Result, options: Dictionary, label: String) -> int:
	for note in result.notes:
		printerr("gateri-godot-lint: note: %s" % note)
	for error in result.errors:
		printerr("gateri-godot-lint: error: %s" % error)
	for item in result.findings:
		print(item.to_line())
	if options.has("report") and not _write_report(result, String(options["report"])):
		return 2
	printerr("gateri-godot-lint: %d finding(s) in %d file(s)%s" % [result.findings.size(), result.files_scanned, "" if label.is_empty() else " (%s)" % label])
	if not result.errors.is_empty():
		return 2
	return 1 if not result.findings.is_empty() else 0


func _write_report(result: Result, path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("gateri-godot-lint: cannot write report '%s'" % path)
		return false
	file.store_string(JSON.stringify(result.to_dict(), "\t", true) + "\n")
	file.close()
	return true
