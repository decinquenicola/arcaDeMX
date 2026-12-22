class_name Fixtures
## Catalogo delle luci: dati fisici, ottici e canali DMX di ogni tipo.

const ORDER: Array[String] = ["beam", "spot", "wash", "par", "bar", "profile", "strobe", "blinder", "laser"]
const GOBO_COUNT := 8
const LASER_PATTERNS := 5
const STROBE_MAX_HZ := 25.0
const GOBO_ROT_MAX := 1.0  # giri al secondo

const MOVER_CH: Array[String] = ["pan", "pan_f", "tilt", "tilt_f", "dimmer", "strobe", "red", "green", "blue", "zoom", "gobo", "gobo_rot"]
const WASH_CH: Array[String] = ["pan", "pan_f", "tilt", "tilt_f", "dimmer", "strobe", "red", "green", "blue", "zoom"]
const RGB_CH: Array[String] = ["dimmer", "strobe", "red", "green", "blue"]
const LASER_CH: Array[String] = ["dimmer", "strobe", "red", "green", "blue", "zoom", "gobo", "gobo_rot"]
const BAR_CH: Array[String] = ["dimmer", "strobe",
	"red", "green", "blue", "red2", "green2", "blue2", "red3", "green3", "blue3", "red4", "green4", "blue4",
	"red5", "green5", "blue5", "red6", "green6", "blue6", "red7", "green7", "blue7", "red8", "green8", "blue8"]

## angle_*: angolo totale in gradi. flux: potenza del fascio. light: potenza
## sulle superfici. lag: inerzia luminosa in secondi. pan/tilt in gradi/s e
## gradi/s^2, presi dall'ordine di grandezza delle teste reali.
const TYPES := {
	"beam": {"mover": true, "channels": MOVER_CH, "cells": 1, "angle_min": 1.6, "angle_max": 8.0, "edge": 0.55, "flux": 1.0, "light": 1.0,
		"lens_r": 0.080, "gobos": true, "lag": 0.02, "flare": 1.0, "pan_speed": 250.0, "pan_acc": 900.0, "tilt_speed": 220.0, "tilt_acc": 850.0, "zoom_time": 0.35, "watts": 280},
	"spot": {"mover": true, "channels": MOVER_CH, "cells": 1, "angle_min": 8.0, "angle_max": 36.0, "edge": 0.10, "flux": 2.6, "light": 2.2,
		"lens_r": 0.086, "gobos": true, "lag": 0.03, "flare": 1.0, "pan_speed": 200.0, "pan_acc": 620.0, "tilt_speed": 170.0, "tilt_acc": 560.0, "zoom_time": 0.5, "watts": 700},
	"wash": {"mover": true, "channels": WASH_CH, "cells": 1, "angle_min": 12.0, "angle_max": 58.0, "edge": 1.0, "flux": 3.0, "light": 3.0,
		"lens_r": 0.150, "gobos": false, "lag": 0.03, "flare": 1.1, "pan_speed": 220.0, "pan_acc": 720.0, "tilt_speed": 190.0, "tilt_acc": 680.0, "zoom_time": 0.45, "watts": 500},
	"par": {"mover": false, "channels": RGB_CH, "cells": 1, "angle_min": 26.0, "angle_max": 26.0, "edge": 1.0, "flux": 1.3, "light": 1.6,
		"lens_r": 0.092, "gobos": false, "lag": 0.03, "flare": 0.9, "watts": 180},
	"bar": {"mover": false, "channels": BAR_CH, "cells": 8, "angle_min": 11.0, "angle_max": 11.0, "edge": 1.0, "flux": 0.10, "light": 0.9,
		"lens_r": 0.028, "gobos": false, "lag": 0.02, "flare": 0.55, "watts": 240},
	"profile": {"mover": false, "channels": ["dimmer", "strobe", "red", "green", "blue", "zoom", "gobo"], "cells": 1, "angle_min": 15.0, "angle_max": 40.0, "edge": 0.08, "flux": 2.0, "light": 2.2,
		"lens_r": 0.080, "gobos": true, "lag": 0.05, "flare": 0.8, "zoom_time": 0.8, "watts": 300},
	"strobe": {"mover": false, "channels": RGB_CH, "cells": 1, "angle_min": 115.0, "angle_max": 115.0, "edge": 1.0, "flux": 0.0, "light": 14.0,
		"lens_r": 0.200, "gobos": false, "lag": 0.0, "flare": 2.2, "watts": 900},
	"blinder": {"mover": false, "channels": ["dimmer", "strobe"], "cells": 1, "angle_min": 64.0, "angle_max": 64.0, "edge": 1.0, "flux": 4.0, "light": 7.0,
		"lens_r": 0.150, "gobos": false, "lag": 0.13, "flare": 2.0, "tint": Color(1.0, 0.72, 0.42), "watts": 2600},
	"laser": {"mover": false, "channels": LASER_CH, "cells": 1, "angle_min": 10.0, "angle_max": 80.0, "edge": 0.1, "flux": 0.0, "light": 0.0,
		"lens_r": 0.022, "gobos": false, "lag": 0.0, "flare": 0.5, "zoom_time": 0.15, "watts": 60},
}


static func has(type: String) -> bool:
	return TYPES.has(type)


static func channel_count(type: String) -> int:
	return TYPES[type].channels.size()


static func is_mover(type: String) -> bool:
	return TYPES[type].mover


static func cells(type: String) -> int:
	return TYPES[type].cells


static func has_zoom(type: String) -> bool:
	return TYPES[type].channels.has("zoom")


const NAMES := {
	"beam": ["Testa beam", "Beam head", "Teste beam", "Beam heads"], "spot": ["Testa spot", "Spot head", "Teste spot", "Spot heads"],
	"wash": ["Testa wash", "Wash head", "Teste wash", "Wash heads"], "par": ["PAR LED", "LED PAR", "PAR LED", "LED PARs"],
	"bar": ["Barra LED", "LED bar", "Barre LED", "LED bars"], "profile": ["Sagomatore", "Profile", "Sagomatori", "Profiles"],
	"strobe": ["Strobo", "Strobe", "Strobo", "Strobes"], "blinder": ["Blinder", "Blinder", "Blinder", "Blinders"],
	"laser": ["Laser", "Laser", "Laser", "Lasers"],
}


static func label(type: String) -> String:
	return Tr.s(NAMES[type][0], NAMES[type][1])


static func label_many(type: String) -> String:
	return Tr.s(NAMES[type][2], NAMES[type][3])


static func hint(type: String) -> String:
	match type:
		"beam": return Tr.s("Fascio strettissimo, il classico raggio nell'aria", "Razor-thin beam, the classic mid-air ray")
		"spot": return Tr.s("Bordo netto e gobo, disegna sulle superfici", "Hard edge and gobos, draws on surfaces")
		"wash": return Tr.s("Luce morbida e larga, colora il palco", "Soft wide light, colours the stage")
		"par": return Tr.s("Faretto fisso a colori", "Fixed colour light")
		"bar": return Tr.s("Otto pixel controllabili uno per uno", "Eight individually controlled pixels")
		"profile": return Tr.s("Luce fissa a bordo netto per illuminare chi è sul palco", "Fixed hard-edged key light for performers")
		"strobe": return Tr.s("Lampi bianchi o a colori", "White or coloured flashes")
		"blinder": return Tr.s("Fari caldi puntati sul pubblico", "Warm lamps aimed at the crowd")
	return Tr.s("Raggi sottili a ventaglio, cono o griglia", "Thin rays: fan, cone or grid")
