class_name Lang
extends RefCounted
## The game's languages. The text in the scripts is English; locale/<language>.po holds another
## language's text for it, keyed by the English (gettext's .po format: msgid, msgstr).
##
## The interface is built in code and Godot translates what a Control shows by itself (a Label's
## text, a Button's, a tooltip), so a screen needs no change to be translated: its English text is
## looked up here when it is shown. Text drawn by hand (draw_string) asks with tr().
##
## What is looked up is the finished text, after a script has put its numbers and names in. So an
## entry may be a pattern: a msgid with the script's own format in it ("LAP %d/%d", "%s WINS")
## matches any text of that shape, and its msgstr puts the same pieces back:
##   msgid "%s WINS"           msgstr "ПОБЕДА: %s"          (a %s piece is translated too, if it has an entry)
##   msgid "%d frags"          msgstr "%d {1|фраг|фрага|фрагов}"   (a word by the number in piece 1)
##   msgid "%s by %s"          msgstr "{2}: %s"             ({n} is piece n; a bare %s takes the pieces in order)
## A text in capitals with no entry of its own takes the entry of the same text in small letters,
## in capitals ("Alyx Vance" gives "ALYX VANCE").

const SETTING := "language"
## What OPTIONS offers: the system's language, or one by name. A language shows its own name.
const CHOICES: Array[String] = ["auto", "en", "ru"]
const TITLES := {"auto": "AUTO", "en": "ENGLISH", "ru": "РУССКИЙ"}
const FILES := {"ru": "res://locale/ru.po"}

static var _catalogs := {}  # language -> Catalog


## Reads the languages' files and switches to the one the setting asks for ("auto", "en", "ru").
static func setup(setting: String) -> void:
	for lang: String in FILES:
		if _catalogs.has(lang):
			continue
		var c := Catalog.new()
		c.locale = lang
		c.read(FILES[lang])
		_catalogs[lang] = c
		TranslationServer.add_translation(c)
	# the tests read the screens' English text: under them the game starts in English whatever this
	# machine's settings and system say (a test that wants a language applies it itself)
	apply("en" if under_test() else setting)


## The game is closing: the languages' texts leave the engine's translation list while the scripts
## that make them up still exist. (The engine frees that list after its script languages; a text
## table made by a script and still in it then takes the process down on its way out.)
static func shutdown() -> void:
	for lang: String in _catalogs:
		TranslationServer.remove_translation(_catalogs[lang])
	_catalogs.clear()


## The language a setting means here: its own, or with "auto" the system's when the game has it.
static func wanted(setting: String) -> String:
	if setting == "en" or FILES.has(setting):
		return setting
	if under_test():
		return "en"
	var system := OS.get_locale_language()
	return system if FILES.has(system) else "en"


## The game was started on one of the test scenes (res://tests/... on the command line).
static func under_test() -> bool:
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/"):
			return true
	return false


static func apply(setting: String) -> void:
	TranslationServer.set_locale(wanted(setting))


## The language shown now ("en", "ru").
static func current() -> String:
	var l := TranslationServer.get_locale()
	return l.substr(0, 2) if FILES.has(l.substr(0, 2)) else "en"


static func catalog(lang: String) -> Catalog:
	return _catalogs.get(lang)


## A Control that shows what people typed (a name, a chat line, a server's name): never translated.
static func as_typed(c: Node) -> void:
	c.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


## A text in the language shown now, for the places that build a line out of several texts (and for
## static functions, which have no tr()): Lang.t("by %s") % author.
static func t(s: String) -> String:
	return String(TranslationServer.translate(s))


## One language's text.
class Catalog:
	extends Translation

	const FORMAT := "%(?:%|[-+ 0#]*\\d*(?:\\.\\d+)?[sdfc])"
	const CACHE_MAX := 6000

	var exact := {}  # English -> text
	var rules: Array = []  # patterns: {rx, parts, letters}
	var count := 0  # entries read
	var duplicates: Array[String] = []  # English texts with more than one entry (the last one wins: a mistake in the file)
	var _ids := {}
	var _by_head := {}  # the first two letters of a pattern's own text -> its rules
	var _headless: Array = []  # patterns that begin with a piece
	var _cache := {}  # finished texts that went through the patterns -> text ("" for none)
	var _format := RegEx.create_from_string(FORMAT)
	var _piece := RegEx.create_from_string("\\{(\\d+)(?:\\|([^{}]*))?\\}|" + FORMAT)
	var _capitals := false


	## Reads a .po file. Returns the number of entries.
	func read(path: String) -> int:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			return 0
		var id := ""
		var text := ""
		var mode := ""
		while true:
			var line := f.get_line().strip_edges()
			if line.begins_with("msgid "):
				add(id, text)
				id = _unquote(line.substr(6))
				text = ""
				mode = "id"
			elif line.begins_with("msgstr "):
				text = _unquote(line.substr(7))
				mode = "str"
			elif line.begins_with("\""):
				if mode == "id":
					id += _unquote(line)
				elif mode == "str":
					text += _unquote(line)
			if f.eof_reached():
				break
		add(id, text)
		finish()
		return count


	static func _unquote(q: String) -> String:
		var v = JSON.parse_string(q)
		return v if v is String else ""


	## One entry: an exact text, or a pattern when the English has a format in it.
	func add(id: String, text: String) -> void:
		if id == "" or text == "":
			return
		if _ids.has(id):
			duplicates.append(id)
		_ids[id] = true
		count += 1
		_capitals = false
		_cache.clear()
		if _format.search(id) == null:
			exact[id] = text
			return
		var r := _rule(id, text)
		if r.is_empty():
			exact[id] = text
			return
		# (a script may ask for the format itself and fill it in: tr("by %s") % author)
		if not text.contains("{1") and not text.contains("{2") and not text.contains("{3") and not text.contains("{4"):
			exact[id] = text
		rules.append(r)
		var head: String = r["head"]
		if head.length() >= 2:
			var key := head.substr(0, 2)
			if not _by_head.has(key):
				_by_head[key] = []
			(_by_head[key] as Array).append(r)
		else:
			_headless.append(r)


	## After the last entry: the capitals of every text that has none of its own, and the patterns
	## with the most text of their own first (the one that says most about a text wins).
	func finish() -> void:
		if _capitals:
			return
		_capitals = true
		for id: String in exact.keys():
			var up := id.to_upper()
			if up != id and not exact.has(up) and _format.search(id) == null:
				exact[up] = (exact[id] as String).to_upper()
		# (more letters of its own first; of two alike, the one with more of anything: "%s.%s" before "%s")
		var by_letters := func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["letters"]) != int(b["letters"]):
				return int(a["letters"]) > int(b["letters"])
			return int(a["own"]) > int(b["own"])
		_headless.sort_custom(by_letters)
		for key in _by_head:
			(_by_head[key] as Array).sort_custom(by_letters)


	## A pattern from an English text with formats and its translation. {} when the English has too
	## little text of its own to be told from anything else.
	func _rule(id: String, text: String) -> Dictionary:
		var rx := "(?s)^"
		var at := 0
		var head := ""
		var letters := 0
		var first := true
		var found := _format.search_all(id)
		for i in found.size():
			var m := found[i]
			var lit := id.substr(at, m.get_start() - at)
			if first:
				head = lit
				first = false
			letters += _letters(lit)
			rx += _escape(lit)
			var spec := m.get_string()
			at = m.get_end()
			if spec == "%%":
				rx += "%"
				continue
			var last := i == found.size() - 1 and at == id.length()
			match spec[spec.length() - 1]:
				"d":
					rx += "([-+]?\\d+)"
				"f":
					rx += "([-+]?\\d+(?:\\.\\d+)?)"
				"c":
					rx += "(.)"
				_:
					rx += "(.*)" if last else "(.*?)"
		var tail := id.substr(at)
		letters += _letters(tail)
		rx += _escape(tail) + "$"
		if letters < 2:
			return {}
		var re := RegEx.new()
		if re.compile(rx) != OK:
			return {}
		# the translation: text, and pieces by their number
		var parts: Array = []
		var n := 0
		var pos := 0
		for m in _piece.search_all(text):
			if m.get_start() > pos:
				parts.append(text.substr(pos, m.get_start() - pos))
			pos = m.get_end()
			var s := m.get_string()
			if s == "%%":
				parts.append("%")
			elif s.begins_with("{"):
				var which := int(m.get_string(1))
				if m.get_string(2) != "" or s.contains("|"):
					parts.append([which, m.get_string(2).split("|")])
				else:
					parts.append(which)
			else:
				n += 1
				parts.append(n)
		if pos < text.length():
			parts.append(text.substr(pos))
		return {"rx": re, "parts": parts, "letters": letters, "head": head, "own": _format.sub(id, "", true).length()}


	static func _letters(s: String) -> int:
		var n := 0
		for i in s.length():
			var c := s.unicode_at(i)
			if (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c > 127:
				n += 1
		return n


	static func _escape(s: String) -> String:
		var out := ""
		for i in s.length():
			var c := s[i]
			out += ("\\" + c) if c in "\\^$.|?*+()[]{}" else c
		return out


	func _get_message(src: StringName, _context: StringName) -> StringName:
		return StringName(text_for(String(src)))


	## The text for a finished English text ("" when there is none: it is shown as it is).
	func text_for(s: String, depth := 0) -> String:
		var hit = exact.get(s)
		if hit != null:
			return hit
		if s.length() < 2 or _letters(s) < 2 or rules.is_empty():
			return ""
		hit = _cache.get(s)
		if hit != null:
			return hit
		var out := ""
		for r: Dictionary in (_by_head.get(s.substr(0, 2), []) as Array) + _headless:
			var m := (r["rx"] as RegEx).search(s)
			if m == null:
				continue
			out = _fill(r["parts"], m, depth)
			break
		if _cache.size() >= CACHE_MAX:
			_cache.clear()
		_cache[s] = out
		return out


	func _fill(parts: Array, m: RegExMatch, depth: int) -> String:
		var out := ""
		for p in parts:
			if p is String:
				out += p
			elif p is int:
				out += _piece_text(m.get_string(p), depth)
			else:
				# a word by the number in a piece
				out += plural(int(m.get_string(p[0])), p[1])
		return out


	## A piece put back: with an entry of its own it is translated too (a name, a word). A piece in
	## small letters takes its capitals' entry, in small letters ("turret" from "TURRET").
	func _piece_text(s: String, depth: int) -> String:
		if depth >= 2 or s == "":
			return s
		var t := text_for(s, depth + 1)
		if t == "" and s == s.to_lower() and s != s.to_upper():
			t = text_for(s.to_upper(), depth + 1).to_lower()
		return t if t != "" else s


	## Russian's three forms: 1 фраг, 2 фрага, 5 фрагов (two forms: the second serves for the third).
	static func plural(n: int, forms: PackedStringArray) -> String:
		if forms.is_empty():
			return ""
		var a := absi(n) % 100
		var b := a % 10
		var i := 2
		if a > 10 and a < 20:
			i = 2
		elif b == 1:
			i = 0
		elif b >= 2 and b <= 4:
			i = 1
		return forms[mini(i, forms.size() - 1)]
