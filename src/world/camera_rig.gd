class_name CameraRig
extends Camera3D
## Camera orbitale con transizioni morbide. L'area coperta dai pannelli viene
## compensata spostando il centro ottico, cosi' il palco resta visibile.

var target := Vector3(0, 3.5, 0)
var yaw := 0.0
var pitch := -8.0
var dist := 22.0
var venue: Venue
var free_look := true
## Riquadro libero dell'interfaccia, in pixel logici.
var insets := Vector4.ZERO  # sinistra, alto, destra, basso

var _pos := Vector3(0, 2, 22)
var _look := Vector3(0, 3.5, 0)
var _speed := 6.0
var _shift := Vector2.ZERO
var _drag := 0
var base_fov := 55.0


func _ready() -> void:
	near = 0.05
	far = 300.0
	fov = base_fov


func goal_position() -> Vector3:
	var b := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
	return target + b.z * dist


func pose(t: Vector3, y: float, p: float, d: float, instant := false) -> void:
	target = t
	# Gira dal lato piu' corto.
	yaw = rad_to_deg(lerp_angle(deg_to_rad(yaw), deg_to_rad(y), 1.0))
	pitch = p
	dist = d
	_speed = 4.5
	if instant:
		_pos = _clamp_inside(goal_position())
		_look = target


func preset(kind: String) -> void:
	var w := venue.width if venue else 16.0
	var c := venue.clear if venue else 9.0
	match kind:
		"front":
			pose(Vector3(0, c * 0.38, 0), 0.0, -4.0, maxf(w * 1.25, c * 1.9))
		"top":
			pose(Vector3(0, 0, 0), 0.0, -89.0, maxf(w * 1.15, c + 3.0))
		"side":
			pose(Vector3(0, c * 0.35, 0), 62.0, -12.0, w * 1.15)
		"crowd":
			pose(Vector3(0, c * 0.40, -2.0), 0.0, 8.0, (venue.depth if venue else 10.0) * 0.5 + 9.0)
		"booth":
			var z := venue.booth_z if venue else 22.0
			var y := -venue.deck if venue else -1.2
			pose(Vector3(0, y + 2.02, z + 0.6), 0.0, -4.5, 1.45)


## Raggio sotto il mouse: [origine, direzione]. project_ray_* di Godot non tiene
## conto dell'inquadratura decentrata, quindi si parte dalla matrice vera.
func ray(p: Vector2) -> Array[Vector3]:
	var vp := get_viewport().get_visible_rect().size
	var ndc := Vector2(p.x / vp.x * 2.0 - 1.0, 1.0 - p.y / vp.y * 2.0)
	var inv := get_camera_projection().inverse()
	var q := inv * Vector4(ndc.x, ndc.y, 0.5, 1.0)
	var local := Vector3(q.x, q.y, q.z) / q.w
	return [global_position, (global_transform.basis * local).normalized()]


## Eventi del mouse non usati da altri. Restituisce true se consumati.
func handle(e: InputEvent) -> bool:
	if not free_look:
		return false
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_RIGHT or b.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = b.button_index if b.pressed else 0
			return true
		if b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(dist * 0.89, 1.2)
			_speed = 12.0
			return true
		if b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(dist * 1.12, 70.0)
			_speed = 12.0
			return true
	elif e is InputEventMouseMotion and _drag != 0:
		var m := e as InputEventMouseMotion
		_speed = 22.0
		if _drag == MOUSE_BUTTON_RIGHT and not m.shift_pressed:
			yaw -= m.relative.x * 0.28
			pitch = clampf(pitch - m.relative.y * 0.28, -89.0, 60.0)
		else:
			var b := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
			var k := dist * 0.0016
			target += (-b.x * m.relative.x + b.y * m.relative.y) * k
			target = target.clamp(Vector3(-40, -3, -40), Vector3(40, 30, 60))
		return true
	return false


func _clamp_inside(p: Vector3) -> Vector3:
	if venue == null or venue.bounds.size == Vector3.ZERO:
		return p
	var b := venue.bounds
	var m := 0.35
	return p.clamp(b.position + Vector3.ONE * m, b.end - Vector3.ONE * m)


func _process(dt: float) -> void:
	var k := 1.0 - exp(-_speed * minf(dt, 0.05))
	_pos = _pos.lerp(_clamp_inside(goal_position()), k)
	_look = _look.lerp(target, k)
	var dir := _look - _pos
	if dir.length() > 0.01:
		var up := Vector3.UP
		if absf(dir.normalized().y) > 0.995:
			up = Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.FORWARD
		look_at_from_position(_pos, _look, up)
	# Centro ottico al centro dell'area libera.
	var vp := get_viewport().get_visible_rect().size
	if vp.y < 1.0:
		return
	var want := Vector2(insets.x - insets.z, insets.y - insets.w) * 0.5 / vp.y
	_shift = _shift.lerp(want, 1.0 - exp(-7.0 * minf(dt, 0.05)))
	var free_h := clampf((vp.y - insets.y - insets.w) / vp.y, 0.35, 1.0)
	var size_v := 2.0 * near * tan(deg_to_rad(base_fov * 0.5)) / lerpf(free_h, 1.0, 0.25)
	fov = base_fov
	set_frustum(size_v, Vector2(-_shift.x * size_v, _shift.y * size_v), near, far)
