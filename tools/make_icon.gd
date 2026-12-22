extends SceneTree
## Icona dell'app (PNG e ICO). godot --headless --path . -s tools/make_icon.gd

const SVG := '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256"><defs><linearGradient id="a" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd27a"/><stop offset="1" stop-color="#ffb02e" stop-opacity="0"/></linearGradient><linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7fe3ff"/><stop offset="1" stop-color="#2aa8ff" stop-opacity="0"/></linearGradient><linearGradient id="c" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff8ad0"/><stop offset="1" stop-color="#ff2f9a" stop-opacity="0"/></linearGradient></defs><rect x="6" y="6" width="244" height="244" rx="52" fill="#11141a"/><path d="M62 78 L18 226 L120 226 Z" fill="url(#c)"/><path d="M194 78 L136 226 L238 226 Z" fill="url(#b)"/><path d="M128 78 L74 236 L182 236 Z" fill="url(#a)"/><rect x="30" y="44" width="196" height="12" rx="6" fill="#8d96a8"/><rect x="48" y="52" width="28" height="30" rx="8" fill="#ff5fb4"/><rect x="180" y="52" width="28" height="30" rx="8" fill="#4fd2ff"/><rect x="112" y="52" width="32" height="34" rx="9" fill="#ffb02e"/></svg>'

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/icons")
	var pngs: Array[PackedByteArray] = []
	var sizes := [16, 24, 32, 48, 64, 128, 256]
	for s: int in sizes:
		var img := Image.new()
		img.load_svg_from_string(SVG, s / 256.0)
		pngs.append(img.save_png_to_buffer())
		if s == 256:
			img.save_png("res://assets/icons/icon.png")
	# Formato ICO con immagini PNG incorporate.
	var f := FileAccess.open("res://assets/icons/icon.ico", FileAccess.WRITE)
	f.store_16(0)
	f.store_16(1)
	f.store_16(sizes.size())
	var at := 6 + 16 * sizes.size()
	for i in sizes.size():
		f.store_8(sizes[i] % 256)
		f.store_8(sizes[i] % 256)
		f.store_16(0)
		f.store_16(1)
		f.store_16(32)
		f.store_32(pngs[i].size())
		f.store_32(at)
		at += pngs[i].size()
	for p in pngs:
		f.store_buffer(p)
	f.close()
	quit()
