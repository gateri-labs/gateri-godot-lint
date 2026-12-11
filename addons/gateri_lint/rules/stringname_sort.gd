extends "../rule.gd"
## GL001: `Array.sort()` or an address-ordered `sort_custom` on StringNames.
##
## Engine fact: StringName's `<` compares the interned data pointers (`core/string/string_name.h`,
## `operator<`), and `Array.sort()` orders with `Variant::OP_LESS` (`core/variant/array.cpp`,
## `_ArrayVariantSort`). The order is the order the process interned the names in, which differs between a
## cold start, a chained run and a load-order change.
##
## Flagged: `X.sort()` where X is declared `Array[StringName]`, is filled with StringName literals, or holds
## a Dictionary's `.keys()` unless it is converted at once to a `PackedStringArray` or `Array[String]` (a
## heuristic: allow-list a dictionary whose keys are not StringNames); and a
## `sort_custom` whose comparator is typed on StringName, or sorts a known StringName array, with no text key
## (`String(x)`, `str(x)` or a `casecmp_to` family call).
## Can miss: a StringName array returned by a function or read from another script, a comparator passed as a
## Callable value that is not a named function in the same file, and a receiver aliased through another name.

const LOOKBACK := 30

var _sort_call := RegEx.create_from_string(r"(?<![\w.])(?:self\s*\.\s*)?([A-Za-z_]\w*)\s*\.\s*sort\s*\(\s*\)")
var _sort_custom_call := RegEx.create_from_string(r"(?<![\w.])(?:self\s*\.\s*)?([A-Za-z_]\w*)\s*\.\s*sort_custom\s*\(")
var _lambda_params := RegEx.create_from_string(r"func\s*\(\s*(\w+)\s*(?::\s*\w+)?\s*,\s*(\w+)")
var _typed_lambda := RegEx.create_from_string(r"func\s*\(\s*\w+\s*:\s*StringName\s*,\s*\w+\s*:\s*StringName")
var _text_key := RegEx.create_from_string(
	r"\b(?:String|str)\s*\(|\.\s*(?:to_lower|to_upper|casecmp_to|nocasecmp_to|naturalcasecmp_to|naturalnocasecmp_to)\s*\(")
var _member_var := RegEx.create_from_string(r"^\s*(?:@\w+(?:\([^)\n]*\))?[ \t]+)*(?:static[ \t]+)?var[ \t]+")


func _init() -> void:
	id = "GL001"
	summary = "Array.sort() on StringNames orders by interned address, not text"


func applies_to(path: String, config: Config) -> bool:
	return is_script(path) and (config.source_dirs.is_empty() or config.is_under_any(path, config.source_dirs))


func check(source: Source, _config: Config) -> Array[Finding]:
	var found: Array[Finding] = []
	for index in source.code_lines.size():
		var line := source.code_lines[index]
		if not line.contains(".sort"):
			continue
		for call: RegExMatch in _sort_call.search_all(line):
			var name := call.get_string(1)
			var why := _stringname_reason(source, index, name)
			if not why.is_empty():
				found.append(finding(source, index,
					"%s.sort() orders %s by interned address, not text. Sort by String(x): %s.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))" % [name, why, name], name))
		for call: RegExMatch in _sort_custom_call.search_all(line):
			var name := call.get_string(1)
			var message := _comparator_problem(source, index, call, name)
			if not message.is_empty():
				found.append(finding(source, index, message, name))
	return found


## Why `name` is known to hold StringNames at line `index`, or an empty string when it is not known to.
func _stringname_reason(source: Source, index: int, name: String) -> String:
	var function_start := source.enclosing_function(index)
	var local_text := ""
	if function_start >= 0:
		local_text = "\n".join(source.code_lines.slice(function_start, index))
	else:
		local_text = "\n".join(source.code_lines.slice(maxi(0, index - LOOKBACK), index))
	var escaped := _escape(name)
	var declared_here := RegEx.create_from_string(r"\b(?:var|const)\s+%s\b|[(,]\s*%s\s*:" % [escaped, escaped])
	var evidence := local_text
	if declared_here.search(local_text) == null:
		var members := PackedStringArray()
		for member_line in source.code_lines:
			if _member_var.search(member_line) != null:
				members.append(member_line)
		evidence = "\n".join(members)
	var tests: Array[Array] = [
		[r"\b%s\s*:\s*Array\[StringName\]" % escaped, "an Array[StringName]"],
		[r"\b%s\s*(?::\s*Array\s*)?:?=\s*(?!\s*(?:PackedStringArray|Array\[String\])\()[^#\n]*\.keys\(\)" % escaped, "Dictionary keys"],
		[r"\b%s\s*\.\s*(?:append|push_back)\(\s*(?:StringName\(|&\")" % escaped, "StringNames"],
		[r"\b%s\s*(?::\s*Array\s*)?:?=\s*\[\s*&\"" % escaped, "StringNames"],
	]
	for test in tests:
		if RegEx.create_from_string(test[0]).search(evidence) != null:
			return test[1]
	return ""


func _comparator_problem(source: Source, index: int, call: RegExMatch, name: String) -> String:
	var joined := "\n".join(source.code_lines.slice(index, mini(source.code_lines.size(), index + 40)))
	var args := _balanced(joined, call.get_end() - 1)
	var comparator := args
	if not args.contains("func(") and not args.contains("func ("):
		comparator = _named_function(source, args.strip_edges())
	if comparator.is_empty():
		return ""
	var params := _lambda_params.search(comparator)
	if params == null:
		return ""
	var typed := _typed_lambda.search(comparator) != null
	var known := not _stringname_reason(source, index, name).is_empty()
	if not (typed or known) or _text_key.search(comparator) != null:
		return ""
	# Only a direct comparison of the two parameters orders by address; `table[a] < table[b]` orders values.
	var direct := RegEx.create_from_string(r"(?<![\w\].)])%s\s*[<>]=?\s*%s(?![\w\[.(])" % [params.get_string(1), params.get_string(2)])
	if direct.search(comparator) == null:
		return ""
	return "%s.sort_custom() compares StringNames with no text key, so it orders by interned address. Compare String(a) < String(b)" % name


func _named_function(source: Source, reference: String) -> String:
	var name_match := RegEx.create_from_string(r"^(?:self\s*\.\s*)?([A-Za-z_]\w*)$").search(reference)
	if name_match == null:
		return ""
	var header := RegEx.create_from_string(r"^(\s*)(?:static\s+)?func\s+%s\s*\(" % _escape(name_match.get_string(1)))
	for start in source.code_lines.size():
		var head := header.search(source.code_lines[start])
		if head == null:
			continue
		var indent := head.get_string(1).length()
		var end := start + 1
		while end < source.code_lines.size():
			var text := source.code_lines[end]
			if not text.strip_edges().is_empty() and text.length() - text.lstrip(" \t").length() <= indent:
				break
			end += 1
		return "\n".join(source.code_lines.slice(start, end)).replace("func " + name_match.get_string(1), "func")
	return ""


## The text between the parenthesis at `open_at` and its match, or the rest of the text when it never closes.
func _balanced(text: String, open_at: int) -> String:
	if open_at < 0:
		return ""
	var depth := 0
	for i in range(open_at, text.length()):
		var ch := text[i]
		if ch in "([{":
			depth += 1
		elif ch in ")]}":
			depth -= 1
			if depth == 0:
				return text.substr(open_at + 1, i - open_at - 1)
	return text.substr(open_at + 1)


func _escape(name: String) -> String:
	return RegEx.create_from_string(r"[\\.^$*+?()\[\]{}|]").sub(name, "\\$0", true)
