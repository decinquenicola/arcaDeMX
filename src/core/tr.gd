class_name Tr
## Testi in due lingue, scritti accanto al codice che li usa.

static var english := false


static func s(it: String, en: String) -> String:
	return en if english else it


static func plural(n: int, it_one: String, it_many: String, en_one: String, en_many: String) -> String:
	return "%d %s" % [n, s(it_one, en_one) if n == 1 else s(it_many, en_many)]
