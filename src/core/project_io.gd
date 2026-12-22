class_name ProjectIO
## Lettura e scrittura dei progetti .arcademx (uno ZIP con dati e brano).

const EXT := "arcademx"
const AUDIO_EXT: Array[String] = ["mp3", "ogg", "wav"]
const MAX_JSON := 64 * 1024 * 1024


## Scrive su un file temporaneo e poi lo sostituisce, cosi' un'interruzione a
## meta' non rovina il salvataggio precedente.
static func save(path: String, data: Dictionary, song_bytes: PackedByteArray) -> Error:
	var tmp := path + ".tmp"
	var zip := ZIPPacker.new()
	var err := zip.open(tmp)
	if err != OK:
		return err
	err = zip.start_file("show.json")
	if err == OK:
		err = zip.write_file(JSON.stringify(data, "", false).to_utf8_buffer())
		zip.close_file()
	if err == OK and str(data.song.file) != "" and not song_bytes.is_empty():
		# L'audio e' gia' compresso: livello 1 per non rallentare il salvataggio.
		zip.compression_level = 1
		err = zip.start_file("song." + str(data.song.file).get_extension().to_lower())
		if err == OK:
			err = zip.write_file(song_bytes)
			zip.close_file()
	var closed := zip.close()
	if err == OK:
		err = closed
	if err != OK:
		DirAccess.remove_absolute(tmp)
		return err
	# Verifica che il file appena scritto si rilegga prima di sostituire.
	if load_file(tmp).is_empty():
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CORRUPT
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bak")
		err = DirAccess.rename_absolute(path, path + ".bak")
		if err != OK:
			DirAccess.remove_absolute(tmp)
			return err
	err = DirAccess.rename_absolute(tmp, path)
	if err == OK:
		DirAccess.remove_absolute(path + ".bak")
	elif FileAccess.file_exists(path + ".bak"):
		DirAccess.rename_absolute(path + ".bak", path)
	return err


## Restituisce {data, song} oppure {} se il file non e' valido.
static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 4 or f.get_buffer(2).get_string_from_ascii() != "PK":
		return {}
	f.close()
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return {}
	var out := {}
	if zip.file_exists("show.json"):
		var bytes := zip.read_file("show.json")
		if bytes.size() > 0 and bytes.size() < MAX_JSON:
			var json := JSON.new()
			if json.parse(bytes.get_string_from_utf8()) == OK:
				var data := ShowData.sanitize(json.data)
				if not data.is_empty():
					var song := PackedByteArray()
					var ext := str(data.song.file).get_extension().to_lower()
					if AUDIO_EXT.has(ext) and zip.file_exists("song." + ext):
						song = zip.read_file("song." + ext)
					out = {"data": data, "song": song}
	zip.close()
	return out


static func decode_song(bytes: PackedByteArray, ext: String) -> AudioStream:
	if bytes.size() < 64:
		return null
	var s: AudioStream = null
	match ext.to_lower():
		"mp3":
			s = AudioStreamMP3.load_from_buffer(bytes)
		"ogg":
			if bytes.slice(0, 4).get_string_from_ascii() == "OggS":
				s = AudioStreamOggVorbis.load_from_buffer(bytes)
		"wav":
			if bytes.slice(0, 4).get_string_from_ascii() == "RIFF":
				s = AudioStreamWAV.load_from_buffer(bytes, {})
	return s if s != null and s.get_length() > 0.05 else null
