class_name GateriLintResult
extends RefCounted
## What a lint run produced.

const Finding := preload("finding.gd")

## Sorted by path, line and rule.
var findings: Array[Finding] = []
## Reasons the run could not complete (an unreadable baseline, a missing file). The CLI exits 2 on any.
var errors: PackedStringArray = PackedStringArray()
## Rules that did not run and why. Not a failure.
var notes: PackedStringArray = PackedStringArray()
var files_scanned: int = 0


func counts_by_rule() -> Dictionary:
	var counts := {}
	for item in findings:
		counts[item.rule] = int(counts.get(item.rule, 0)) + 1
	return counts


## The machine-readable report the CLI writes with `--report=`.
func to_dict() -> Dictionary:
	var rows: Array[Dictionary] = []
	for item in findings:
		rows.append(item.to_dict())
	return {
		"version": 1,
		"files_scanned": files_scanned,
		"counts": counts_by_rule(),
		"findings": rows,
		"errors": Array(errors),
		"notes": Array(notes),
	}
