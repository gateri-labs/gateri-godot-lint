class_name GateriLintSource
extends RefCounted
## One file as the rules read it: the raw lines, and the same lines with comments and strings blanked.

const Lexer := preload("lexer.gd")

## Path relative to the scanned root.
var path: String = ""
var lines: PackedStringArray = PackedStringArray()
## Same line count as `lines`. For a script, comments and string contents are blank.
var code_lines: PackedStringArray = PackedStringArray()


static func create(path_: String, text: String, is_script: bool = true) -> GateriLintSource:
	var source := GateriLintSource.new()
	source.path = path_
	var normal := text.replace("\r\n", "\n")
	source.lines = normal.split("\n")
	source.code_lines = Lexer.blank(normal).split("\n") if is_script else source.lines
	return source


## Index of the named `func` line that holds line `index`, or -1 when the line is outside any function.
func enclosing_function(index: int) -> int:
	var named := RegEx.create_from_string(r"^\s*(?:static\s+)?func\s+\w")
	var i := index
	while i >= 0:
		if named.search(code_lines[i]) != null:
			return i
		i -= 1
	return -1
