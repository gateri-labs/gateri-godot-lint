extends "../rule.gd"
## GL004: a `static var` or an unexported member in a declared state Resource.
##
## A state Resource is declared in `state_resource_paths` or by a doc line starting `## State`. Its members are
## the saved, restored and compared state, so each must be an `@export` member (storage usage).
## Engine fact: `Resource.duplicate()` and the text and binary resource savers copy only properties carrying
## `PROPERTY_USAGE_STORAGE` (`core/io/resource.cpp`), and an `@export` is what gives a GDScript member that
## usage. An unexported member is silently dropped on a copy or a save; a `static var` lives on the script for
## the whole process (`modules/gdscript/gdscript.cpp`, static variable initialisation) and is shared by every
## instance, so it survives a restore and leaks between runs.
##
## Flagged: a top-level `static var`, and a top-level `var` with no `@export*` annotation (on its own line
## or the preceding annotation lines). `@export_group`, `_subgroup` and `_category` do not count as exports.
## Can miss: members of inner classes, and a script that gets its state marker only through inheritance.
## The lint does not resolve inheritance: a `## State` marker counts only on a script whose `extends` names a
## class ending in `Resource`, and a script listed in `state_resource_paths` is trusted as written.

var _marker := RegEx.create_from_string(r"(?m)^\s*##\s*State\b")
var _extends_resource := RegEx.create_from_string(r"(?m)^\s*extends\s+\w*Resource\b")
var _member := RegEx.create_from_string(
	r"^(?<annots>(?:@\w+(?:\([^)\n]*\))?[ \t]+)*)(?<static>static[ \t]+)?var[ \t]+(?<name>\w+)")
var _annotation_line := RegEx.create_from_string(r"^(?:@\w+(?:\([^)\n]*\))?[ \t]*)+$")
var _export := RegEx.create_from_string(r"@export(?!_group|_subgroup|_category)")


func _init() -> void:
	id = "GL004"
	summary = "static or unexported member in a state Resource"


func applies_to(path: String, config: Config) -> bool:
	return is_script(path) and (config.source_dirs.is_empty() or config.is_under_any(path, config.source_dirs))


## A `## State` doc line on a script that extends a class named `...Resource`.
func _is_marked(source: Source) -> bool:
	return _marker.search("\n".join(source.lines)) != null and _extends_resource.search("\n".join(source.code_lines)) != null


func check(source: Source, config: Config) -> Array[Finding]:
	var found: Array[Finding] = []
	if not config.state_resource_paths.has(source.path) and not _is_marked(source):
		return found
	var pending := ""
	for index in source.code_lines.size():
		var line := source.code_lines[index].rstrip(" \t")
		if _annotation_line.search(line) != null:
			pending = pending + " " + line
			continue
		var member := _member.search(line)
		if member == null:
			if not line.strip_edges().is_empty():
				pending = ""
			continue
		var name := member.get_string("name")
		var annots := member.get_string("annots") + pending
		pending = ""
		if not member.get_string("static").is_empty():
			found.append(finding(source, index,
				"static var '%s' in a state Resource is shared by every instance and survives a restore. Make it an @export member or move it out of the state" % name, name))
		elif _export.search(annots) == null:
			found.append(finding(source, index,
				"member '%s' in a state Resource has no @export, so a duplicate or a save drops it. Add @export or move it out of the state" % name, name))
	return found
