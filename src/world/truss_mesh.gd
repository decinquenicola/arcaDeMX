class_name TrussMesh
## Truss quadra generata lungo un percorso di punti.

const HALF := 0.13
const CHORD_R := 0.025
const LACE_R := 0.011
const BAY := 0.5
const SIDES := 6

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _i := PackedInt32Array()


static func build(s: Dictionary) -> ArrayMesh:
	var b := TrussMesh.new()
	var pts := Geo.local_points(s)
	if s.kind == "circle":
		b._ring(pts)
	else:
		b._polyline(pts, Geo.is_closed(s))
	if s.kind == "tower":
		b._box(Vector3(0, 0.015, 0), Vector3(0.9, 0.03, 0.9))
	elif s.kind == "arch":
		for p: Vector3 in [pts[0], pts[3]]:
			b._box(p + Vector3(0, 0.015, 0), Vector3(0.9, 0.03, 0.9))
	var mesh := ArrayMesh.new()
	if b._v.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b._v
	arrays[Mesh.ARRAY_NORMAL] = b._n
	arrays[Mesh.ARRAY_INDEX] = b._i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Mats.truss())
	return mesh


static func frame(t: Vector3) -> Array[Vector3]:
	var up := Vector3.UP if absf(t.y) < 0.9 else Vector3.BACK
	var side := t.cross(up).normalized()
	return [side, side.cross(t).normalized()]


func _polyline(pts: PackedVector3Array, closed: bool) -> void:
	var n := pts.size()
	var count := n if closed else n - 1
	for k in count:
		var a := pts[k]
		var b := pts[(k + 1) % n]
		var len := a.distance_to(b)
		if len < 0.05:
			continue
		var t := (b - a) / len
		# I tratti si fermano al cubo d'angolo.
		var trim_a := HALF if (closed or k > 0) else 0.0
		var trim_b := HALF if (closed or k < count - 1) else 0.0
		if len > trim_a + trim_b + 0.05:
			_segment(a + t * trim_a, b - t * trim_b, t)
		if trim_a > 0.0:
			_cube(a)


func _segment(a: Vector3, b: Vector3, t: Vector3) -> void:
	var fr := frame(t)
	var corners: Array[Vector3] = [(-fr[0] - fr[1]) * HALF, (fr[0] - fr[1]) * HALF, (fr[0] + fr[1]) * HALF, (-fr[0] + fr[1]) * HALF]
	for c in corners:
		_tube(a + c, b + c, CHORD_R)
	var len := a.distance_to(b)
	var bays := maxi(int(round(len / BAY)), 1)
	var st := len / bays
	for k in bays:
		var p := a + t * (st * k)
		var q := p + t * st
		for f in 4:
			var c0 := corners[f]
			var c1 := corners[(f + 1) % 4]
			if (k + f) % 2 == 0:
				_tube(p + c0, q + c1, LACE_R)
			else:
				_tube(p + c1, q + c0, LACE_R)
	for e: Vector3 in [a, b]:
		for f in 4:
			_tube(e + corners[f], e + corners[(f + 1) % 4], LACE_R * 1.6)


func _ring(pts: PackedVector3Array) -> void:
	var n := pts.size()
	var fr: Array = []
	for k in n:
		var out := pts[k].normalized()
		fr.append([(-out - Vector3.UP) * HALF, (out - Vector3.UP) * HALF, (out + Vector3.UP) * HALF, (-out + Vector3.UP) * HALF])
	for k in n:
		var m := (k + 1) % n
		for f in 4:
			_tube(pts[k] + fr[k][f], pts[m] + fr[m][f], CHORD_R)
			if (k + f) % 2 == 0:
				_tube(pts[k] + fr[k][f], pts[m] + fr[m][(f + 1) % 4], LACE_R)
			else:
				_tube(pts[k] + fr[k][(f + 1) % 4], pts[m] + fr[m][f], LACE_R)


func _cube(c: Vector3) -> void:
	var h := HALF
	for sy in [-h, h]:
		for sx in [-h, h]:
			_tube(c + Vector3(sx, sy, -h), c + Vector3(sx, sy, h), CHORD_R)
			_tube(c + Vector3(-h, sy, sx), c + Vector3(h, sy, sx), CHORD_R)
			_tube(c + Vector3(sx, -h, sy), c + Vector3(sx, h, sy), CHORD_R)


func _tube(a: Vector3, b: Vector3, r: float) -> void:
	var t := (b - a).normalized()
	var fr := frame(t)
	var base := _v.size()
	for k in SIDES:
		var ang := TAU * k / SIDES
		var d := fr[0] * cos(ang) + fr[1] * sin(ang)
		_v.append(a + d * r)
		_n.append(d)
		_v.append(b + d * r)
		_n.append(d)
	for k in SIDES:
		var p := base + k * 2
		var q := base + ((k + 1) % SIDES) * 2
		_i.append_array([p, p + 1, q, q, p + 1, q + 1])


func _box(c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var nrm := Vector3.ZERO
			nrm[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var w := nrm.cross(u)
			var base := _v.size()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				_v.append(c + (nrm + u * q.x + w * q.y) * h)
				_n.append(nrm)
			_i.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
