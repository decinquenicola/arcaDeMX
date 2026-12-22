class_name Geo
## Geometria di strutture e agganci. Metri; Y in alto, +Z verso il pubblico.

const KINDS: Array[String] = ["straight", "corner", "arch", "tower", "circle", "free"]
const SIDES: Array[String] = ["bottom", "top", "front", "back"]
const SECTION := 0.30
const CIRCLE_SEGMENTS := 40
## Altezza del perno di tilt sopra l'aggancio, per tipo (dai modelli Blender).
const PIVOT := {"beam": 0.359, "spot": 0.409, "wash": 0.379, "par": 0.207, "bar": 0.121, "profile": 0.259, "strobe": 0.173, "blinder": 0.241, "laser": 0.207}


static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


static func structure_transform(s: Dictionary) -> Transform3D:
	var r: Array = s.rot
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(r[0]), deg_to_rad(r[1]), deg_to_rad(r[2]))), v3(s.pos))


static func is_closed(s: Dictionary) -> bool:
	return s.kind == "circle" or (s.kind == "free" and bool(s.closed) and s.points.size() > 2)


static func local_points(s: Dictionary) -> PackedVector3Array:
	var l := float(s.length)
	var h := float(s.height)
	match s.kind:
		"straight":
			return PackedVector3Array([Vector3(-l / 2, 0, 0), Vector3(l / 2, 0, 0)])
		"corner":
			return PackedVector3Array([Vector3(l, 0, 0), Vector3.ZERO, Vector3(0, 0, h)])
		"arch":
			return PackedVector3Array([Vector3(-l / 2, 0, 0), Vector3(-l / 2, h, 0), Vector3(l / 2, h, 0), Vector3(l / 2, 0, 0)])
		"tower":
			return PackedVector3Array([Vector3.ZERO, Vector3(0, h, 0)])
		"circle":
			var out := PackedVector3Array()
			for i in CIRCLE_SEGMENTS:
				var a := TAU * i / CIRCLE_SEGMENTS
				out.append(Vector3(cos(a), 0, sin(a)) * l / 2.0)
			return out
	var pts := PackedVector3Array()
	for p: Array in s.points:
		pts.append(v3(p))
	return pts


static func world_points(s: Dictionary) -> PackedVector3Array:
	return structure_transform(s) * local_points(s)


static func path_length(pts: PackedVector3Array, closed: bool) -> float:
	var sum := 0.0
	for i in range(1, pts.size()):
		sum += pts[i].distance_to(pts[i - 1])
	if closed and pts.size() > 1:
		sum += pts[0].distance_to(pts[pts.size() - 1])
	return sum


## Punto e tangente a distanza d lungo il percorso.
static func sample_path(pts: PackedVector3Array, closed: bool, d: float) -> Array[Vector3]:
	var n := pts.size()
	if n == 0:
		return [Vector3.ZERO, Vector3.RIGHT]
	if n == 1:
		return [pts[0], Vector3.RIGHT]
	var count := n if closed else n - 1
	var left := maxf(d, 0.0)
	if closed:
		left = fposmod(left, maxf(path_length(pts, true), 0.001))
	for i in count:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var l := a.distance_to(b)
		if left <= l or i == count - 1:
			var dir := (b - a) / l if l > 0.0001 else Vector3.RIGHT
			return [a + dir * minf(left, l), dir]
		left -= l
	return [pts[n - 1], Vector3.RIGHT]


## Distanza lungo il percorso del punto piu' vicino al raggio di vista.
## Restituisce Vector2(distanza percorso, scarto dal raggio).
static func closest_on_path(pts: PackedVector3Array, closed: bool, origin: Vector3, dir: Vector3) -> Vector2:
	var best := Vector2(0.0, INF)
	var acc := 0.0
	var n := pts.size()
	var count := n if closed else n - 1
	for i in count:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var c := Geometry3D.get_closest_points_between_segments(a, b, origin, origin + dir * 400.0)
		var gap := c[0].distance_to(c[1])
		if gap < best.y:
			best = Vector2(acc + a.distance_to(c[0]), gap)
		acc += a.distance_to(b)
	return best


static func mount_normal(tangent: Vector3, side: String, facing: Vector3) -> Vector3:
	if absf(tangent.y) > 0.9:
		var f := (facing - tangent * facing.dot(tangent)).normalized()
		var r := f.cross(Vector3.UP).normalized()
		match side:
			"bottom":
				return f
			"top":
				return -f
			"front":
				return r
		return -r
	var up := (Vector3.UP - tangent * tangent.y).normalized()
	var front := tangent.cross(up).normalized()
	if front.z < -0.001 or (absf(front.z) <= 0.001 and front.x < 0.0):
		front = -front
	match side:
		"bottom":
			return -up
		"top":
			return up
		"front":
			return front
	return -front


## Riferimento dell'aggancio: Y esce dalla struttura, Z guarda il pubblico.
static func mount_transform(f: Dictionary, structures: Dictionary) -> Transform3D:
	var origin: Vector3
	var n := Vector3.UP
	var along := Vector3.RIGHT
	if int(f.parent) != 0 and structures.has(int(f.parent)):
		var s: Dictionary = structures[int(f.parent)]
		var smp := sample_path(world_points(s), is_closed(s), float(f.t))
		n = mount_normal(smp[1], f.side, structure_transform(s).basis.z)
		along = smp[1]
		origin = smp[0] + n * (SECTION * 0.5 + 0.02)
	else:
		origin = v3(f.pos)
	var x: Vector3
	var z: Vector3
	if Fixtures.is_mover(f.type) or absf(along.dot(n)) > 0.9:
		# Le teste mobili restano allineate al palco: stesso DMX, stessa direzione.
		var ref := Vector3.BACK if absf(n.z) < 0.9 else Vector3.DOWN * signf(n.z)
		z = (ref - n * ref.dot(n)).normalized()
		x = n.cross(z)
	else:
		x = (along - n * along.dot(n)).normalized()
		z = x.cross(n)
		var toward := z.z if absf(z.z) > 0.001 else z.x
		if absf(n.z) > 0.9:
			toward = -z.y
		if toward < 0.0:
			x = -x
			z = -z
	return Transform3D(Basis(x, n, z), origin)


## Segno che rende il pan coerente a schermo tra luci appese e a terra.
static func pan_sign(mount: Transform3D) -> float:
	return -1.0 if mount.basis.x.x < -0.01 else 1.0


## Pan e tilt (gradi) per puntare al bersaglio, scegliendo il giro piu' corto.
static func aim(mount: Transform3D, pivot: float, target: Vector3) -> Vector2:
	var d := mount.basis.inverse() * (target - mount * Vector3(0, pivot, 0))
	if d.length_squared() < 0.000001:
		return Vector2.ZERO
	d = d.normalized()
	var tilt := rad_to_deg(acos(clampf(d.y, -1.0, 1.0)))
	var pan := rad_to_deg(atan2(d.x, d.z)) if absf(d.x) + absf(d.z) > 0.00001 else 0.0
	if pan > 90.0:
		pan -= 180.0
		tilt = -tilt
	elif pan < -90.0:
		pan += 180.0
		tilt = -tilt
	return Vector2(pan, clampf(tilt, -135.0, 135.0))


## Direzione del fascio nel mondo dati pan e tilt in gradi.
static func beam_dir(mount: Transform3D, pan: float, tilt: float) -> Vector3:
	var p := deg_to_rad(pan)
	var t := deg_to_rad(tilt)
	return mount.basis * Vector3(sin(t) * sin(p), cos(t), sin(t) * cos(p))
