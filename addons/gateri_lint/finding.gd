class_name GateriLintFinding
extends RefCounted
## One lint finding: where it is, which rule fired, and the fix the message names.

## Path relative to the scanned root, with forward slashes.
var path: String = ""
## 1-based line number.
var line: int = 1
## Stable rule id such as `GL001`.
var rule: String = ""
## What is wrong and how to fix it.
var message: String = ""
## The name an allow-list entry may match besides the line number (a variable or member name).
var subject: String = ""


static func make(path_: String, line_: int, rule_: String, message_: String, subject_: String = "") -> GateriLintFinding:
	var finding := GateriLintFinding.new()
	finding.path = path_
	finding.line = line_
	finding.rule = rule_
	finding.message = message_
	finding.subject = subject_
	return finding


## The one-line form the CLI prints: `path:line rule message`.
func to_line() -> String:
	return "%s:%d %s %s" % [path, line, rule, message]


func to_dict() -> Dictionary:
	return {"path": path, "line": line, "rule": rule, "message": message, "subject": subject}


## Orders by path, then line, then rule, all by text so the order never depends on process history.
static func is_before(left: GateriLintFinding, right: GateriLintFinding) -> bool:
	if left.path != right.path:
		return left.path < right.path
	if left.line != right.line:
		return left.line < right.line
	return left.rule < right.rule
