class_name Doc
extends RefCounted
## Progetto aperto, con annulla/ripeti a istantanee.

## what: "all", "stage", "rig", "patch", "effects", "timeline", "song", "pads", "groups"
signal changed(what: String)

const LIMIT := 120
const MERGE_MS := 900

var data: Dictionary = ShowData.new_show()
var path := ""
var dirty := false
var revision := 0

var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _merge_key := ""
var _merge_time := 0


func reset(new_data: Dictionary, new_path := "") -> void:
	data = new_data
	path = new_path
	dirty = false
	_undo.clear()
	_redo.clear()
	_merge_key = ""
	revision += 1
	changed.emit("all")


## Applica una modifica annullabile. Modifiche ravvicinate con la stessa
## merge_key (es. trascinare uno slider) diventano un solo passo.
func edit(what: String, label: String, fn: Callable, merge_key := "") -> void:
	var now := Time.get_ticks_msec()
	var merge := merge_key != "" and merge_key == _merge_key and now - _merge_time < MERGE_MS and not _undo.is_empty()
	if not merge:
		_undo.append({"label": label, "data": data.duplicate(true)})
		if _undo.size() > LIMIT:
			_undo.pop_front()
	_redo.clear()
	_merge_key = merge_key
	_merge_time = now
	fn.call()
	dirty = true
	revision += 1
	changed.emit(what)


func end_merge() -> void:
	_merge_key = ""


## Brani citati dallo show attuale o dalla cronologia.
func song_files() -> Dictionary:
	var out := {data.song.file: true}
	for list: Array in [_undo, _redo]:
		for s: Dictionary in list:
			out[s.data.song.file] = true
	return out


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> String:
	return _swap(_undo, _redo)


func redo() -> String:
	return _swap(_redo, _undo)


func _swap(from: Array[Dictionary], to: Array[Dictionary]) -> String:
	if from.is_empty():
		return ""
	var s: Dictionary = from.pop_back()
	to.append({"label": s.label, "data": data})
	data = s.data
	_merge_key = ""
	dirty = true
	revision += 1
	changed.emit("all")
	return s.label


# ------------------------------------------------------------------- ricerche
func find(list: String, id: int) -> Dictionary:
	for x: Dictionary in data[list]:
		if int(x.id) == id:
			return x
	return {}


func structures_by_id() -> Dictionary:
	var out := {}
	for s: Dictionary in data.structures:
		out[int(s.id)] = s
	return out


func group_name(id: int) -> String:
	if id == 0 or id == Effects.ALL:
		return Tr.s("Tutte le luci", "All lights")
	if id < 0 and -id <= Fixtures.ORDER.size():
		return Fixtures.label_many(Fixtures.ORDER[-id - 1])
	return str(find("groups", id).get("name", "?"))


## Luci usate da un blocco o da un pad: le sue, oppure quelle dell'effetto.
func target_of(x: Dictionary) -> int:
	return int(x.group) if int(x.group) != 0 else int(find("effects", int(x.effect)).get("group", 0))


func group_size(id: int) -> int:
	if id == 0 or id == Effects.ALL:
		return data.fixtures.size()
	if id > 0:
		return find("groups", id).get("fixtures", []).size()
	var type: String = Fixtures.ORDER[-id - 1] if -id <= Fixtures.ORDER.size() else ""
	return data.fixtures.filter(func(f: Dictionary) -> bool: return f.type == type).size()
