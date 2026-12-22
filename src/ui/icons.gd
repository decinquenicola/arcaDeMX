class_name Icons
## Icone vettoriali 24x24 a tratto, rasterizzate alla densita' dello schermo.

const S := {
	"play": '<path d="M7 4.5v15l12-7.5z" fill="#fff" stroke-linejoin="round"/>',
	"pause": '<path d="M8 5v14M16 5v14" stroke-width="3.4"/>',
	"stop": '<rect x="6" y="6" width="12" height="12" rx="1.5" fill="#fff"/>',
	"start": '<path d="M6 5v14M19 5L9 12l10 7z" fill="#fff"/>',
	"loop": '<path d="M17 3l3 3-3 3M20 6H8a4 4 0 0 0-4 4v1M7 21l-3-3 3-3M4 18h12a4 4 0 0 0 4-4v-1"/>',
	"undo": '<path d="M9 6L4 11l5 5M4 11h10a6 6 0 0 1 0 12" transform="translate(0,-2)"/>',
	"redo": '<path d="M15 6l5 5-5 5M20 11H10a6 6 0 0 0 0 12" transform="translate(0,-2)"/>',
	"save": '<path d="M5 4h11l4 4v12H4V4zM8 4v5h7V4M8 20v-6h8v6"/>',
	"open": '<path d="M3 7V5h6l2 2h9v3M3 7v12h15l3-9H6l-3 9"/>',
	"plus": '<path d="M12 5v14M5 12h14"/>',
	"minus": '<path d="M5 12h14"/>',
	"close": '<path d="M6 6l12 12M18 6L6 18"/>',
	"trash": '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v5M14 11v5"/>',
	"copy": '<rect x="8" y="8" width="12" height="12" rx="1.5"/><path d="M16 8V4H4v12h4"/>',
	"up": '<path d="M6 15l6-6 6 6"/>',
	"down": '<path d="M6 9l6 6 6-6"/>',
	"right": '<path d="M9 6l6 6-6 6"/>',
	"gear": '<circle cx="12" cy="12" r="3.2"/><path d="M12 2.8v3M12 18.2v3M2.8 12h3M18.2 12h3M5.5 5.5l2.1 2.1M16.4 16.4l2.1 2.1M18.5 5.5l-2.1 2.1M7.6 16.4l-2.1 2.1"/>',
	"menu": '<path d="M4 7h16M4 12h16M4 17h16"/>',
	"booth": '<path d="M3 11h18M5 11v8M19 11v8M8 11l1-5h6l1 5M12 6V3"/>',
	"build": '<path d="M4 20V7h16v13M4 7l4 4M8 7l4 4M12 7l4 4M16 7l4 4M4 11h16"/>',
	"dmx": '<circle cx="12" cy="12" r="8.5"/><circle cx="8.3" cy="11" r=".9" fill="#fff"/><circle cx="15.7" cy="11" r=".9" fill="#fff"/><circle cx="9.8" cy="15" r=".9" fill="#fff"/><circle cx="14.2" cy="15" r=".9" fill="#fff"/><circle cx="12" cy="8" r=".9" fill="#fff"/>',
	"effects": '<path d="M2.5 12c2.4-9 4.8-9 7.1 0s4.8 9 7.1 0 2.9-6 4.8-6"/>',
	"timeline": '<path d="M3 6h9M6 12h12M10 18h11" stroke-width="3"/><path d="M3 3v18" stroke-width="1"/>',
	"live": '<rect x="4" y="4" width="6.5" height="6.5" rx="1"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1" fill="#fff"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1" fill="#fff"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1"/>',
	"case": '<path d="M3 8h18v12H3zM9 8V5h6v3M3 13h18"/>',
	"eye": '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
	"bulb": '<path d="M9 18h6M10 21h4M8 14.5a6 6 0 1 1 8 0c-.8.8-1 1.500-1 3.500H9c0-2-.2-2.700-1-3.500z"/>',
	"target": '<circle cx="12" cy="12" r="7.5"/><path d="M12 2v6M12 16v6M2 12h6M16 12h6"/>',
	"grid": '<path d="M4 4h16v16H4zM4 9.300h16M4 14.700h16M9.300 4v16M14.700 4v16"/>',
	"note": '<path d="M9 18V5l11-2v13"/><circle cx="6.500" cy="18" r="2.500"/><circle cx="17.500" cy="16" r="2.500"/>',
	"group": '<circle cx="8" cy="9" r="3"/><circle cx="16.500" cy="9" r="3"/><circle cx="12" cy="16.500" r="3"/>',
	"blackout": '<circle cx="12" cy="12" r="8.500"/><path d="M6 6l12 12"/>',
	"spread": '<path d="M3 12h18M3 12l3-3M3 12l3 3M21 12l-3-3M21 12l-3 3M9 7v10M15 7v10"/>',
	"cut": '<path d="M12 3v18" stroke-dasharray="2.500 2.500"/><path d="M3 8h6v8H3zM15 8h6v8h-6z"/>',
	"magnet": '<path d="M5 4v8a7 7 0 0 0 14 0V4h-4v8a3 3 0 0 1-6 0V4zM5 8h4M15 8h4"/>',
	"sine": '<path d="M2 12c2.500-10 5-10 10 0s7.500 10 10 0"/>',
	"triangle": '<path d="M2 18L12 6l10 12"/>',
	"square": '<path d="M2 18V6h10v12h10V6"/>',
	"ramp_up": '<path d="M2 18L12 6v12L22 6v12"/>',
	"ramp_down": '<path d="M2 18V6l10 12V6l10 12"/>',
	"pulse": '<path d="M2 18V5c1.500 9 4 12.500 10 13V5c1.500 9 4 12.500 10 13"/>',
	"random": '<path d="M2 14h4V7h4v10h4V5h4v8h4"/>',
	"smooth_random": '<path d="M2 13c2-8 4-7 5-1s3 8 5 1 3-9 5-3 2 6 5 1"/>',
	"curve": '<path d="M3 18C8 18 8 6 12 6s4 8 9 8"/><circle cx="3.500" cy="18" r="1.600" fill="#fff"/><circle cx="12" cy="6" r="1.600" fill="#fff"/><circle cx="20.500" cy="14" r="1.600" fill="#fff"/>',
	"const": '<path d="M2 8h20" stroke-width="2.600"/><path d="M2 18h20" stroke-opacity=".35"/>',
	"dimmer": '<circle cx="12" cy="12" r="4"/><path d="M12 3v2.500M12 18.500V21M3 12h2.500M18.500 12H21M5.600 5.600l1.800 1.800M16.600 16.600l1.800 1.800M18.400 5.600l-1.800 1.800M7.400 16.600l-1.800 1.800"/>',
	"color": '<path d="M12 3.500S5.500 10.500 5.500 15a6.500 6.500 0 0 0 13 0c0-4.500-6.500-11.500-6.500-11.500z"/><path d="M12 18a3 3 0 0 1-3-3"/>',
	"pan": '<path d="M4 12h16M4 12l4-4M4 12l4 4M20 12l-4-4M20 12l-4 4"/>',
	"tilt": '<path d="M12 4v16M12 4L8 8M12 4l4 4M12 20l-4-4M12 20l4-4"/>',
	"circle": '<path d="M19.500 12a7.500 7.500 0 1 1-3-6M16.500 2.500V6H13"/>',
	"eight": '<path d="M12 12c-2.500-4-8-4-8 0s5.500 4 8 0 8-4 8 0-5.500 4-8 0z"/>',
	"fan": '<path d="M12 20L4 6M12 20L9 4M12 20l3-16M12 20l8-14"/>',
	"aim": '<circle cx="12" cy="12" r="7.500"/><circle cx="12" cy="12" r="2" fill="#fff"/>',
	"zoom": '<path d="M12 4L4 20h16zM12 4l-2.500 16M12 4l2.500 16"/>',
	"gobo": '<circle cx="12" cy="12" r="8.500"/><path d="M12 12L12 3.500M12 12l7.400 4.200M12 12l-7.400 4.200" stroke-width="3"/>',
	"gobo_rot": '<circle cx="12" cy="12" r="3"/><path d="M20 12a8 8 0 1 1-2.500-5.800M18 2.500v4h-4"/>',
	"strobe": '<path d="M13 2.500L5 13.500h6l-1 8 8-11h-6z"/>',
	"effect": '<rect x="4" y="5" width="16" height="5" rx="1.500"/><rect x="4" y="14" width="16" height="5" rx="1.500"/><path d="M12 10v4"/>',
	"straight": '<path d="M2 9h20v6H2zM2 15l5-6 5 6 5-6 5 6"/>',
	"corner": '<path d="M4 20V4h16M9 20V9h11M4 14l5-5M9 4l5 5"/>',
	"arch": '<path d="M4 20V5h16v15M8 20V9h8v11"/>',
	"tower": '<path d="M9 3h6v17H9zM9 8l6-5M9 14l6-6M9 20l6-6M5 21h14"/>',
	"ring": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5.500"/>',
	"free": '<path d="M4 19L8 6l7 7 5-9"/><circle cx="4" cy="19" r="1.700" fill="#fff"/><circle cx="8" cy="6" r="1.700" fill="#fff"/><circle cx="15" cy="13" r="1.700" fill="#fff"/><circle cx="20" cy="4" r="1.700" fill="#fff"/>',
	"warn": '<path d="M12 4L2.500 20h19zM12 10v5M12 17.200v.600"/>',
	"check": '<path d="M5 12.500l4.500 4.500L19 7"/>',
	"cam_front": '<rect x="3" y="7" width="18" height="10" rx="1"/><path d="M7 17v3M17 17v3"/>',
	"cam_top": '<rect x="4" y="5" width="16" height="10"/><path d="M9 20l3-3 3 3"/>',
	"cam_side": '<path d="M3 18h18M8 18V8h9v10"/>',
	"cam_crowd": '<circle cx="7" cy="16" r="2.200"/><circle cx="12" cy="14" r="2.200"/><circle cx="17" cy="16" r="2.200"/><path d="M4 5h16"/>',
}

static var density := 1.0
static var _cache := {}


static func tex(name: String, size := 18.0, color := Color.WHITE) -> Texture2D:
	var px := maxi(int(round(size * density)), 8)
	var key := "%s|%d|%s" % [name, px, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var c := "#" + color.to_html(false)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % S.get(name, S.close)
	var img := Image.new()
	img.load_svg_from_string(svg.replace("#fff", c), px / 24.0)
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(int(size), int(size)))
	_cache[key] = t
	return t


static func clear() -> void:
	_cache.clear()
