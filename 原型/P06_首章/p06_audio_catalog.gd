extends Resource
## Slots accept imported project resources or audio/<scene>_<layer>.ogg/.wav
## beside the exported EXE. External files take precedence, without rebuilding.

@export var scenes: Dictionary = {}


func resolve(scene: String, layer: String, external_root: String) -> Dictionary:
	if not scenes.has(scene):
		return {}
	var entry: Dictionary = scenes[scene]
	var paths: Array[String] = []
	for extension in ["ogg", "wav"]:
		paths.append(external_root.path_join(scene + "_" + layer + "." + extension))
	for path: String in entry.get(layer, []):
		paths.append(path)
	for path in paths:
		var stream: AudioStream
		if path.begins_with("res://"):
			if ResourceLoader.exists(path, "AudioStream"):
				stream = load(path) as AudioStream
		elif FileAccess.file_exists(path):
			# Validate the container before invoking loaders (no missing-file errors).
			var file := FileAccess.open(path, FileAccess.READ)
			if file == null:
				continue
			var magic := file.get_buffer(4).get_string_from_ascii()
			file.close()
			if path.ends_with(".ogg") and magic == "OggS":
				stream = AudioStreamOggVorbis.load_from_file(path)
			elif path.ends_with(".wav") and magic == "RIFF":
				stream = AudioStreamWAV.load_from_file(path)
		if stream is AudioStreamWAV and stream.get_length() > 0.0:
			stream = stream.duplicate()
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			if stream.loop_end <= stream.loop_begin:
				stream.loop_begin = 0
				stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		elif stream is AudioStreamOggVorbis and stream.get_length() > 0.0:
			stream = stream.duplicate()
			stream.loop = true
		else:
			continue
		return {"stream": stream, "source": path, "gain_db": float(entry.get(layer + "_db", 0.0))}
	return {"fallback": str(entry.get("fallback", scene)), "gain_db": float(entry.get(layer + "_db", 0.0))}
