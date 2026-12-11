class_name GateriLintLexer
extends RefCounted
## Blanks GDScript comments and string contents so a rule never fires on prose or on a quoted example.
##
## The result keeps every newline and every quote, so line numbers and the shape of a statement survive.
## A comment becomes empty. A string keeps its quotes and loses its contents.
## It can miss: a raw string that ends in a backslash, and a quote opened inside an interpolated
## expression, are read by the plain rules above. Both are rare in GDScript.

static var _pattern: RegEx = null


static func _compiled() -> RegEx:
	if _pattern == null:
		var parts := PackedStringArray([
			r'"""[\s\S]*?"""',
			r"'''[\s\S]*?'''",
			r'\br"[^"\n]*"',
			r"\br'[^'\n]*'",
			r'"(?:\\.|[^"\\\n])*"',
			r"'(?:\\.|[^'\\\n])*'",
			r"#[^\n]*",
		])
		_pattern = RegEx.create_from_string("|".join(parts))
	return _pattern


static func blank(text: String) -> String:
	var out := PackedStringArray()
	var cursor := 0
	for found: RegExMatch in _compiled().search_all(text):
		out.append(text.substr(cursor, found.get_start() - cursor))
		out.append(_blank_token(found.get_string()))
		cursor = found.get_end()
	out.append(text.substr(cursor))
	return "".join(out)


static func _blank_token(token: String) -> String:
	if token.begins_with("#"):
		return ""
	var prefix := 1 if token.begins_with("r") and token.length() > 1 and token[1] in "\"'" else 0
	var quote_len := 3 if token.substr(prefix, 3) in ['"""', "'''"] else 1
	var inner := token.substr(prefix + quote_len, token.length() - prefix - 2 * quote_len)
	var blanked := PackedStringArray()
	for piece: String in inner.split("\n"):
		blanked.append(" ".repeat(piece.length()))
	return token.substr(0, prefix + quote_len) + "\n".join(blanked) + token.substr(token.length() - quote_len)
