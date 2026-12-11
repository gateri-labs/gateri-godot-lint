class_name GateriLintRule
extends RefCounted
## Base of every rule. A rule reads one file and returns findings; the runner owns scope, allow-lists and order.

const Finding := preload("finding.gd")
const Source := preload("source.gd")
const Config := preload("config.gd")

## Stable id, such as `GL001`.
var id: String = ""
## One line naming what the rule refuses.
var summary: String = ""


## Whether this rule reads the file at `path` (relative to the root) under `config`.
func applies_to(_path: String, _config: Config) -> bool:
	return false


func check(_source: Source, _config: Config) -> Array[Finding]:
	return []


func finding(source: Source, line_index: int, message: String, subject: String = "") -> Finding:
	return Finding.make(source.path, line_index + 1, id, message, subject)


static func is_script(path: String) -> bool:
	return path.ends_with(".gd")
