@tool
extends VBoxContainer
## The dock: pick a config, run the lint, read the findings. The CLI is the way to gate a build.

const Config := preload("config.gd")
const Runner := preload("runner.gd")

var _config_path: LineEdit = null
var _summary: Label = null
var _list: ItemList = null


func _init() -> void:
	_config_path = LineEdit.new()
	_config_path.text = "res://lint.tres"
	_config_path.placeholder_text = "res://lint.tres"
	add_child(_config_path)
	var run_button := Button.new()
	run_button.text = "Run lint"
	run_button.pressed.connect(_run)
	add_child(run_button)
	_summary = Label.new()
	add_child(_summary)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.auto_height = true
	add_child(_list)


func _run() -> void:
	_list.clear()
	var config := Config.load_from(_config_path.text)
	if config == null:
		_summary.text = "Cannot load a GateriLintConfig from that path."
		return
	var problems := config.validate()
	if not problems.is_empty():
		_summary.text = "Bad config: %s" % problems[0]
		return
	var result := Runner.new().run(config)
	for error in result.errors:
		_list.add_item("error: %s" % error)
	for item in result.findings:
		_list.add_item(item.to_line())
	_summary.text = "%d finding(s) in %d file(s)" % [result.findings.size(), result.files_scanned]
