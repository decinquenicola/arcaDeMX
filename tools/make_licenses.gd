extends SceneTree
## Scrive le licenze di Godot e delle sue librerie, da allegare a ogni Release.
## godot --headless --path . -s tools/make_licenses.gd -- file.txt

func _initialize() -> void:
	var out := PackedStringArray([
		"arcaDeMX is built with Godot Engine (https://godotengine.org).",
		"The notices below cover the engine and the libraries it includes.", "",
		"==== Godot Engine ====", "", Engine.get_license_text(), ""])
	for c: Dictionary in Engine.get_copyright_info():
		out.append("---- %s ----" % c.name)
		for p: Dictionary in c.parts:
			for w: String in p.copyright:
				out.append("(c) " + w)
			out.append("License: " + p.license)
		out.append("")
	var all := Engine.get_license_info()
	for k: String in all:
		out.append("==== %s ====\n\n%s\n" % [k, all[k]])
	var path := OS.get_cmdline_user_args()[0]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(out).replace("\r", "").replace("\n", "\r\n"))
	f.close()
	quit()
